use anyhow::Result;
use serde_json::Value;
use std::path::{Component, Path};
use std::sync::{Arc, OnceLock};

pub const SKIPPED_DIRS: &[&str] = &["env_test", "verityradio"];
pub static RUNTIME_MANIFEST: OnceLock<Arc<[u8]>> = OnceLock::new();

// HTTPFS and native I/O must use this exact snapshot: IDs are array indices.
pub fn runtime_manifest(data: &Path) -> Result<Arc<[u8]>> {
    if let Some(bytes) = RUNTIME_MANIFEST.get() {
        return Ok(bytes.clone());
    }
    std::fs::read(data.join("manifest.json"))
        .map(Arc::from)
        .map_err(|error| anyhow::anyhow!("Cannot read runtime manifest: {error}"))
}

pub fn runtime_files(data: &Path) -> Result<Vec<(String, u64)>> {
    let bytes = runtime_manifest(data)?;
    let manifest: Value = serde_json::from_slice(&bytes)
        .map_err(|error| anyhow::anyhow!("Invalid runtime manifest: {error}"))?;
    let files = manifest
        .get("files")
        .and_then(Value::as_array)
        .ok_or_else(|| anyhow::anyhow!("Runtime manifest has no files"))?;
    files
        .iter()
        .map(|record| {
            let name = record
                .get(0)
                .and_then(Value::as_str)
                .ok_or_else(|| anyhow::anyhow!("Invalid runtime file name"))?;
            let size = record
                .get(1)
                .and_then(Value::as_u64)
                .ok_or_else(|| anyhow::anyhow!("Invalid runtime file size"))?;
            Ok((name.to_owned(), size))
        })
        .collect()
}

fn optional_web_document(name: &str) -> bool {
    let lower = name.to_ascii_lowercase();
    lower.starts_with("common/non_final/www/")
        && [".html", ".htm", ".css", ".js"]
            .iter()
            .any(|ext| lower.ends_with(ext))
}

/// A machine-readable reason why a game manifest or one of its files failed
/// validation. `message` keeps the user-facing wording used by existing
/// callers such as ZIP import.
#[derive(Clone, Debug)]
pub struct Violation {
    pub kind: &'static str,
    pub path: String,
    pub expected_bytes: Option<u64>,
    pub actual_bytes: Option<u64>,
    pub message: String,
}

impl Violation {
    fn new(
        kind: &'static str,
        path: impl Into<String>,
        message: impl Into<String>,
        expected_bytes: Option<u64>,
        actual_bytes: Option<u64>,
    ) -> Self {
        Self {
            kind,
            path: path.into(),
            message: message.into(),
            expected_bytes,
            actual_bytes,
        }
    }
}

pub struct ManifestReport {
    pub manifest: Value,
    pub verified_files: usize,
    pub total_bytes: u64,
    pub adjusted: usize,
}

// Non-final web documentation is not game asset data. Packs may omit it or
// normalize its text/line endings, while leaving the original manifest sizes.
// Keep the manifest supplied to the engine consistent with the files on disk.
pub fn load_manifest(data: &Path) -> Result<Value> {
    load_manifest_with_progress(data, |_, _| {})
}

pub fn load_manifest_with_progress(
    data: &Path,
    progress: impl FnMut(usize, usize),
) -> Result<Value> {
    load_manifest_report(data, progress, &|| false)
        .map(|report| report.manifest)
        .map_err(|violation| anyhow::anyhow!("{}", violation.message))
}

