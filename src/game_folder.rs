// Apex OS - game_folder.rs
// Automatic detection and metadata-only validation of extracted game folders.

use crate::game_data;
use serde_json::{json, Value};
use std::path::{Component, Path, PathBuf};
use std::sync::Mutex;

pub const SELECTION_FILE: &str = "game-folder.json";
const SHADER_INDEX_LIMIT: u64 = 64 << 20;
const SKIP_CHILDREN: &[&str] = &["saves", "mods", "missing-game-data", "logs", "data", "b"];

static SELECTED: Mutex<Option<PathBuf>> = Mutex::new(None);

#[derive(Clone, Debug)]
pub struct Candidate {
    pub base: PathBuf,
    pub data: PathBuf,
    pub layout: &'static str,
    pub origin: &'static str,
}

#[derive(Clone, Debug)]
pub struct Issue {
    pub kind: &'static str,
    pub path: String,
    pub expected_location: String,
    pub reason: String,
    pub action: String,
    pub expected_bytes: Option<u64>,
    pub actual_bytes: Option<u64>,
}

#[derive(Clone, Debug)]
pub struct FolderReport {
    pub state: &'static str,
    pub path: Option<PathBuf>,
    pub data: Option<PathBuf>,
    pub layout: &'static str,
    pub manifest_ok: bool,
    pub shaders_ok: bool,
    pub files_verified: usize,
    pub total_bytes: u64,
    pub build: Option<String>,
    pub verified_resources: Vec<String>,
    pub issue: Option<Issue>,
    pub candidates: usize,
    pub message: String,
}

fn lock_selected() -> std::sync::MutexGuard<'static, Option<PathBuf>> {
    SELECTED
        .lock()
        .unwrap_or_else(|poisoned| poisoned.into_inner())
}

fn cached_selected() -> Option<PathBuf> {
    lock_selected().clone()
}

fn remember_selected(path: PathBuf) {
    *lock_selected() = Some(path);
}

pub fn forget_cached() {
    *lock_selected() = None;
}

fn candidate_for_base(base: &Path, origin: &'static str) -> Option<Candidate> {
    if !base.is_dir() {
        return None;
    }
    let data_dir = base.join("data");
    let (data, layout) = if data_dir.join("manifest.json").is_file() {
        (data_dir, "data")
    } else if base.join("manifest.json").is_file() {
        (base.to_path_buf(), "root")
    } else if data_dir.is_dir() {
        (data_dir, "data")
    } else if base.join("b").is_dir() {
        (data_dir, "data")
    } else {
        return None;
    };
    Some(Candidate {
        base: base.to_path_buf(),
        data,
        layout,
        origin,
    })
}

fn read_selection(doc_root: &Path) -> Option<PathBuf> {
    let text = std::fs::read_to_string(doc_root.join(SELECTION_FILE)).ok()?;
    let value: Value = serde_json::from_str(&text).ok()?;
    let rel = value.get("path").and_then(Value::as_str)?;
    if rel.is_empty() {
        return Some(doc_root.to_path_buf());
    }
    let rel_path = Path::new(rel);
    if rel_path.is_absolute()
        || !rel_path
            .components()
            .all(|c| matches!(c, Component::Normal(_)))
    {
        return None;
    }
    Some(doc_root.join(rel_path))
}

fn write_selection(doc_root: &Path, base: &Path) {
    let Ok(rel) = base.strip_prefix(doc_root) else {
        return;
    };
    let rel = rel.to_string_lossy().replace('\\', "/");
    let value = json!({"version": 1, "path": rel});
    if let Ok(text) = serde_json::to_string_pretty(&value) {
        let _ = std::fs::write(doc_root.join(SELECTION_FILE), text);
    }
}

fn clear_selection(doc_root: &Path) {
    let _ = std::fs::remove_file(doc_root.join(SELECTION_FILE));
}

