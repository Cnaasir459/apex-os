use serde_json::Value;
use std::path::PathBuf;
use std::sync::atomic::{AtomicU64, Ordering};

#[path = "../src/game_data.rs"]
mod game_data;
#[path = "../src/game_folder.rs"]
mod game_folder;

use game_folder::{scan, FolderReport};

static NEXT: AtomicU64 = AtomicU64::new(0);

fn fixture() -> PathBuf {
    let root = std::env::temp_dir().join(format!(
        "apex-os-folder-test-{}-{}",
        std::process::id(),
        NEXT.fetch_add(1, Ordering::Relaxed)
    ));
    std::fs::create_dir_all(&root).unwrap();
    root
}

fn make_data(data_dir: &std::path::Path, files: &[(&str, &[u8])]) {
    std::fs::create_dir_all(data_dir).unwrap();
    let mut records = Vec::new();
    for (name, bytes) in files {
        let path = data_dir.join(name);
        std::fs::create_dir_all(path.parent().unwrap()).unwrap();
        std::fs::write(&path, bytes).unwrap();
        records.push(serde_json::json!([name, bytes.len()]));
    }
    std::fs::write(
        data_dir.join("manifest.json"),
        serde_json::json!({"files": records}).to_string(),
    )
    .unwrap();
}

