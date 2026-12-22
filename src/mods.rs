// Apex OS - mods.rs
// Read-only inspection of Documents/Mods. This build has no RPF or script
// replacement loader, so nothing here is ever mounted, patched, moved, or
// deleted. The scanner only reads directory metadata (and never game data).

use serde_json::{json, Value};
use std::path::{Path, PathBuf};

const MAX_ITEMS: usize = 500;
const MAX_DEPTH: usize = 3;

#[derive(Clone, Debug)]
pub struct ModItem {
    pub name: String,
    pub relative_path: String,
    pub kind: &'static str,
    pub status: &'static str,
    pub size_bytes: u64,
    pub message: String,
}

#[derive(Clone, Debug)]
pub struct ModsReport {
    pub folder: String,
    pub exists: bool,
    pub total_files: usize,
    pub total_bytes: u64,
    pub items: Vec<ModItem>,
    pub summary: String,
}

pub fn mods_dir(doc_root: &Path) -> PathBuf {
    let upper = doc_root.join("Mods");
    if upper.is_dir() {
        return upper;
    }
    let lower = doc_root.join("mods");
    if lower.is_dir() {
        return lower;
    }
    upper
}

fn classify(name: &str) -> (&'static str, &'static str, String) {
    let lower = name.to_ascii_lowercase();
    let ext = lower.rsplit_once('.').map(|(_, ext)| ext).unwrap_or("");
    match ext {
        "rpf" => (
            "rpf",
            "not-loaded",
            "RPF archive. This build does not mount or replace RPF archives. No size or content check against the installed game data is performed, so this file is left untouched; a mismatch here is not proof of corruption, and files are not copied into the game.".to_string(),
        ),
        "off" => (
            "disabled-mod",
            "ignored",
            "Disabled file (.off). There is no mod loader in this build, so .off is not interpreted or acted on; the file is left untouched.".to_string(),
        ),
        "asi" | "dll" | "so" | "dylib" | "exe" => (
            "native-code",
            "unsupported",
            "Native code or a native mod library. These are not loaded on iOS by this build.".to_string(),
        ),
        "zip" | "rar" | "7z" | "tar" | "gz" => (
            "archive",
            "unsupported",
            "Archive file. It is not extracted or loaded automatically; extract nothing into the game folder from here.".to_string(),
        ),
        "torrent" => (
            "torrent",
            "ignored",
            "Torrent file. It is not game data and is ignored; it is never opened or downloaded.".to_string(),
        ),
        "lua" | "cs" | "vb" | "xml" | "meta" | "yft" | "ytd" | "ydr" | "ymap" | "json" => (
            "mod-file",
            "not-loaded",
            "Mod script/data file. This build has no mod loader, so the file is not loaded and the game's data is not modified.".to_string(),
        ),
        _ => (
            "file",
            "not-loaded",
            "Not loaded. This build has no mod replacement or script loader; the file is only listed for inspection.".to_string(),
        ),
    }
}

fn walk(
    dir: &Path,
    relative: &str,
    depth: usize,
    items: &mut Vec<ModItem>,
    total_files: &mut usize,
    total_bytes: &mut u64,
) {
    let Ok(entries) = std::fs::read_dir(dir) else {
        return;
    };
    let mut entries: Vec<_> = entries.flatten().collect();
    entries.sort_by_key(|entry| entry.file_name());
    for entry in entries {
        let name = entry.file_name().to_string_lossy().into_owned();
        if name.starts_with('.') {
            continue;
        }
        let rel = if relative.is_empty() {
            name.clone()
        } else {
            format!("{relative}/{name}")
        };
        let Ok(file_type) = entry.file_type() else {
            continue;
        };
        if file_type.is_symlink() {
            continue;
        }
        if file_type.is_dir() {
            if depth < MAX_DEPTH {
                walk(
                    &entry.path(),
                    &rel,
                    depth + 1,
                    items,
                    total_files,
                    total_bytes,
                );
            }
            continue;
        }
        if !file_type.is_file() {
            continue;
        }
        let size = entry.metadata().map(|metadata| metadata.len()).unwrap_or(0);
        *total_files += 1;
        *total_bytes = total_bytes.saturating_add(size);
        if items.len() >= MAX_ITEMS {
            continue;
        }
        let (kind, status, message) = classify(&name);
        items.push(ModItem {
            name,
            relative_path: rel,
            kind,
            status,
            size_bytes: size,
            message,
        });
    }
}

