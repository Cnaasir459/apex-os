// The test harness's debug channel on the native engine (GTA-272 follow-up; v1.6.1 lane c161: GTA-254, GTA-212/269/277,
// GTA-232/276/313). App/DebugChannel.swift serves it in the simulator (and on the Mac with PG_DEBUG_PORT set),
// Harness/gta.py drives it. PGDebugCommand runs one text command and writes a one-line JSON reply, as the web build's
// NativeDebugChannel.inc did. Script globals and the game state are read on the calling thread (the state from a
// snapshot the game thread refreshes); game commands ("native") wait for the next script frame (pg_debug_tick, from
// pg_engine_script_tick) and run there, the way a Script Hook V mod calls them. Included by EngineHostNative.c after
// pg_asi_native. The native engine's memory is the app's own, so peek and poke are not offered.
#include <ctype.h>
#include <errno.h>
#include <stdarg.h>

static _Atomic uint64_t pg_debug_frames;   // script frames: whether scripts (and so game commands) run
static _Atomic bool pg_debug_used;        // the channel has had a command: only then does the game thread keep a snapshot

typedef struct { char *at; size_t left; } pg_json;
static void pg_json_put(pg_json *j, const char *format, ...) __attribute__((format(printf, 2, 3)));
static void pg_json_put(pg_json *j, const char *format, ...) {
  if (j->left < 2) return;
  va_list list; va_start(list, format);
  const int n = vsnprintf(j->at, j->left, format, list);
  va_end(list);
  if (n < 0) return;
  const size_t used = (size_t)n < j->left ? (size_t)n : j->left - 1;
  j->at += used; j->left -= used;
}
// Game text is UTF-8: bytes from 128 pass through, control characters are escaped.
static void pg_json_string(pg_json *j, const char *s, size_t max) {
  pg_json_put(j, "\"");
  for (size_t i = 0; i < max && s[i]; i++) {
    const unsigned char c = (unsigned char)s[i];
    if (c == '"' || c == '\\') pg_json_put(j, "\\%c", c);
    else if (c < 32) pg_json_put(j, "\\u%04x", c);
    else pg_json_put(j, "%c", c);
  }
  pg_json_put(j, "\"");
}
static void pg_debug_word(pg_json *j, uint64_t word) {
  float f; memcpy(&f, &word, 4);
  pg_json_put(j, "{\"u\":\"0x%llx\",\"i\":%d,\"f\":%g}", (unsigned long long)word, (int32_t)word, isfinite(f) ? f : 0);
}