fn make_shaders(base: &std::path::Path, build: &str) {
    let dir = base.join("b").join(build).join("shaders");
    std::fs::create_dir_all(&dir).unwrap();
    std::fs::write(dir.join("index.json"), br#"{"shader":{}}"#).unwrap();
}

fn scan_ok(root: &std::path::Path) -> FolderReport {
    scan(root, &mut |_, _, _| {}, &|| false)
}

#[test]
fn detects_root_child_and_root_manifest_layouts_metadata_only() {
    for layout in ["data", "child", "root-manifest"] {
        let root = fixture();
        let base = match layout {
            "data" => root.clone(),
            "child" => root.join("Extracted Game"),
            _ => root.join("Extracted Root Manifest"),
        };
        let data = if layout == "data" {
            root.join("data")
        } else {
            base.join("data")
        };
        if layout == "root-manifest" {
            make_data(&base, &[("common/data/test.meta", b"data")]);
        } else {
            make_data(&data, &[("common/data/test.meta", b"data")]);
        }
        make_shaders(&base, "build-1");
        let report = scan_ok(&root);
        assert_eq!(report.state, "ready", "{layout}");
        assert_eq!(report.path.as_deref(), Some(base.as_path()), "{layout}");
        assert_eq!(report.manifest_ok && report.shaders_ok, true, "{layout}");
        assert!(report.files_verified >= 2, "{layout}");
        assert!(report.issue.is_none(), "{layout}");
        std::fs::remove_dir_all(root).unwrap();
    }
}

#[test]
fn reports_incomplete_with_first_problem_location_and_action() {
    let root = fixture();
    let base = root.join("game");
    make_data(&base.join("data"), &[("present.meta", b"ok")]);
    make_shaders(&base, "build-a");

    std::fs::write(
        base.join("data/manifest.json"),
        serde_json::json!({"files": [["common/missing.rpf", 4], ["present.meta", 2]]}).to_string(),
    )
    .unwrap();
    let report = scan_ok(&root);
    let issue = report.issue.as_ref().expect("missing-file issue");
    assert_eq!(report.state, "incomplete");
    assert_eq!(issue.kind, "missing_file");
    assert_eq!(issue.path, "common/missing.rpf");
    assert!(issue
        .expected_location
        .contains("game/data/common/missing.rpf"));
    assert!(issue.expected_bytes == Some(4));
    assert!(!issue.action.is_empty());

    std::fs::write(
        base.join("data/manifest.json"),
        serde_json::json!({"files": [["present.meta", 5]]}).to_string(),
    )
    .unwrap();
    let report = scan_ok(&root);
    let issue = report.issue.as_ref().expect("size issue");
    assert_eq!(issue.kind, "size_mismatch");
    assert_eq!(issue.expected_bytes, Some(5));
    assert_eq!(issue.actual_bytes, Some(2));
    std::fs::remove_dir_all(root).unwrap();
}

#[test]
fn manifest_alone_is_never_data_ready_without_shaders_and_files() {
    let root = fixture();
    let base = root.join("game");
    make_data(&base.join("data"), &[("present.meta", b"ok")]);
    let report = scan_ok(&root);
    assert_eq!(report.state, "incomplete");
    assert!(report.manifest_ok);
    assert!(!report.shaders_ok);
    assert_eq!(report.issue.as_ref().unwrap().kind, "missing_shaders");

    make_shaders(&base, "build-a");
    let report = scan_ok(&root);
    assert_eq!(report.state, "ready");
    std::fs::remove_dir_all(root).unwrap();
}

#[test]
fn missing_and_cancelled_states_are_distinct_and_do_not_touch_user_files() {
    let root = fixture();
    std::fs::write(root.join("user-notes.txt"), b"keep").unwrap();
    let missing = scan_ok(&root);
    assert_eq!(missing.state, "missing");
    assert!(missing
        .issue
        .as_ref()
        .unwrap()
        .action
        .contains("Rescan Files Folder"));
    assert_eq!(std::fs::read(root.join("user-notes.txt")).unwrap(), b"keep");

    let cancelled = scan(&root, &mut |_, _, _| {}, &|| true);
    assert_eq!(cancelled.state, "cancelled");
    assert_eq!(std::fs::read(root.join("user-notes.txt")).unwrap(), b"keep");
    std::fs::remove_dir_all(root).unwrap();
}

#[test]
fn scan_progress_is_reported_and_json_matches_report() {
    let root = fixture();
    let base = root.join("game");
    make_data(&base.join("data"), &[("present.meta", b"ok")]);
    make_shaders(&base, "build-a");
    let mut calls = 0usize;
    let report = scan(&root, &mut |_, _, _| calls += 1, &|| false);
    assert!(calls > 0);
    let json = game_folder::report_json(&report, &root);
    let parsed: Value = serde_json::from_str(&json.to_string()).unwrap();
    assert_eq!(parsed["state"], "ready");
    assert_eq!(parsed["displayPath"], "On My iPhone › APEX OS › game");
    assert_eq!(parsed["relativePath"], "game");
    assert_eq!(parsed["layout"], "data");
    assert!(parsed["build"].as_str().is_some());
    assert!(parsed["verifiedResources"].as_array().unwrap().len() >= 2);
    assert!(parsed["issue"].is_null());
    std::fs::remove_dir_all(root).unwrap();
}

#[test]
fn selection_is_updated_when_a_better_folder_appears_and_broken_one_remains_reported() {
    let root = fixture();
    let game = root.join("game");
    make_data(&game.join("data"), &[("present.meta", b"ok")]);
    make_shaders(&game, "build-a");
    assert_eq!(scan_ok(&root).path.as_deref(), Some(game.as_path()));

    let other = root.join("Other");
    make_data(&other.join("data"), &[("present.meta", b"ok")]);
    make_shaders(&other, "build-b");
    // Break the persisted folder first; the valid sibling is adopted.
    std::fs::remove_dir_all(game.join("b")).unwrap();
    let report = scan_ok(&root);
    assert_eq!(report.state, "ready");
    assert_eq!(report.path.as_deref(), Some(other.as_path()));

    // With no valid sibling, the persisted incomplete folder is reported.
    std::fs::remove_file(other.join("data/present.meta")).unwrap();
    let report = scan_ok(&root);
    assert_eq!(report.state, "incomplete");
    assert_eq!(report.path.as_deref(), Some(other.as_path()));
    let issue = report.issue.as_ref().unwrap();
    assert_eq!(issue.kind, "missing_file");
    assert_eq!(issue.path, "present.meta");
    std::fs::remove_dir_all(root).unwrap();
}