/// Persist a folder chosen by ZIP import or by a manual scan.
pub fn select_root(doc_root: &Path, base: &Path) {
    if !doc_root.exists() {
        return;
    }
    write_selection(doc_root, base);
    remember_selected(base.to_path_buf());
}

/// Folder passed to the game loader before/without a full scan.
pub fn active_root(doc_root: &Path) -> PathBuf {
    if let Some(path) = cached_selected() {
        if path.is_dir()
            && (path.join("data").is_dir()
                || path.join("b").is_dir()
                || path.join("manifest.json").is_file())
        {
            return path;
        }
    }
    if let Some(candidate) = discover_candidates(doc_root).into_iter().next() {
        remember_selected(candidate.base.clone());
        return candidate.base;
    }
    legacy_root(doc_root)
}

fn legacy_root(doc_root: &Path) -> PathBuf {
    let dir = doc_root.join("game");
    let old = dir.join("gamedat");
    if !dir.join("data").exists() && old.join("data/manifest.json").exists() {
        old
    } else {
        dir
    }
}

/// The directory holding `manifest.json` for a detected game root.
pub fn data_dir_for_root(root: &Path) -> PathBuf {
    if root.join("data/manifest.json").is_file() {
        root.join("data")
    } else if root.join("manifest.json").is_file() {
        root.to_path_buf()
    } else {
        root.join("data")
    }
}

/// First valid-looking shader build folder under `b/`.
pub fn find_build(root: &Path) -> Option<PathBuf> {
    let mut builds: Vec<PathBuf> = std::fs::read_dir(root.join("b"))
        .ok()?
        .flatten()
        .filter(|entry| entry.file_type().map(|t| t.is_dir()).unwrap_or(false))
        .map(|entry| entry.path())
        .filter(|path| path.join("shaders/index.json").is_file())
        .collect();
    builds.sort();
    builds.into_iter().next()
}

fn display_base(doc_root: &Path, base: &Path) -> String {
    match base.strip_prefix(doc_root) {
        Ok(relative) if relative.as_os_str().is_empty() => "On My iPhone › APEX OS".to_string(),
        Ok(relative) => format!(
            "On My iPhone › APEX OS › {}",
            relative.to_string_lossy().replace('\\', "/")
        ),
        Err(_) => base.display().to_string(),
    }
}

fn relative_path(doc_root: &Path, path: &Path) -> String {
    path.strip_prefix(doc_root)
        .map(|p| p.to_string_lossy().replace('\\', "/"))
        .unwrap_or_else(|_| path.display().to_string())
}

pub fn discover_candidates(doc_root: &Path) -> Vec<Candidate> {
    let mut out: Vec<Candidate> = Vec::new();
    let mut push = |candidate: Option<Candidate>, out: &mut Vec<Candidate>| {
        if let Some(candidate) = candidate {
            if out.iter().all(|existing| existing.base != candidate.base) {
                out.push(candidate);
            }
        }
    };
    if let Some(selected) = read_selection(doc_root) {
        push(candidate_for_base(&selected, "persisted"), &mut out);
    }
    push(candidate_for_base(doc_root, "documents"), &mut out);
    push(
        candidate_for_base(&doc_root.join("game"), "child"),
        &mut out,
    );
    let mut children: Vec<PathBuf> = std::fs::read_dir(doc_root)
        .map(|entries| {
            entries
                .flatten()
                .filter(|entry| {
                    let name = entry.file_name();
                    let name = name.to_string_lossy();
                    if name.starts_with('.')
                        || SKIP_CHILDREN.iter().any(|s| s.eq_ignore_ascii_case(&name))
                    {
                        return false;
                    }
                    entry
                        .file_type()
                        .map(|t| t.is_dir() && !t.is_symlink())
                        .unwrap_or(false)
                })
                .map(|entry| entry.path())
                .collect()
        })
        .unwrap_or_default();
    children.sort_by(|a, b| {
        let a = a
            .file_name()
            .unwrap_or_default()
            .to_string_lossy()
            .to_lowercase();
        let b = b
            .file_name()
            .unwrap_or_default()
            .to_string_lossy()
            .to_lowercase();
        a.cmp(&b)
    });
    for child in children {
        push(candidate_for_base(&child, "child"), &mut out);
    }
    out
}