// MARK: Game state: a snapshot from the game thread (player position, running scripts), the rest read directly
static pthread_mutex_t pg_debug_snapshot_lock = PTHREAD_MUTEX_INITIALIZER;
static char pg_debug_snapshot[8192];   // the JSON members after "context", without the help text
static void pg_debug_take_snapshot(void) {
  char text[sizeof pg_debug_snapshot]; pg_json j = {text, sizeof text};
  if (!(pg_engine_game_status() & 16)) {
    const uint64_t ped = PG_NATIVE0("PLAYER_PED_ID") & 0xffffffff;
    float p[3]; pg_native_vector("GET_ENTITY_COORDS", 2, (uint64_t[]){ped, 1}, p);
    pg_json_put(&j, ",\"pos\":[%.2f,%.2f,%.2f]", p[0], p[1], p[2]);
    pg_json_put(&j, ",\"pedModel\":\"0x%08x\"", (uint32_t)PG_NATIVE("GET_ENTITY_MODEL", ped));
    const uint64_t vehicle = PG_NATIVE("GET_VEHICLE_PED_IS_IN", ped, 0) & 0xffffffff;
    if (vehicle) pg_json_put(&j, ",\"vehicleModel\":\"0x%08x\"", (uint32_t)PG_NATIVE("GET_ENTITY_MODEL", vehicle));
  }
  pg_json_put(&j, ",\"scripts\":[");
  PG_NATIVE0("SCRIPT_THREAD_ITERATOR_RESET");
  bool first = true;
  for (int i = 0; i < 400; i++) {
    const uint64_t id = PG_NATIVE0("SCRIPT_THREAD_ITERATOR_GET_NEXT_THREAD_ID") & 0xffffffff;
    if (!id) break;
    const char *name = (const char *)(uintptr_t)PG_NATIVE("GET_NAME_OF_SCRIPT_WITH_THIS_ID", id);
    if (!name || !name[0]) continue;
    pg_json_put(&j, first ? "" : ","); first = false;
    pg_json_string(&j, name, 64);
  }
  pg_json_put(&j, "]");
  pthread_mutex_lock(&pg_debug_snapshot_lock);
  memcpy(pg_debug_snapshot, text, sizeof text);
  pthread_mutex_unlock(&pg_debug_snapshot_lock);
}
static void pg_debug_state_json(pg_json *j) {
  pg_json_put(j, "{\"ok\":true,\"status\":%u,\"frames\":%llu,\"context\":%u", PGGameStatus(),
              (unsigned long long)atomic_load(&pg_debug_frames), PGCurrentTouchContext());
  pthread_mutex_lock(&pg_debug_snapshot_lock);
  pg_json_put(j, "%s", pg_debug_snapshot[0] ? pg_debug_snapshot : ",\"scripts\":[]");
  pthread_mutex_unlock(&pg_debug_snapshot_lock);
  char help[600] = "";
  const size_t n = atomic_load(&started) ? pg_engine_help_text(help, sizeof help) : 0;
  pg_json_put(j, ",\"help\":");
  if (n && help[0]) pg_json_string(j, help, sizeof help); else pg_json_put(j, "null");
  pg_json_put(j, "}");
}

// MARK: Game commands, run on the game thread
static pthread_mutex_t pg_debug_caller = PTHREAD_MUTEX_INITIALIZER;   // one request in flight
static pthread_mutex_t pg_debug_lock = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t pg_debug_answered = PTHREAD_COND_INITIALIZER;
static char pg_debug_request[16384];
static pg_json pg_debug_out;
static int pg_debug_state;   // 0 idle, 1 waiting for the game thread, 2 answered
static _Atomic bool pg_debug_pending;