/// Metadata-only validation of a game data directory. This never reads game
/// assets into memory; it only stats each manifest entry. `cancel` is polled
/// between entries so an interactive folder scan can be cancelled promptly.
pub fn load_manifest_report(
    data: &Path,
    mut progress: impl FnMut(usize, usize),
    cancel: &dyn Fn() -> bool,
) -> std::result::Result<ManifestReport, Violation> {
    let path = data.join("manifest.json");
    let metadata = match std::fs::metadata(&path) {
        Ok(metadata) => metadata,
        Err(error) if error.kind() == std::io::ErrorKind::NotFound => {
            return Err(Violation::new(
                "missing_manifest",
                "manifest.json",
                "Game data manifest is missing",
                None,
                None,
            ));
        }
        Err(error) => {
            return Err(Violation::new(
                "unreadable_manifest",
                "manifest.json",
                format!("Cannot read game manifest: {error}"),
                None,
                None,
            ));
        }
    };
    if metadata.len() > 64 << 20 {
        return Err(Violation::new(
            "manifest_too_large",
            "manifest.json",
            "Game manifest is too large",
            Some(64 << 20),
            Some(metadata.len()),
        ));
    }
    let bytes = std::fs::read(&path).map_err(|error| {
        Violation::new(
            "unreadable_manifest",
            "manifest.json",
            format!("Cannot read game manifest: {error}"),
            None,
            Some(metadata.len()),
        )
    })?;
    let mut manifest: Value = serde_json::from_slice(&bytes).map_err(|error| {
        Violation::new(
            "invalid_manifest",
            "manifest.json",
            format!("Invalid game manifest: {error}"),
            None,
            None,
        )
    })?;
    let files = match manifest.get_mut("files").and_then(Value::as_array_mut) {
        Some(files) if !files.is_empty() => files,
        Some(_) => {
            return Err(Violation::new(
                "empty_manifest",
                "manifest.json",
                "Game data is empty. Import a complete compatible game.zip",
                None,
                None,
            ));
        }
        None => {
            return Err(Violation::new(
                "invalid_manifest",
                "manifest.json",
                "Game manifest has no files list",
                None,
                None,
            ))
        }
    };
    let mut kept = Vec::with_capacity(files.len());
    let mut adjusted = 0usize;
    let total = files.len();
    let mut total_bytes = 0u64;
    progress(0, total);
    for (index, mut record) in files.drain(..).enumerate() {
        if index % 512 == 0 {
            progress(index, total);
        }
        if cancel() {
            return Err(Violation::new(
                "cancelled",
                "",
                "Scan cancelled",
                None,
                None,
            ));
        }
        let name = record
            .get(0)
            .and_then(Value::as_str)
            .ok_or_else(|| {
                Violation::new(
                    "invalid_manifest",
                    "manifest.json",
                    "Invalid file in game manifest",
                    None,
                    None,
                )
            })?
            .to_owned();
        let size = record.get(1).and_then(Value::as_u64).ok_or_else(|| {
            Violation::new(
                "invalid_manifest",
                "manifest.json",
                "Invalid size in game manifest",
                None,
                None,
            )
        })?;
        let relative = Path::new(&name);
        if name.is_empty()
            || !relative
                .components()
                .all(|component| matches!(component, Component::Normal(_)))
        {
            return Err(Violation::new(
                "invalid_path",
                name.as_str(),
                format!("Invalid game data path: {name}"),
                None,
                None,
            ));
        }
        if name
            .split('/')
            .any(|part| SKIPPED_DIRS.contains(&part.to_ascii_lowercase().as_str()))
        {
            adjusted += 1;
            continue;
        }
        let metadata = match std::fs::metadata(data.join(relative)) {
            Ok(metadata) => metadata,
            Err(error)
                if error.kind() == std::io::ErrorKind::NotFound && optional_web_document(&name) =>
            {
                adjusted += 1;
                continue;
            }
            Err(error) if error.kind() == std::io::ErrorKind::NotFound => {
                return Err(Violation::new(
                    "missing_file",
                    name.as_str(),
                    format!("Game data missing: {name}"),
                    Some(size),
                    None,
                ));
            }
            Err(error) => {
                return Err(Violation::new(
                    "unreadable_file",
                    name.as_str(),
                    format!("Cannot inspect game file {name}: {error}"),
                    Some(size),
                    None,
                ));
            }
        };
        if !metadata.is_file() {
            return Err(Violation::new(
                "missing_file",
                name.as_str(),
                format!("Game data is not a file: {name}"),
                Some(size),
                None,
            ));
        }
        let trimmed_dlc = name.eq_ignore_ascii_case("common/data/dlcList.xml");
        let actual = metadata.len();
        if actual != size {
            if !(optional_web_document(&name) || trimmed_dlc) {
                return Err(Violation::new(
                    "size_mismatch",
                    name.as_str(),
                    format!("Game data incomplete: {name} (expected {size} bytes, found {actual} bytes). Import the complete game.zip again"),
                    Some(size),
                    Some(actual),
                ));
            }
            record[1] = Value::from(actual);
            adjusted += 1;
        }
        total_bytes = total_bytes.saturating_add(actual);
        kept.push(record);
    }
    if kept.is_empty() {
        return Err(Violation::new(
            "empty_manifest",
            "manifest.json",
            "Game data contains no runtime files. Import a complete compatible game.zip",
            None,
            None,
        ));
    }
    *files = kept;
    progress(total, total);
    if adjusted != 0 {
        eprintln!("[config] reconciled {adjusted} optional or modified manifest entries");
    }
    let verified_files = manifest
        .get("files")
        .and_then(Value::as_array)
        .map(Vec::len)
        .unwrap_or(0);
    Ok(ManifestReport {
        manifest,
        verified_files,
        total_bytes,
        adjusted,
    })
}