fn issue_from_violation(
    doc_root: &Path,
    candidate: &Candidate,
    violation: &game_data::Violation,
) -> Issue {
    let data_rel = relative_path(doc_root, &candidate.data);
    let (expected_location, reason, action) = match violation.kind {
        "missing_manifest" => (
            format!("{data_rel}/manifest.json"),
            "The extracted folder does not contain data/manifest.json.".to_string(),
            "In Files, open On My iPhone › APEX OS and make sure the extracted game folder contains data/manifest.json and b/<build>/shaders/index.json. Copy both the complete data and b folders into the folder, or use Import game data .zip in the launcher.".to_string(),
        ),
        "missing_file" => (
            format!("{data_rel}/{}", violation.path),
            format!("Required game file is missing: {}", violation.path),
            "Copy the complete data folder from your extracted game again. Do not rename, move, or delete files inside it.".to_string(),
        ),
        "size_mismatch" => (
            format!("{data_rel}/{}", violation.path),
            match (violation.expected_bytes, violation.actual_bytes) {
                (Some(expected), Some(actual)) => format!("{} is incomplete: expected {} bytes, found {} bytes.", violation.path, expected, actual),
                _ => format!("{} does not match the size recorded in manifest.json.", violation.path),
            },
            "This file is truncated or comes from a different build. Copy the complete, matching game data again, or re-import the original game.zip.".to_string(),
        ),
        "invalid_path" => (
            format!("{data_rel}/manifest.json"),
            format!("manifest.json contains an unsafe or invalid path: {}", violation.path),
            "Use an unmodified manifest.json from a complete compatible game data copy.".to_string(),
        ),
        "manifest_too_large" => (
            format!("{data_rel}/manifest.json"),
            "manifest.json is larger than the 64 MB safety limit.".to_string(),
            "Use an unmodified manifest.json from a complete compatible game data copy.".to_string(),
        ),
        "invalid_manifest" | "empty_manifest" => (
            format!("{data_rel}/manifest.json"),
            violation.message.clone(),
            "Replace the incomplete or incompatible manifest.json with a complete compatible game data copy, or re-import the original game.zip.".to_string(),
        ),
        "unreadable_manifest" | "unreadable_file" => (
            format!(
                "{data_rel}/{}",
                if violation.path.is_empty() { "manifest.json" } else { violation.path.as_str() }
            ),
            violation.message.clone(),
            "Check that iOS has finished copying the files and that the device has free storage, then rescan. If it still fails, copy the game data again.".to_string(),
        ),
        _ => (
            format!("{data_rel}/manifest.json"),
            violation.message.clone(),
            "Copy a complete compatible game data folder again or re-import the original game.zip.".to_string(),
        ),
    };
    Issue {
        kind: violation.kind,
        path: violation.path.clone(),
        expected_location,
        reason,
        action,
        expected_bytes: violation.expected_bytes,
        actual_bytes: violation.actual_bytes,
    }
}

fn directory_totals(dir: &Path) -> (usize, u64) {
    let mut files = 0usize;
    let mut bytes = 0u64;
    let mut stack = vec![dir.to_path_buf()];
    while let Some(current) = stack.pop() {
        let Ok(entries) = std::fs::read_dir(&current) else {
            continue;
        };
        for entry in entries.flatten() {
            let Ok(file_type) = entry.file_type() else {
                continue;
            };
            if file_type.is_dir() {
                stack.push(entry.path());
            } else if file_type.is_file() {
                files += 1;
                if let Ok(metadata) = entry.metadata() {
                    bytes = bytes.saturating_add(metadata.len());
                }
            }
        }
    }
    (files, bytes)
}

