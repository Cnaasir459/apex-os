#[cfg(target_os = "ios")]
pub fn install() {
    use std::os::fd::AsRawFd;
    let Some(home) = std::env::var_os("HOME") else { return };
    let dir = std::path::PathBuf::from(home).join("Documents");
    let path = dir.join("apex-os-runtime.log");
    if path.exists() { let _ = std::fs::rename(&path, dir.join("apex-os-previous.log")); }
    if let Ok(file) = std::fs::OpenOptions::new().create(true).append(true).open(&path) {
        extern "C" { fn dup2(from: i32, to: i32) -> i32; }
        unsafe { dup2(file.as_raw_fd(), 2); }
        eprintln!("[diagnostics] build {} | device RAM {} MB | available {} MB", env!("CARGO_PKG_VERSION"),
            crate::performance::physical_memory() >> 20, crate::performance::available_memory().unwrap_or(0) >> 20);
    }

    std::panic::set_hook(Box::new(|info| {
        eprintln!("[CRASH/PANIC] {info}");
        if let Some(home) = std::env::var_os("HOME") {
            let crash_log = std::path::PathBuf::from(home).join("Documents/apex-os-crash.log");
            let _ = std::fs::write(crash_log, format!("[CRASH] {info}\n"));
        }
    }));
}

#[cfg(not(target_os = "ios"))]
pub fn install() {}

pub fn trim() {
    #[cfg(target_os = "ios")]
    if let Some(home) = std::env::var_os("HOME") {
        let path = std::path::PathBuf::from(home).join("Documents/apex-os-runtime.log");
        if std::fs::metadata(&path).map(|m| m.len() > 4 << 20).unwrap_or(false) {
            // stderr is opened O_APPEND, so it stays usable after truncation.
            if let Ok(file) = std::fs::OpenOptions::new().write(true).open(path) { let _ = file.set_len(0); }
        }
    }
}

/// Wire-safe JSON string escaping: preserves UTF-8 bytes >= 128 verbatim
/// and escapes control characters (< 0x20) as `\uXXXX`.
pub fn escape_json_utf8(s: &str) -> String {
    let mut out = String::with_capacity(s.len());
    for ch in s.chars() {
        match ch {
            '"' => out.push_str("\\\""),
            '\\' => out.push_str("\\\\"),
            c if (c as u32) < 0x20 => {
                use std::fmt::Write;
                let _ = write!(out, "\\u{:04x}", c as u32);
            }
            c => out.push(c),
        }
    }
    out
}

/// Truncates a string to at most `max_bytes` without splitting a UTF-8 code point.
pub fn truncate_utf8_boundary(s: &str, max_bytes: usize) -> &str {
    if s.len() <= max_bytes { return s; }
    let mut end = max_bytes;
    while end > 0 && !s.is_char_boundary(end) {
        end -= 1;
    }
    &s[..end]
}