static int pg_debug_hex(char c) { return c >= '0' && c <= '9' ? c - '0' : (c | 32) >= 'a' && (c | 32) <= 'f' ? (c | 32) - 'a' + 10 : -1; }
// "native <hash> [args]": i:N (or a plain number), f:X, b:0/1, u:N (a raw word), s:text (%20 for a space, %XX any
// byte), p:N (an out-parameter of N zeroed words, returned after the call), r:K (the result of the batch's command K,
// counting from 0). Strings and out-parameters live until the end of the batch.
static void pg_debug_native(char *line, pg_json *j, void **allocated, int *allocations, uint64_t *results, int index) {
  char *save = NULL;
  strtok_r(line, " ", &save);
  const char *hashText = strtok_r(NULL, " ", &save);
  const uint64_t hash = hashText ? strtoull(hashText, NULL, 16) : 0;
  uint64_t arguments[32] = {0}; int count = 0;
  struct { uint64_t *at; int words; } outs[8]; int outCount = 0;
  for (char *token; (token = strtok_r(NULL, " ", &save)) && count < 32;) {
    const char kind = token[0] && token[1] == ':' ? token[0] : 'i';
    const char *value = token[0] && token[1] == ':' ? token + 2 : token;
    uint64_t word = 0;
    if (kind == 'f') { const float f = strtof(value, NULL); uint32_t bits; memcpy(&bits, &f, 4); word = bits; }
    else if (kind == 's' && *allocations < 32) {
      char *text = calloc(1, strlen(value) + 1); size_t n = 0;
      for (const char *c = value; *c; c++) {
        if (*c == '%' && pg_debug_hex(c[1]) >= 0 && pg_debug_hex(c[2]) >= 0) { text[n++] = (char)(pg_debug_hex(c[1]) * 16 + pg_debug_hex(c[2])); c += 2; }
        else text[n++] = *c;
      }
      allocated[(*allocations)++] = text; word = (uint64_t)(uintptr_t)text;
    } else if (kind == 'p' && *allocations < 32 && outCount < 8) {
      const int words = atoi(value) < 1 ? 1 : atoi(value) > 32 ? 32 : atoi(value);
      uint64_t *out = calloc((size_t)words, 8);
      allocated[(*allocations)++] = out; word = (uint64_t)(uintptr_t)out;
      outs[outCount].at = out; outs[outCount++].words = words;
    } else if (kind == 'r') { const int k = atoi(value); word = k >= 0 && k < index ? results[k] : 0; }
    else if (kind == 'u') word = strtoull(value, NULL, 0);
    else word = (uint64_t)strtoll(value, NULL, 0);
    arguments[count++] = word;
  }
  uint64_t result[8] = {0};
  if (!pg_asi_native(hash, (uint64_t)(uintptr_t)arguments, (uint32_t)count, (uint64_t)(uintptr_t)result)) {
    pg_json_put(j, "{\"ok\":false,\"error\":\"unknown native 0x%016llx\"}", (unsigned long long)hash);
    return;
  }
  results[index] = result[0];
  pg_json_put(j, "{\"ok\":true,\"r\":");
  pg_debug_word(j, result[0]);
  float v[3]; for (int i = 0; i < 3; i++) memcpy(&v[i], &result[i], 4);
  pg_json_put(j, ",\"v\":[%g,%g,%g]", isfinite(v[0]) ? v[0] : 0, isfinite(v[1]) ? v[1] : 0, isfinite(v[2]) ? v[2] : 0);
  // A result that points at text (GET_LABEL_TEXT, GET_THIS_SCRIPT_NAME): the text too. Only a pointer into a mapped
  // page is read (vm_read_overwrite answers instead of faulting).
  if (result[0] > 65536 && result[0] < (1ull << 47)) {
    char text[257] = ""; vm_size_t got = 0;
    if (vm_read_overwrite(mach_task_self(), (vm_address_t)result[0], 256, (vm_address_t)text, &got) == KERN_SUCCESS && got == 256) {
      size_t n = 0; while (n < 256 && text[n] && ((unsigned char)text[n] >= 32 || text[n] == '\n')) n++;
      if (n && n < 256 && !text[n]) { pg_json_put(j, ",\"s\":"); pg_json_string(j, text, n); }
    }
  }
  if (outCount) {
    pg_json_put(j, ",\"out\":[");
    for (int o = 0; o < outCount; o++) {
      pg_json_put(j, o ? ",[" : "[");
      for (int w = 0; w < outs[o].words; w++) { pg_json_put(j, w ? "," : ""); pg_debug_word(j, outs[o].at[w]); }
      pg_json_put(j, "]");
    }
    pg_json_put(j, "]");
  }
  pg_json_put(j, "}");
}
// Every script frame (pg_engine_script_tick): the snapshot a few times a second, and a waiting batch of game commands.
int pg_engine_debug_warp(float x, float y, float z);   // engine (game/Core/apple_host_state.cpp)
size_t pg_engine_debug_player(char *out, size_t size);
int pg_engine_debug_global(int index, int count, long long *out);
size_t pg_engine_online_save_debug(char *out, size_t size);   // engine: the Online save module's counters   // engine: script globals as ints
static void pg_debug_tick(void) {
  const uint64_t frame = atomic_fetch_add(&pg_debug_frames, 1);
  if (!atomic_load(&pg_debug_used)) return;   // players' games: nothing more each frame
  if (frame % 6 == 0) pg_debug_take_snapshot();
  if (!atomic_load(&pg_debug_pending)) return;
  pthread_mutex_lock(&pg_debug_lock);
  if (pg_debug_state == 1) {
    void *allocated[32]; uint64_t results[64] = {0}; int allocations = 0, index = 0;
    pg_json_put(&pg_debug_out, "{\"ok\":true,\"results\":[");
    char *save = NULL; bool first = true;
    for (char *command = strtok_r(pg_debug_request, ";", &save); command && index < 64; command = strtok_r(NULL, ";", &save), index++) {
      while (*command == ' ') command++;
      if (!*command) continue;
      pg_json_put(&pg_debug_out, first ? "" : ","); first = false;
      if (!strncmp(command, "native ", 7)) pg_debug_native(command, &pg_debug_out, allocated, &allocations, results, index);
      // warp x y z: the local player moved from inside the engine (scripts' teleports from here are ignored in GTA
      // Online); player: where the player is and what holds it still (interior collision tests, 2026-11-12).
      else if (!strncmp(command, "warp ", 5)) {
        float x = 0, y = 0, z = 0;
        const int read = sscanf(command + 5, "%f %f %f", &x, &y, &z);
        pg_json_put(&pg_debug_out, "{\"ok\":%s}", read == 3 && pg_engine_debug_warp(x, y, z) ? "true" : "false");
      } else if (!strncmp(command, "global ", 7)) {
        // global <index> [count]: script globals as ints (lab reads of the scripts' state, e.g. GlobalPlayerBD fields).
        int index = -1, count = 1; long long values[64];
        sscanf(command + 7, "%d %d", &index, &count);
        const int read = pg_engine_debug_global(index, count, values);
        pg_json_put(&pg_debug_out, "{\"ok\":%s,\"index\":%d,\"values\":[", read > 0 ? "true" : "false", index);
        for (int i = 0; i < read; i++) pg_json_put(&pg_debug_out, i ? ",%lld" : "%lld", values[i]);
        pg_json_put(&pg_debug_out, "]}");
      } else if (!strcmp(command, "player")) {
        char state[256] = "";
        pg_json_put(&pg_debug_out, pg_engine_debug_player(state, sizeof state) ? "{\"ok\":true,\"player\":%s}" : "{\"ok\":false%s}", state);
      }
      else { pg_json_put(&pg_debug_out, "{\"ok\":false,\"error\":"); pg_json_string(&pg_debug_out, command, 80); pg_json_put(&pg_debug_out, "}"); }
    }
    pg_json_put(&pg_debug_out, "]}");
    for (int i = 0; i < allocations; i++) free(allocated[i]);
    pg_debug_state = 2;
    pthread_cond_signal(&pg_debug_answered);
  }
  pthread_mutex_unlock(&pg_debug_lock);
}
static void pg_debug_on_game_thread(const char *command, pg_json *j) {
  pthread_mutex_lock(&pg_debug_caller);
  pthread_mutex_lock(&pg_debug_lock);
  snprintf(pg_debug_request, sizeof pg_debug_request, "%s", command);
  pg_debug_out = *j;
  pg_debug_state = 1;
  atomic_store(&pg_debug_pending, true);
  struct timespec until; clock_gettime(CLOCK_REALTIME, &until); until.tv_sec += 10;
  while (pg_debug_state == 1 && pthread_cond_timedwait(&pg_debug_answered, &pg_debug_lock, &until) != ETIMEDOUT) {}
  const bool answered = pg_debug_state == 2;
  if (answered) *j = pg_debug_out;
  pg_debug_state = 0;
  atomic_store(&pg_debug_pending, false);
  pthread_mutex_unlock(&pg_debug_lock);
  pthread_mutex_unlock(&pg_debug_caller);
  if (!answered) pg_json_put(j, "{\"ok\":false,\"error\":\"no script frame for 10 s (loading or paused)\"}");
}