fn validate_shaders(doc_root: &Path, base: &Path) -> Result<(String, String, usize, u64), Issue> {
    let base_display = display_base(doc_root, base);
    let Some(build) = find_build(base) else {
        return Err(Issue {
            kind: "missing_shaders",
            path: "b/<build>/shaders/index.json".to_string(),
            expected_location: format!("{base_display}/b/<build>/shaders/index.json"),
            reason: "No shader pack was found under b/<build>/shaders/.".to_string(),
            action: "Copy the complete b folder from the extracted game beside the data folder. Every supported build needs b/<build>/shaders/index.json.".to_string(),
            expected_bytes: None,
            actual_bytes: None,
        });
    };
    let name = build
        .file_name()
        .map(|n| n.to_string_lossy().into_owned())
        .unwrap_or_default();
    let shaders = build.join("shaders");
    let index = shaders.join("index.json");
    let index_rel = format!("b/{name}/shaders/index.json");
    let fail = |reason: String, expected_bytes: Option<u64>, actual_bytes: Option<u64>| {
        Issue {
        kind: "invalid_shaders",
        path: index_rel.clone(),
        expected_location: format!("{base_display}/{index_rel}"),
        reason,
        action: "Copy the complete b folder again from the same game data version, or re-import the original game.zip.".to_string(),
        expected_bytes,
        actual_bytes,
    }
    };
    let metadata = std::fs::metadata(&index)
        .map_err(|error| fail(format!("Cannot read shader index: {error}"), None, None))?;
    if !metadata.is_file() {
        return Err(fail(
            "Shader index is not a regular file.".to_string(),
            None,
            None,
        ));
    }
    if metadata.len() > SHADER_INDEX_LIMIT {
        return Err(fail(
            "Shader index is larger than the 64 MB safety limit.".to_string(),
            Some(SHADER_INDEX_LIMIT),
            Some(metadata.len()),
        ));
    }
    let bytes = std::fs::read(&index).map_err(|error| {
        fail(
            format!("Cannot read shader index: {error}"),
            None,
            Some(metadata.len()),
        )
    })?;
    let parsed: Value = serde_json::from_slice(&bytes).map_err(|error| {
        fail(
            format!("Invalid shader index: {error}"),
            None,
            Some(metadata.len()),
        )
    })?;
    if !parsed.as_object().is_some_and(|object| !object.is_empty()) {
        return Err(fail(
            "Shader pack index is empty or not a JSON object.".to_string(),
            None,
            Some(metadata.len()),
        ));
    }
    let (shader_files, shader_bytes) = directory_totals(&shaders);
    Ok((name, index_rel, shader_files, shader_bytes))
}

