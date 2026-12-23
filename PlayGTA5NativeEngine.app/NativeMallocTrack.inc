// GTA-272 4 GB: who holds the native build's system malloc memory (phone: ~230-250 MB in use vs ~100 MB in v1.5.2).
// malloc_history cannot attach to a simulator process, so this hooks libmalloc's malloc_logger (what MallocStackLogging
// and Instruments use) and keeps every live block of 32 KB or more with the code that asked for it. PGMallocTrackLog
// writes the callers holding the most. Test only: PG_MALLOC_TRACK=1 turns it on, nothing is hooked without it.
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <stdio.h>
#include <dlfcn.h>
#include <execinfo.h>
#include <os/lock.h>


typedef void (malloc_logger_t)(uint32_t type, uintptr_t arg1, uintptr_t arg2, uintptr_t arg3, uintptr_t result, uint32_t skip);
extern malloc_logger_t *malloc_logger;

enum { kAllocate = 2, kDeallocate = 4, kMin = 32 * 1024, kSlots = 1 << 16, kFrames = 7 };
typedef struct { uintptr_t ptr; uint32_t size; uint32_t site; } MTBlock;
typedef struct { void *pc[kFrames]; uint64_t bytes; uint32_t mtBlocks; } MTSite;
static MTBlock mtBlocks[kSlots];
static MTSite mtSites[4096];
static uint32_t mtSiteCount;
static os_unfair_lock mtLock = OS_UNFAIR_LOCK_INIT;
#include <pthread.h>
// Not __thread: a thread's first touch of a thread-local mallocs its block, which called the logger again (recursion).
static pthread_key_t mtBusyKey;
#define MT_BUSY() (pthread_getspecific(mtBusyKey) != NULL)
#define MT_SET_BUSY(on) pthread_setspecific(mtBusyKey, (on) ? (void *)1 : NULL)
static uint64_t mtDropped;

static uint32_t mtHash(uintptr_t p) { p >>= 4; p ^= p >> 17; p *= 0x9E3779B97F4A7C15ull; return (uint32_t)(p >> 40) & (kSlots - 1); }

static void mtForget(uintptr_t ptr) {
	for (uint32_t i = mtHash(ptr), n = 0; n < kSlots; i = (i + 1) & (kSlots - 1), n++) {
		if (mtBlocks[i].ptr == 0) return;
		if (mtBlocks[i].ptr != ptr) continue;
		MTSite *s = &mtSites[mtBlocks[i].site]; s->bytes -= mtBlocks[i].size; s->mtBlocks--;
		// Backward-shift deletion keeps the probe chains intact.
		uint32_t hole = i;
		for (uint32_t j = (i + 1) & (kSlots - 1); mtBlocks[j].ptr; j = (j + 1) & (kSlots - 1)) {
			const uint32_t home = mtHash(mtBlocks[j].ptr);
			if (((j - home) & (kSlots - 1)) >= ((j - hole) & (kSlots - 1))) { mtBlocks[hole] = mtBlocks[j]; hole = j; }
		}
		mtBlocks[hole].ptr = 0;
		return;
	}
}

static uint32_t mtSiteFor(void **pc) {
	for (uint32_t i = 0; i < mtSiteCount; i++) if (!memcmp(mtSites[i].pc, pc, sizeof mtSites[i].pc)) return i;
	if (mtSiteCount < sizeof mtSites / sizeof *mtSites) { memcpy(mtSites[mtSiteCount].pc, pc, sizeof mtSites[0].pc); return mtSiteCount++; }
	return 0;		// full: lumped into the first site
}

