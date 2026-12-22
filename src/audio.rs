// Apex OS - audio.rs
// Constantin Clerc (c22dev) - 0.1

use crate::RT;
use cpal::traits::{DeviceTrait, HostTrait, StreamTrait};
use std::sync::atomic::{AtomicBool, AtomicI32, AtomicU64, Ordering};

static UNDERRUN_FRAMES: AtomicU64 = AtomicU64::new(0);
static CALLBACKS: AtomicU64 = AtomicU64::new(0);

static STARTED: AtomicBool = AtomicBool::new(false);

const RING_HEADER_BYTES: usize = 64;
const BYTES_PER_FRAME: usize = 2 * std::mem::size_of::<f32>();

fn ring_mask(capacity: u32) -> anyhow::Result<u32> {
    anyhow::ensure!(
        capacity > 0,
        "audio ring capacity must be greater than zero"
    );
    anyhow::ensure!(
        capacity.is_power_of_two(),
        "audio ring capacity {capacity} is not a power of two"
    );
    Ok(capacity - 1)
}

fn ring_data_address(base: usize, len: usize, ring: u64, capacity: u32) -> anyhow::Result<usize> {
    let _ = ring_mask(capacity)?;
    let ring_offset = usize::try_from(ring).map_err(|_| {
        anyhow::anyhow!("audio ring offset {ring} does not fit in the address space")
    })?;
    let ring_addr = base.checked_add(ring_offset).ok_or_else(|| {
        anyhow::anyhow!("audio ring offset {ring} overflows the wasm memory address")
    })?;
    anyhow::ensure!(
        ring_addr % std::mem::align_of::<AtomicI32>() == 0,
        "audio ring header at 0x{ring_addr:x} is not aligned for atomic access"
    );
    let frames_bytes = (capacity as usize)
        .checked_mul(BYTES_PER_FRAME)
        .ok_or_else(|| anyhow::anyhow!("audio ring capacity {capacity} bytes overflow"))?;
    let data_addr = ring_addr
        .checked_add(RING_HEADER_BYTES)
        .ok_or_else(|| anyhow::anyhow!("audio ring header overflows the wasm memory address"))?;
    let data_end = data_addr.checked_add(frames_bytes).ok_or_else(|| {
        anyhow::anyhow!("audio ring capacity {capacity} overflows the wasm memory address")
    })?;
    let limit = base
        .checked_add(len)
        .ok_or_else(|| anyhow::anyhow!("wasm memory address range overflows"))?;
    anyhow::ensure!(
        data_end <= limit,
        "audio ring (0x{ring:x}, {capacity} frames) exceeds wasm memory ({len} bytes)"
    );
    Ok(data_addr)
}

#[inline]
fn frame_byte_offset(frame: u32, mask: u32) -> usize {
    ((frame & mask) as usize) * BYTES_PER_FRAME
}

pub fn start(ring: u64, capacity: u32) {
    if STARTED.swap(true, Ordering::SeqCst) || std::env::var("MUGUET_MUTE").is_ok() {
        return;
    }

    std::thread::Builder::new()
        .name("audio".into())
        .spawn(move || match play(ring, capacity) {
            Ok(stream) => {
                eprintln!("[audio] CoreAudio output started (ring 0x{ring:x}, {capacity} frames)");
                let _keep = stream;
                loop {
                    std::thread::park();
                }
            }
            Err(e) => eprintln!("[audio] no output: {e:#}"),
        })
        .expect("spawn audio thread");
}

