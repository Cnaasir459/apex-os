use serde_json::Value;
use std::sync::atomic::{AtomicU64, Ordering};

#[path = "../src/mods.rs"]
mod mods;

static NEXT: AtomicU64 = AtomicU64::new(0);

fn fixture() -> std::path::PathBuf {
    let root = std::env::temp_dir().join(format!(
        "apex-os-mods-test-{}-{}",
        std::process::id(),
        NEXT.fetch_add(1, Ordering::Relaxed)
    ));
    std::fs::create_dir_all(&root).unwrap();
    root
}

#[test]
fn inspection_is_read_only_and_never_claims_mounting() {
    let root = fixture();
    std::fs::write(root.join("user-file.txt"), b"keep").unwrap();
    let empty = mods::inspect(&root);
    assert!(!empty.exists);
    assert_eq!(empty.total_files, 0);
    assert!(!root.join("Mods").exists());

    let folder = root.join("Mods");
    std::fs::create_dir_all(folder.join("sub")).unwrap();
    std::fs::File::create(folder.join("v_int_44.rpf"))
        .unwrap()
        .set_len(43_300_000)
        .unwrap();
    std::fs::write(folder.join("patch.off"), b"disabled").unwrap();
    std::fs::write(folder.join("sub/trainer.asi"), b"native").unwrap();

    let report = mods::inspect(&root);
    assert!(report.exists);
    assert_eq!(report.total_files, 3);
    assert_eq!(report.total_bytes, 43_300_000 + 8 + 6);
    let json = mods::report_json(&report);
    assert_eq!(json["mountingAvailable"], false);
    let items = json["items"].as_array().unwrap();
    let rpf = items
        .iter()
        .find(|item| item["name"] == "v_int_44.rpf")
        .unwrap();
    assert_eq!(rpf["kind"], "rpf");
    assert_eq!(rpf["status"], "not-loaded");
    assert!(rpf["message"].as_str().unwrap().contains("does not mount"));
    let off = items
        .iter()
        .find(|item| item["name"] == "patch.off")
        .unwrap();
    assert_eq!(off["kind"], "disabled-mod");
    // Files are untouched.
    assert_eq!(
        std::fs::metadata(folder.join("v_int_44.rpf"))
            .unwrap()
            .len(),
        43_300_000
    );
    assert_eq!(
        std::fs::read(folder.join("patch.off")).unwrap(),
        b"disabled"
    );
    assert_eq!(
        std::fs::read(folder.join("sub/trainer.asi")).unwrap(),
        b"native"
    );
    assert_eq!(std::fs::read(root.join("user-file.txt")).unwrap(), b"keep");
    std::fs::remove_dir_all(root).unwrap();
}

#[test]
fn report_is_valid_json_without_user_paths() {
    let root = fixture();
    let report = mods::inspect(&root);
    let json = mods::report_json(&report);
    let parsed: Value = serde_json::from_str(&json.to_string()).unwrap();
    assert_eq!(
        parsed["summary"]
            .as_str()
            .unwrap()
            .contains("not implemented"),
        true
    );
    assert_eq!(parsed["items"].as_array().unwrap().len(), 0);
    std::fs::remove_dir_all(root).unwrap();
}