pub fn inspect(doc_root: &Path) -> ModsReport {
    let dir = mods_dir(doc_root);
    let lower = dir.file_name().map(|name| name == "mods").unwrap_or(false);
    let folder = if lower {
        "On My iPhone › APEX OS › mods"
    } else {
        "On My iPhone › APEX OS › Mods"
    }
    .to_string();
    let mut report = ModsReport {
        folder,
        exists: dir.is_dir(),
        total_files: 0,
        total_bytes: 0,
        items: Vec::new(),
        summary: String::new(),
    };
    if !report.exists {
        report.summary = "No Documents/Mods folder found. Mod mounting is not implemented in this build; no mods are loaded by Play.".to_string();
        return report;
    }
    let mut total_files = 0usize;
    let mut total_bytes = 0u64;
    walk(
        &dir,
        "",
        0,
        &mut report.items,
        &mut total_files,
        &mut total_bytes,
    );
    report.total_files = total_files;
    report.total_bytes = total_bytes;
    report.summary = if total_files == 0 {
        "Documents/Mods is empty. Mod mounting is not implemented in this build; no mods are loaded by Play.".to_string()
    } else {
        format!(
            "{} file(s) found. None are mounted, patched, copied, moved, or deleted by this build; all entries are inspection-only.",
            total_files
        )
    };
    if total_files > report.items.len() {
        report.summary.push_str(&format!(
            " Only the first {} entries are listed.",
            report.items.len()
        ));
    }
    eprintln!("[mods] {}", report.summary);
    for item in report.items.iter().take(8) {
        eprintln!(
            "[mods] {} [{}] {} bytes — {}",
            item.relative_path, item.kind, item.size_bytes, item.message
        );
    }
    report
}

pub fn report_json(report: &ModsReport) -> Value {
    let items: Vec<Value> = report
        .items
        .iter()
        .map(|item| {
            json!({
                "name": item.name,
                "relativePath": item.relative_path,
                "kind": item.kind,
                "status": item.status,
                "sizeBytes": item.size_bytes,
                "message": item.message,
            })
        })
        .collect();
    json!({
        "folder": report.folder,
        "exists": report.exists,
        "totalFiles": report.total_files,
        "totalBytes": report.total_bytes,
        "items": items,
        "mountingAvailable": false,
        "summary": report.summary,
    })
}

#[cfg(target_os = "ios")]
mod ffi {
    use super::*;
    use std::ffi::CString;
    use std::sync::Mutex;

    static RESULT: Mutex<Option<CString>> = Mutex::new(None);

    #[no_mangle]
    pub extern "C" fn muguet_check_mods() -> *const std::ffi::c_char {
        let report = super::inspect(&crate::config::support_dir());
        let value = super::report_json(&report);
        let mut guard = RESULT
            .lock()
            .unwrap_or_else(|poisoned| poisoned.into_inner());
        *guard = CString::new(value.to_string()).ok();
        match guard.as_ref() {
            Some(text) => text.as_ptr(),
            None => std::ptr::null(),
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::sync::atomic::{AtomicU64, Ordering};

    static NEXT: AtomicU64 = AtomicU64::new(0);

    #[test]
    fn missing_mods_folder_is_reported_without_creating_it() {
        let root = std::env::temp_dir().join(format!(
            "apex-os-mods-{}-{}",
            std::process::id(),
            NEXT.fetch_add(1, Ordering::Relaxed)
        ));
        std::fs::create_dir_all(&root).unwrap();
        let report = inspect(&root);
        assert!(!report.exists);
        assert!(!root.join("Mods").exists());
        assert!(report.summary.contains("not implemented"));
        std::fs::remove_dir_all(root).unwrap();
    }

    #[test]
    fn classifies_files_read_only_and_keeps_their_bytes() {
        let root = std::env::temp_dir().join(format!(
            "apex-os-mods-{}-{}",
            std::process::id(),
            NEXT.fetch_add(1, Ordering::Relaxed)
        ));
        let mods = root.join("Mods");
        std::fs::create_dir_all(mods.join("nested")).unwrap();
        let rpf = mods.join("v_int_44.rpf");
        std::fs::File::create(&rpf)
            .unwrap()
            .set_len(43_300_000)
            .unwrap();
        std::fs::write(mods.join("script.off"), b"disabled").unwrap();
        std::fs::write(mods.join("nested/trainer.asi"), b"native").unwrap();
        std::fs::write(mods.join("pack.zip"), b"zip").unwrap();
        std::fs::write(mods.join("notes.torrent"), b"torrent").unwrap();
        let report = inspect(&root);
        assert!(report.exists);
        assert_eq!(report.total_files, 5);
        let kinds: Vec<&str> = report.items.iter().map(|item| item.kind).collect();
        assert!(kinds.contains(&"rpf"));
        assert!(kinds.contains(&"disabled-mod"));
        assert!(kinds.contains(&"native-code"));
        assert!(kinds.contains(&"archive"));
        assert!(kinds.contains(&"torrent"));
        let json = report_json(&report);
        assert_eq!(json["mountingAvailable"], false);
        assert_eq!(
            report
                .items
                .iter()
                .find(|item| item.name == "v_int_44.rpf")
                .unwrap()
                .size_bytes,
            43_300_000
        );
        // Inspection must not alter, move, or delete user files.
        assert_eq!(std::fs::metadata(&rpf).unwrap().len(), 43_300_000);
        assert!(mods.join("script.off").is_file());
        assert!(mods.join("nested/trainer.asi").is_file());
        std::fs::remove_dir_all(root).unwrap();
    }
}