fn play(ring: u64, capacity: u32) -> anyhow::Result<cpal::Stream> {
    let mask = ring_mask(capacity)?;
    let runtime = RT.get().ok_or_else(|| {
        anyhow::anyhow!("audio ring requested before the wasm runtime was initialized")
    })?;
    let (base, len) = crate::mem_base_len(&runtime.mem);
    let base = base as usize;
    let data_addr = ring_data_address(base, len, ring, capacity)?;
    let ring_bytes = (capacity as usize)
        .checked_mul(BYTES_PER_FRAME)
        .ok_or_else(|| anyhow::anyhow!("audio ring capacity {capacity} bytes overflow"))?;

    let host = cpal::default_host();
    let device = host
        .default_output_device()
        .ok_or_else(|| anyhow::anyhow!("no default output device"))?;
    let config = cpal::StreamConfig {
        channels: 2,
        sample_rate: 48000,
        buffer_size: cpal::BufferSize::Default,
    };
    let hdr = move |i: usize| -> &'static AtomicI32 {
        unsafe { &*((base + ring as usize + 4 * i) as *const AtomicI32) }
    };
    let stream = device.build_output_stream(
        config,
        move |out: &mut [f32], _| {
            let frames = out.len() / 2;
            let read = hdr(1).load(Ordering::SeqCst) as u32;
            let write = hdr(0).load(Ordering::SeqCst) as u32;
            let take = (write.wrapping_sub(read) as usize).min(frames);
            let mut copied = 0;
            for i in 0..take {
                let at = frame_byte_offset(read.wrapping_add(i as u32), mask);
                if at + BYTES_PER_FRAME > ring_bytes {
                    break;
                }
                let p = data_addr + at;
                out[2 * i] = unsafe { std::ptr::read_unaligned(p as *const f32) };
                out[2 * i + 1] = unsafe {
                    std::ptr::read_unaligned((p + std::mem::size_of::<f32>()) as *const f32)
                };
                copied = i + 1;
            }
            for s in &mut out[copied * 2..] {
                *s = 0.0;
            }
            UNDERRUN_FRAMES.fetch_add((frames - copied) as u64, Ordering::Relaxed);
            CALLBACKS.fetch_add(1, Ordering::Relaxed);
            hdr(1).store(read.wrapping_add(copied as u32) as i32, Ordering::SeqCst);
            hdr(3).fetch_add(1, Ordering::SeqCst);
        },
        |e| eprintln!("[audio] stream error: {e}"),
        None,
    )?;
    stream.play()?;

    std::thread::spawn(move || {
        let mut last_w = hdr(0).load(Ordering::SeqCst) as u32;
        let mut last_u = 0;
        let mut last_c = 0;
        loop {
            std::thread::sleep(std::time::Duration::from_secs(5));
            let w = hdr(0).load(Ordering::SeqCst) as u32;
            let (u, c) = (
                UNDERRUN_FRAMES.load(Ordering::Relaxed),
                CALLBACKS.load(Ordering::Relaxed),
            );
            eprintln!("[audio] mixer produced {:.0} frames/s (needs 48000), underrun {:.0} frames/s, {} callbacks/s, ring fill {}",
                w.wrapping_sub(last_w) as f64 / 5.0, (u - last_u) as f64 / 5.0, (c - last_c) / 5, w.wrapping_sub(hdr(1).load(Ordering::SeqCst) as u32));
            last_w = w;
            last_u = u;
            last_c = c;
        }
    });
    Ok(stream)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn ring_capacity_must_be_nonzero() {
        let err = ring_mask(0).unwrap_err().to_string();
        assert!(err.contains("greater than zero"), "unexpected error: {err}");
    }

    #[test]
    fn ring_capacity_must_be_a_power_of_two() {
        for capacity in [3, 5, 6, 1000, u32::MAX] {
            let err = ring_mask(capacity).unwrap_err().to_string();
            assert!(
                err.contains("not a power of two"),
                "capacity {capacity}: {err}"
            );
        }
    }

    #[test]
    fn ring_capacity_accepts_powers_of_two() {
        assert_eq!(ring_mask(1).unwrap(), 0);
        assert_eq!(ring_mask(2).unwrap(), 1);
        assert_eq!(ring_mask(4096).unwrap(), 4095);
    }

    #[test]
    fn ring_layout_is_bounds_checked_and_alignment_checked() {
        assert_eq!(
            ring_data_address(4096, 8192, 256, 1024).unwrap(),
            4096 + 256 + RING_HEADER_BYTES
        );
        // Header plus eight stereo f32 frames need 64 + 64 = 128 bytes.
        assert!(ring_data_address(4096, 100, 0, 8).is_err());
        // The atomic header must be 4-byte aligned.
        assert!(ring_data_address(4096, 8192, 2, 8).is_err());
        assert!(ring_data_address(4096, 8192, 0, 0).is_err());
        assert!(ring_data_address(4096, 8192, 0, 12).is_err());
    }

    #[test]
    fn frame_offsets_wrap_at_ring_capacity() {
        let mask = ring_mask(4).unwrap();
        assert_eq!(frame_byte_offset(0, mask), 0);
        assert_eq!(frame_byte_offset(1, mask), BYTES_PER_FRAME);
        assert_eq!(frame_byte_offset(3, mask), 3 * BYTES_PER_FRAME);
        assert_eq!(frame_byte_offset(4, mask), 0);
        assert_eq!(frame_byte_offset(7, mask), 3 * BYTES_PER_FRAME);
    }
}