fn inspect_candidate(
    doc_root: &Path,
    candidate: &Candidate,
    progress: &mut dyn FnMut(u64, u64, &str),
    cancel: &dyn Fn() -> bool,
) -> FolderReport {
    let base_display = display_base(doc_root, &candidate.base);
    let mut report = FolderReport {
        state: "incomplete",
        path: Some(candidate.base.clone()),
        data: Some(candidate.data.clone()),
        layout: candidate.layout,
        manifest_ok: false,
        shaders_ok: false,
        files_verified: 0,
        total_bytes: 0,
        build: None,
        verified_resources: Vec::new(),
        issue: None,
        candidates: 0,
        message: String::new(),
    };
    if cancel() {
        return cancelled_report();
    }
    progress(0, 1, "Checking data/manifest.json");
    let manifest = match game_data::load_manifest_report(
        &candidate.data,
        |done, total| progress(done as u64, total.max(1) as u64, "Checking game files"),
        cancel,
    ) {
        Ok(report) => report,
        Err(violation) if violation.kind == "cancelled" => return cancelled_report(),
        Err(violation) => {
            report.issue = Some(issue_from_violation(doc_root, candidate, &violation));
            report.message = format!("{base_display} is incomplete.");
            return report;
        }
    };
    report.manifest_ok = true;
    report.files_verified = manifest.verified_files;
    report.total_bytes = manifest.total_bytes;
    report.verified_resources.push(format!(
        "data/manifest.json ({} files verified)",
        manifest.verified_files
    ));

    if cancel() {
        return cancelled_report();
    }
    progress(0, 1, "Checking shader pack");
    match validate_shaders(doc_root, &candidate.base) {
        Ok((build, index_rel, shader_files, shader_bytes)) => {
            report.shaders_ok = true;
            report.build = Some(build.clone());
            report.files_verified += shader_files;
            report.total_bytes = report.total_bytes.saturating_add(shader_bytes);
            report.verified_resources.push(index_rel);
            report.verified_resources.push(format!(
                "Shader pack build: {build} ({} files)",
                shader_files
            ));
            report.state = "ready";
            report.message =
                "All required game files and the shader pack were verified.".to_string();
        }
        Err(issue) => {
            report.issue = Some(issue);
            report.message =
                format!("{base_display} has game data, but the shader pack could not be verified.");
        }
    }
    report
}

fn cancelled_report() -> FolderReport {
    FolderReport {
        state: "cancelled",
        path: None,
        data: None,
        layout: "unknown",
        manifest_ok: false,
        shaders_ok: false,
        files_verified: 0,
        total_bytes: 0,
        build: None,
        verified_resources: Vec::new(),
        issue: None,
        candidates: 0,
        message: "Scan cancelled.".to_string(),
    }
}

fn missing_report(doc_root: &Path, candidates: usize) -> FolderReport {
    FolderReport {
        state: "missing",
        path: None,
        data: None,
        layout: "unknown",
        manifest_ok: false,
        shaders_ok: false,
        files_verified: 0,
        total_bytes: 0,
        build: None,
        verified_resources: Vec::new(),
        issue: Some(Issue {
            kind: "missing_manifest",
            path: "data/manifest.json".to_string(),
            expected_location: format!(
                "{} › game › data › manifest.json (or {} › data › manifest.json)",
                display_base(doc_root, doc_root),
                display_base(doc_root, doc_root)
            ),
            reason: "No extracted game folder containing data/manifest.json was found in the APEX OS Files folder.".to_string(),
            action: "On a computer or in Files, extract your complete game archive. Copy the data folder and the b folder into On My iPhone › APEX OS › game (recommended), or directly into On My iPhone › APEX OS. Both data/manifest.json and b/<build>/shaders/index.json are required. Then tap Rescan Files Folder, or import the complete game.zip with Import game data .zip.".to_string(),
            expected_bytes: None,
            actual_bytes: None,
        }),
        candidates,
        message: "Game data was not found in the APEX OS Files folder.".to_string(),
    }
}

pub fn scan(
    doc_root: &Path,
    progress: &mut dyn FnMut(u64, u64, &str),
    cancel: &dyn Fn() -> bool,
) -> FolderReport {
    progress(0, 1, "Looking for game folders");
    if !doc_root.is_dir() {
        return missing_report(doc_root, 0);
    }
    let candidates = discover_candidates(doc_root);
    if candidates.is_empty() {
        clear_selection(doc_root);
        forget_cached();
        return missing_report(doc_root, 0);
    }
    let total = candidates.len();
    let mut reports: Vec<FolderReport> = Vec::new();
    for (index, candidate) in candidates.iter().enumerate() {
        if cancel() {
            return cancelled_report();
        }
        progress(
            index as u64,
            total as u64,
            &format!("Checking {}", display_base(doc_root, &candidate.base)),
        );
        let mut report = inspect_candidate(doc_root, candidate, progress, cancel);
        if report.state == "cancelled" {
            return report;
        }
        report.candidates = total;
        reports.push(report);
    }
    // Prefer a fully verified folder. The first candidate is the persisted
    // selection (or the Documents root), so it wins among equally valid ones.
    // Otherwise keep reporting the persisted/root candidate's first issue.
    let chosen = reports
        .iter()
        .position(|report| report.state == "ready")
        .or_else(|| {
            reports
                .iter()
                .position(|report| report.state == "incomplete")
        })
        .unwrap_or(0);
    let report = reports.swap_remove(chosen);
    if let Some(path) = &report.path {
        write_selection(doc_root, path);
        remember_selected(path.clone());
        eprintln!(
            "[config] game folder {}: {} ({} files, {} bytes)",
            report.state,
            path.display(),
            report.files_verified,
            report.total_bytes
        );
        if let Some(issue) = &report.issue {
            eprintln!(
                "[config] game data issue [{}] at {}: {}",
                issue.kind, issue.expected_location, issue.reason
            );
        }
    }
    report
}