static void mtRemember(uintptr_t ptr, size_t size) {
	void *frames[kFrames + 3] = {0};
	const int n = backtrace(frames, kFrames + 3);		// 0 = this, 1 = the mtLogger, 2.. = libmalloc and the caller
	void *pc[kFrames] = {0};
	for (int i = 3, k = 0; i < n && k < kFrames; i++) pc[k++] = frames[i];
	os_unfair_lock_lock(&mtLock);
	const uint32_t site = mtSiteFor(pc);
	uint32_t i = mtHash(ptr), probes = 0;
	while (mtBlocks[i].ptr && probes++ < kSlots) i = (i + 1) & (kSlots - 1);
	if (!mtBlocks[i].ptr) { mtBlocks[i] = (MTBlock){ ptr, (uint32_t)(size > UINT32_MAX ? UINT32_MAX : size), site }; mtSites[site].bytes += size; mtSites[site].mtBlocks++; }
	else mtDropped++;
	os_unfair_lock_unlock(&mtLock);
}

static void mtLogger(uint32_t type, uintptr_t arg1, uintptr_t arg2, uintptr_t arg3, uintptr_t result, uint32_t skip) {
	(void)arg1; (void)skip;
	if (MT_BUSY()) return;
	MT_SET_BUSY(1);
	if (type & kDeallocate) {
		const uintptr_t old = arg2;
		if (old) { os_unfair_lock_lock(&mtLock); mtForget(old); os_unfair_lock_unlock(&mtLock); }
	}
	if ((type & kAllocate) && result) {
		const size_t size = (type & kDeallocate) ? (size_t)arg3 : (size_t)arg2;		// realloc: new size in arg3
		if (size >= kMin) mtRemember(result, size);
	}
	MT_SET_BUSY(0);
}

void PGMallocTrackStart(void) {
	const char *v = getenv("PG_MALLOC_TRACK");
	if (!v || atoi(v) != 1 || malloc_logger) return;
	if (pthread_key_create(&mtBusyKey, NULL)) return;
	malloc_logger = mtLogger;
	pg_log("Malloc tracking on: live blocks of 32 KB and more by caller (PG_MALLOC_TRACK).");
}

static const char *mtName(void *pc, char *buf, size_t size) {
	Dl_info info;
	if (pc && dladdr(pc, &info) && info.dli_sname) { snprintf(buf, size, "%.70s+%ld", info.dli_sname, (long)((char *)pc - (char *)info.dli_saddr)); return buf; }
	snprintf(buf, size, "%p", pc); return buf;
}

static MTSite mtSorted[4096];
static int mtBySize(const void *a, const void *b) { const uint64_t x = ((const MTSite *)a)->bytes, y = ((const MTSite *)b)->bytes; return x < y ? 1 : x > y ? -1 : 0; }
void PGMallocTrackLog(void) {
	if (malloc_logger != mtLogger) return;
	MT_SET_BUSY(1);
	uint64_t total = 0, totalBlocks = 0;
	os_unfair_lock_lock(&mtLock);
	const uint32_t count = mtSiteCount;
	memcpy(mtSorted, mtSites, count * sizeof *mtSites);
	const uint64_t lost = mtDropped;
	os_unfair_lock_unlock(&mtLock);
	for (uint32_t i = 0; i < count; i++) { total += mtSorted[i].bytes; totalBlocks += mtSorted[i].mtBlocks; }
	qsort(mtSorted, count, sizeof *mtSorted, mtBySize);
	char line[600];
	snprintf(line, sizeof line, "Malloc tracking: %llu MB live in %llu blocks of 32 KB and more (%llu not tracked, table full)",
		(unsigned long long)(total >> 20), (unsigned long long)totalBlocks, (unsigned long long)lost);
	pg_log(line);
	for (uint32_t i = 0; i < count && i < 15 && mtSorted[i].bytes >= (1u << 20); i++) {
		char a[96], b[96], c[96], d[96], e[96];
		snprintf(line, sizeof line, "  %llu MB in %u: %s < %s < %s < %s < %s", (unsigned long long)(mtSorted[i].bytes >> 20), mtSorted[i].mtBlocks,
			mtName(mtSorted[i].pc[0], a, sizeof a), mtName(mtSorted[i].pc[1], b, sizeof b), mtName(mtSorted[i].pc[2], c, sizeof c), mtName(mtSorted[i].pc[3], d, sizeof d),
			mtName(mtSorted[i].pc[4], e, sizeof e));
		pg_log(line);
	}
	MT_SET_BUSY(0);
}