// MARK: Commands
void PGDebugCommand(const char *command, char *reply, size_t size) {
  pg_json j = {reply, size};
  reply[0] = 0;
  char word[16] = ""; sscanf(command, "%15s", word);
  const char *rest = command + strlen(word);
  atomic_store(&pg_debug_used, true);
  if (!atomic_load(&started) && strcmp(word, "ping")) { pg_json_put(&j, "{\"ok\":false,\"error\":\"the engine isn't running yet\"}"); return; }
  if (!strcmp(word, "ping")) {
    pg_json_put(&j, "{\"ok\":true,\"engine\":%s,\"frames\":%llu}", atomic_load(&started) ? "true" : "false", (unsigned long long)atomic_load(&pg_debug_frames));
  } else if (!strcmp(word, "state")) {
    pg_debug_state_json(&j);
  } else if (!strcmp(word, "mem")) {
    PGLogMemoryBreakdown(strstr(rest, "shaders") ? "debug, shaders" : "debug");
    pg_json_put(&j, "{\"ok\":true}");
  } else if (!strcmp(word, "native") || !strcmp(word, "warp") || !strcmp(word, "player") || !strcmp(word, "global")) {
    pg_debug_on_game_thread(command, &j);
  } else if (!strcmp(word, "gget")) {
    // gget <index> [count]: script globals
    unsigned long long index = 0, count = 1;
    sscanf(rest, "%lli %lli", &index, &count);
    if (count > 4096) count = 4096;
    pg_json_put(&j, "{\"ok\":true,\"index\":%llu,\"values\":[", index);
    for (uint64_t i = 0; i < count; i++) {
      const uint64_t *at = pg_engine_script_global((unsigned)(index + i));
      pg_json_put(&j, i ? "," : "");
      if (at) pg_debug_word(&j, *at); else pg_json_put(&j, "null");
    }
    pg_json_put(&j, "]}");
  } else if (!strcmp(word, "gset")) {
    // gset <index> <value>: i:N (or a number), f:X, u:N
    unsigned long long index = 0; char value[64] = "";
    sscanf(rest, "%lli %63s", &index, value);
    uint64_t *at = pg_engine_script_global((unsigned)index);
    if (!at || !value[0]) { pg_json_put(&j, "{\"ok\":false,\"error\":\"no such global\"}"); return; }
    uint64_t bits = 0;
    if (value[0] == 'f' && value[1] == ':') { const float f = strtof(value + 2, NULL); uint32_t b; memcpy(&b, &f, 4); bits = b; }
    else if (value[0] == 'u' && value[1] == ':') bits = strtoull(value + 2, NULL, 0);
    else bits = (uint64_t)strtoll(value[1] == ':' ? value + 2 : value, NULL, 0);
    *at = bits;
    pg_json_put(&j, "{\"ok\":true}");
  } else if (!strcmp(word, "savestate")) {
    // savestate: GTA Online's save-on-leave module (engine core/apple_online_save.cpp) counters, read from here.
    char state[512] = "";
    pg_engine_online_save_debug(state, sizeof state);
    pg_json_put(&j, "{\"ok\":true,\"save\":%s}", state[0] ? state : "{}");
  } else if (!strcmp(word, "netguard")) {
    // netguard: the network guard's counts per other player (GTA-447; engine NetworkEventTypes.cpp), nothing reset.
    char report[8192] = "";
    pg_engine_netguard_peek(report, sizeof report);
    pg_json_put(&j, "{\"ok\":true,\"senders\":%s}", report[0] ? report : "[]");
  } else if (!strcmp(word, "hud")) {
    int piece = -1; double dx = 0, dy = 0, scale = 1;
    if (sscanf(rest, "%d %lf %lf %lf", &piece, &dx, &dy, &scale) < 3 || piece < 0 || piece > 5) { pg_json_put(&j, "{\"ok\":false,\"error\":\"hud <piece 0-5> <dx> <dy> [scale]\"}"); return; }
    PGSetHudPiece(piece, dx, dy, scale);
    pg_json_put(&j, "{\"ok\":true}");
  } else {
    pg_json_put(&j, "{\"ok\":false,\"error\":\"not on the native engine: %s\"}", word);
  }
}