/// Folder notification callback used from Swift.
#[cfg(target_os = "ios")]
mod ffi {
    use super::*;
    use serde_json::Value;
    use std::ffi::{c_char, CString};
    use std::sync::atomic::{AtomicBool, Ordering};
    use std::sync::Mutex as StdMutex;

    static RUNNING: AtomicBool = AtomicBool::new(false);
    static CANCEL: AtomicBool = AtomicBool::new(false);
    static RESULT: StdMutex<Option<CString>> = StdMutex::new(None);

    fn json_string(value: Value) -> Option<CString> {
        CString::new(value.to_string()).ok()
    }

    #[no_mangle]
    pub extern "C" fn muguet_scan_game_folder(
        progress: extern "C" fn(u64, u64, *const c_char),
    ) -> bool {
        if RUNNING.swap(true, Ordering::SeqCst) {
            return false;
        }
        CANCEL.store(false, Ordering::SeqCst);
        let doc_root = crate::config::support_dir();
        let report = super::scan(
            &doc_root,
            &mut |done, total, label| {
                if let Ok(label) = CString::new(label) {
                    progress(done, total, label.as_ptr());
                }
            },
            &|| CANCEL.load(Ordering::SeqCst),
        );
        if report.state != "cancelled" {
            let value = super::report_json(&report, &doc_root);
            *RESULT
                .lock()
                .unwrap_or_else(|poisoned| poisoned.into_inner()) = json_string(value);
        }
        RUNNING.store(false, Ordering::SeqCst);
        true
    }

    #[no_mangle]
    pub extern "C" fn muguet_cancel_game_scan() {
        CANCEL.store(true, Ordering::SeqCst);
    }

    #[no_mangle]
    pub extern "C" fn muguet_game_scan_result() -> *const c_char {
        // The CString lives in the static until the next scan; callers copy it immediately.
        let guard = RESULT
            .lock()
            .unwrap_or_else(|poisoned| poisoned.into_inner());
        match guard.as_ref() {
            Some(text) => text.as_ptr(),
            None => std::ptr::null(),
        }
    }
}

pub fn report_json(report: &FolderReport, doc_root: &Path) -> Value {
    let issue = match &report.issue {
        Some(issue) => json!({
            "kind": issue.kind,
            "path": issue.path,
            "expectedLocation": issue.expected_location,
            "reason": issue.reason,
            "action": issue.action,
            "expectedBytes": issue.expected_bytes,
            "actualBytes": issue.actual_bytes,
        }),
        None => Value::Null,
    };
    let path = report
        .path
        .as_ref()
        .map(|p| p.to_string_lossy().into_owned())
        .unwrap_or_default();
    let display_path = report
        .path
        .as_ref()
        .map(|p| display_base(doc_root, p))
        .unwrap_or_default();
    let relative_path = report
        .path
        .as_ref()
        .and_then(|p| p.strip_prefix(doc_root).ok())
        .map(|p| p.to_string_lossy().replace('\\', "/"))
        .unwrap_or_default();
    json!({
        "state": report.state,
        "path": path,
        "displayPath": display_path,
        "relativePath": relative_path,
        "layout": report.layout,
        "manifestOk": report.manifest_ok,
        "shadersOk": report.shaders_ok,
        "filesVerified": report.files_verified,
        "totalBytes": report.total_bytes,
        "build": report.build,
        "verifiedResources": report.verified_resources,
        "issue": issue,
        "candidates": report.candidates,
        "message": report.message,
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::io::Write;
    use std::sync::atomic::{AtomicU64, Ordering};

    static NEXT: AtomicU64 = AtomicU64::new(0);

    fn fixture() -> PathBuf {
        let root = std::env::temp_dir().join(format!(
            "apex-os-folder-fixture-{}-{}",
            std::process::id(),
            NEXT.fetch_add(1, Ordering::Relaxed)
        ));
        std::fs::create_dir_all(&root).unwrap();
        root
    }

    fn make_data(data_dir: &Path, files: &[(&str, &[u8])]) {
        std::fs::create_dir_all(data_dir).unwrap();
        let mut records = Vec::new();
        for (name, bytes) in files {
            let path = data_dir.join(name);
            std::fs::create_dir_all(path.parent().unwrap()).unwrap();
            std::fs::write(&path, bytes).unwrap();
            records.push(json!([name, bytes.len()]));
        }
        let manifest = json!({"files": records});
        std::fs::write(data_dir.join("manifest.json"), manifest.to_string()).unwrap();
    }

    fn make_shaders(base: &Path, build: &str) {
        let dir = base.join("b").join(build).join("shaders");
        std::fs::create_dir_all(&dir).unwrap();
        let mut file = std::fs::File::create(dir.join("index.json")).unwrap();
        file.write_all(br#"{"shader":{}}"#).unwrap();
    }

    fn run_scan(root: &Path) -> FolderReport {
        scan(root, &mut |_, _, _| {}, &|| false)
    }

    #[test]
    fn detects_data_owned_by_documents_root() {
        let root = fixture();
        let data = root.join("data");
        make_data(&data, &[("common/data/test.meta", b"data")]);
        make_shaders(&root, "build-a");
        let report = run_scan(&root);
        assert_eq!(report.state, "ready");
        assert_eq!(report.path.as_deref(), Some(root.as_path()));
        assert_eq!(report.layout, "data");
        assert!(report.manifest_ok && report.shaders_ok);
        assert!(report.files_verified >= 2);
        assert!(report.total_bytes >= 4);
        assert!(root.join(SELECTION_FILE).is_file());
        std::fs::remove_dir_all(root).unwrap();
    }

    #[test]
    fn detects_an_immediate_child_folder_and_persists_it() {
        let root = fixture();
        let base = root.join("My Game Copy");
        make_data(&base.join("data"), &[("common/data/test.meta", b"data")]);
        make_shaders(&base, "build-b");
        let report = run_scan(&root);
        assert_eq!(report.state, "ready");
        assert_eq!(report.path.as_deref(), Some(base.as_path()));
        assert_eq!(report.layout, "data");
        let saved: Value =
            serde_json::from_str(&std::fs::read_to_string(root.join(SELECTION_FILE)).unwrap())
                .unwrap();
        assert_eq!(saved["path"], "My Game Copy");
        let again = run_scan(&root);
        assert_eq!(again.state, "ready");
        assert_eq!(again.path.as_deref(), Some(base.as_path()));
        std::fs::remove_dir_all(root).unwrap();
    }

    #[test]
    fn accepts_a_manifest_at_the_folder_root() {
        let root = fixture();
        let base = root.join("extracted");
        make_data(&base, &[("common/data/test.meta", b"data")]);
        make_shaders(&base, "build-c");
        let report = run_scan(&root);
        assert_eq!(report.state, "ready");
        assert_eq!(report.path.as_deref(), Some(base.as_path()));
        assert_eq!(report.layout, "root");
        assert_eq!(data_dir_for_root(&base), base);
        std::fs::remove_dir_all(root).unwrap();
    }

    #[test]
    fn reports_the_first_missing_or_mismatched_file() {
        let root = fixture();
        let base = root.join("game");
        make_data(&base.join("data"), &[("present.meta", b"ok")]);
        make_shaders(&base, "build-a");
        let report = run_scan(&root);
        assert_eq!(report.state, "incomplete");
        // Fixture is complete first.
        assert!(report.issue.is_none());

        let manifest = json!({"files": [["common/missing.rpf", 4], ["present.meta", 2]]});
        std::fs::write(base.join("data/manifest.json"), manifest.to_string()).unwrap();
        let report = run_scan(&root);
        assert_eq!(report.state, "incomplete");
        let issue = report.issue.expect("issue");
        assert_eq!(issue.kind, "missing_file");
        assert_eq!(issue.path, "common/missing.rpf");
        assert!(issue
            .expected_location
            .contains("game/data/common/missing.rpf"));
        assert_eq!(issue.expected_bytes, Some(4));

        let manifest = json!({"files": [["present.meta", 5]]});
        std::fs::write(base.join("data/manifest.json"), manifest.to_string()).unwrap();
        let report = run_scan(&root);
        let issue = report.issue.expect("issue");
        assert_eq!(issue.kind, "size_mismatch");
        assert_eq!(issue.expected_bytes, Some(5));
        assert_eq!(issue.actual_bytes, Some(2));
        std::fs::remove_dir_all(root).unwrap();
    }

    #[test]
    fn reports_missing_shaders_only_after_manifest_is_valid() {
        let root = fixture();
        let base = root.join("game");
        make_data(&base.join("data"), &[("common/data/test.meta", b"data")]);
        let report = run_scan(&root);
        assert_eq!(report.state, "incomplete");
        let issue = report.issue.expect("issue");
        assert_eq!(issue.kind, "missing_shaders");
        assert!(report.manifest_ok);
        assert!(!report.shaders_ok);
        std::fs::remove_dir_all(root).unwrap();
    }

    #[test]
    fn reports_missing_data_and_replaces_a_broken_selection() {
        let root = fixture();
        let empty = run_scan(&root);
        assert_eq!(empty.state, "missing");
        assert!(empty
            .issue
            .as_ref()
            .unwrap()
            .action
            .contains("Rescan Files Folder"));

        let good = root.join("game");
        make_data(&good.join("data"), &[("common/data/test.meta", b"data")]);
        make_shaders(&good, "build-a");
        assert_eq!(run_scan(&root).state, "ready");

        let other = root.join("Other");
        make_data(&other.join("data"), &[("common/data/test.meta", b"data")]);
        make_shaders(&other, "build-b");
        std::fs::remove_file(good.join("data/common/data/test.meta")).unwrap();
        let report = run_scan(&root);
        assert_eq!(report.state, "ready");
        assert_eq!(report.path.as_deref(), Some(other.as_path()));
        let saved: Value =
            serde_json::from_str(&std::fs::read_to_string(root.join(SELECTION_FILE)).unwrap())
                .unwrap();
        assert_eq!(saved["path"], "Other");
        std::fs::remove_dir_all(root).unwrap();
    }

    #[test]
    fn cancellation_leaves_the_selection_untouched() {
        let root = fixture();
        let base = root.join("game");
        make_data(&base.join("data"), &[("common/data/test.meta", b"data")]);
        make_shaders(&base, "build-a");
        let report = scan(&root, &mut |_, _, _| {}, &|| true);
        assert_eq!(report.state, "cancelled");
        assert!(!root.join(SELECTION_FILE).exists());
        std::fs::remove_dir_all(root).unwrap();
    }
}
