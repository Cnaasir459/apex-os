// Apex OS - import.rs
// Constantin Clerc (c22dev) - 0.1

use anyhow::{bail, Context, Result};
use std::fs::File;
use std::io::{Read, Write};
use std::path::{Component, Path};

use crate::game_data::SKIPPED_DIRS;

pub fn import(zip_path: &Path, dest: &Path, keep_code: bool, mut progress: impl FnMut(u64, u64)) -> Result<()> {
    let file = File::open(zip_path).with_context(|| format!("{}", zip_path.display()))?;
    let mut zip = zip::ZipArchive::new(std::io::BufReader::with_capacity(1 << 20, file))
        .context("Cannot read the ZIP directory. The file may be incomplete, corrupt, or one part of a split archive. Download the complete game.zip to On My iPhone before importing; renaming RAR/7z to .zip does not convert it")?;

    let names: Vec<String> = zip.file_names().map(String::from).collect();
    let manifest = names
        .iter()
        .filter(|n| n.ends_with("data/manifest.json") && (n.len() == "data/manifest.json".len() || n.ends_with("/data/manifest.json")))
        .min_by_key(|n| n.len())
        .context("this zip has no game data (data/manifest.json)")?;
    let prefix = manifest[..manifest.len() - "data/manifest.json".len()].to_string();
    if !names.iter().any(|n| n.starts_with(&format!("{prefix}b/")) && n.ends_with("/shaders/index.json")) {
        bail!("this zip has no shaders (b/<build>/shaders)");
    }
    if keep_code && !names.iter().any(|n| n.starts_with(&format!("{prefix}b/")) && n.ends_with("/game.wasm")) {
        bail!("this zip has no game code (b/<build>/game.wasm)");
    }

    let wanted = |rel: &str| -> bool {
        if !(rel.starts_with("data/") || rel.starts_with("b/")) || rel.ends_with('/') {
            return false;
        }
        if rel.split('/').any(|c| SKIPPED_DIRS.contains(&c.to_ascii_lowercase().as_str())) {
            return false;
        }
        if let Some(build) = rel.strip_prefix("b/") {
            let inner = build.split_once('/').map(|(_, r)| r).unwrap_or("");
            return inner.starts_with("shaders/") || (keep_code && inner == "game.wasm");
        }
        true
    };

    let mut jobs = Vec::new();
    let mut total = 0u64;
    for k in 0..zip.len() {
        let entry = zip.by_index_raw(k)?;
        let Some(name) = entry.enclosed_name() else { continue };
        let name = name.to_string_lossy().replace('\\', "/");
        let Some(rel) = name.strip_prefix(&prefix) else { continue };
        if entry.is_dir() || !wanted(rel) {
            continue;
        }
        total += entry.size();
        jobs.push((k, rel.to_string()));
    }

    let staging = dest.with_extension("importing");
    let _ = std::fs::remove_dir_all(&staging);
    std::fs::create_dir_all(&staging)?;
    let mut done = 0u64;
    let mut reported = 0u64;
    progress(0, total);
    let mut buf = vec![0u8; 1 << 20];
    for (k, rel) in &jobs {
        let mut entry = zip.by_index(*k)?;
        let out_path = staging.join(rel);
        if let Some(parent) = out_path.parent() {
            std::fs::create_dir_all(parent)?;
        }
        let mut out = File::create(&out_path).with_context(|| format!("{}", out_path.display()))?;
        loop {
            let n = entry.read(&mut buf).with_context(|| format!("reading {rel} from the zip"))?;
            if n == 0 {
                break;
            }
            out.write_all(&buf[..n])?;
            done += n as u64;
            if done - reported >= 64 << 20 {
                reported = done;
                progress(done, total);
            }
        }
    }

    tidy_lists(&staging.join("data"))?;
    let _ = std::fs::remove_dir_all(dest);
    std::fs::rename(&staging, dest)?;
    progress(total, total);
    Ok(())
}

const MAX_SAVE_ENTRY_BYTES: u64 = 64 << 20;
const MAX_SAVE_TOTAL_BYTES: u64 = 256 << 20;

fn valid_profile_id(id: &str) -> bool {
    !id.is_empty() && id.len() <= 64 && id.bytes().all(|b| b.is_ascii_alphanumeric() || b == b'_' || b == b'-')
}

fn resolve_save_profile(gta_dir: &Path, hint: &str) -> Result<String> {
    let hint = hint.trim();
    if !hint.is_empty() {
        if !valid_profile_id(hint) {
            bail!("Profile ID can only contain letters, numbers, hyphens, and underscores (1-64 characters).");
        }
        return Ok(hint.to_string());
    }
    let mut existing: Vec<String> = std::fs::read_dir(gta_dir.join("Profiles"))
        .map(|rd| {
            rd.flatten()
                .filter(|e| e.path().is_dir())
                .filter_map(|e| e.file_name().into_string().ok())
                .filter(|n| valid_profile_id(n))
                .collect()
        })
        .unwrap_or_default();
    existing.sort();
    match existing.len() {
        0 => bail!("This save does not include a profile folder. Enter a Profile ID (for example the profile folder from your save backup) and try again."),
        1 => Ok(existing.remove(0)),
        _ => bail!("Multiple profiles were found ({}). Enter the Profile ID to restore into and try again.", existing.join(", ")),
    }
}

fn backup_existing(gta_dir: &Path, profile: &str, file_name: &str, dest: &Path) -> Result<()> {
    if !dest.exists() {
        return Ok(());
    }
    if dest.is_dir() {
        bail!("Cannot replace save {} because a folder with that name exists.", dest.display());
    }
    let stamp = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map(|d| d.as_millis())
        .unwrap_or(0);
    let backup_dir = gta_dir.join("SaveBackups").join(stamp.to_string()).join(profile);
    std::fs::create_dir_all(&backup_dir)?;
    std::fs::copy(dest, backup_dir.join(file_name)).with_context(|| format!("backing up {}", dest.display()))?;
    Ok(())
}

fn replace_save(tmp: &Path, dest: &Path) -> Result<()> {
    if let Err(first) = std::fs::rename(tmp, dest) {
        // POSIX rename replaces atomically. Windows refuses to overwrite, so
        // retry after removing the already-backed-up destination.
        if dest.is_file() {
            std::fs::remove_file(dest)?;
            std::fs::rename(tmp, dest)?;
        } else {
            return Err(first.into());
        }
    }
    Ok(())
}

/// Import SGTA save files directly or from a save-backup ZIP into
/// `saves/userdata/Documents/Rockstar Games/GTA V/Profiles/<profile-id>/`.
/// Only `SGTA*` files are written; the game data and shader directories are
/// never touched.
pub fn import_save(source: &Path, profile_hint: &str, gta_dir: &Path) -> Result<String> {
    if !source.is_file() {
        bail!("Save file not found or not a regular file: {}. Choose an SGTA* save file or a .zip save backup.", source.display());
    }
    let source_name = source
        .file_name()
        .and_then(|n| n.to_str())
        .context("The selected save file has an invalid name")?
        .to_string();
    let profiles = gta_dir.join("Profiles");
    std::fs::create_dir_all(&profiles)?;

    if source_name.to_ascii_lowercase().ends_with(".zip") {
        let file = File::open(source).with_context(|| format!("{}", source.display()))?;
        let mut archive = zip::ZipArchive::new(std::io::BufReader::with_capacity(1 << 20, file))
            .with_context(|| "Cannot read this ZIP backup. The archive may be incomplete or corrupt.")?;
        let mut embedded_profile: Option<String> = None;
        let mut embedded_jobs: Vec<(usize, String, String, u64)> = Vec::new();
        let mut raw_jobs: Vec<(usize, String, u64)> = Vec::new();
        let mut looks_like_game = false;

        for k in 0..archive.len() {
            let entry = match archive.by_index_raw(k) {
                Ok(e) => e,
                Err(_) => continue,
            };
            if entry.is_dir() {
                continue;
            }
            let Some(path) = entry.enclosed_name() else { continue };
            let parts: Vec<String> = path
                .components()
                .filter_map(|c| match c {
                    Component::Normal(s) => Some(s.to_string_lossy().into_owned()),
                    _ => None,
                })
                .collect();
            let Some(file_name) = parts.last().cloned() else { continue };
            if file_name == "manifest.json" && parts.iter().any(|p| p == "data") {
                looks_like_game = true;
            }
            if !file_name.starts_with("SGTA") {
                continue;
            }
            let size = entry.size();
            if size > MAX_SAVE_ENTRY_BYTES {
                bail!("{} is too large to be a GTA V save file.", file_name);
            }
            let profile = if parts.len() >= 3 && parts[parts.len() - 3] == "Profiles" {
                Some(parts[parts.len() - 2].clone())
            } else {
                None
            };
            if let Some(p) = profile {
                if !valid_profile_id(&p) {
                    bail!("The backup contains an invalid profile folder name: {p}");
                }
                match &embedded_profile {
                    Some(existing) if existing != &p => {
                        bail!("The backup contains saves for multiple profiles ({existing} and {p}). Import one profile at a time.");
                    }
                    _ => embedded_profile = Some(p.clone()),
                }
                embedded_jobs.push((k, p, file_name, size));
            } else {
                raw_jobs.push((k, file_name, size));
            }
        }

        let (profile, jobs): (String, Vec<(usize, String, u64)>) = if let Some(p) = embedded_profile {
            let jobs = embedded_jobs
                .into_iter()
                .filter(|(_, ep, _, _)| ep == &p)
                .map(|(k, _, f, s)| (k, f, s))
                .collect();
            (p, jobs)
        } else if !raw_jobs.is_empty() {
            (resolve_save_profile(gta_dir, profile_hint)?, raw_jobs)
        } else if looks_like_game {
            bail!("This ZIP is game data, not a save backup. Use Import Game Data from the Home screen instead.");
        } else {
            bail!("No SGTA save files were found in this ZIP archive. Choose a .zip save backup or select SGTA* save files directly.");
        };
        if jobs.is_empty() {
            bail!("No SGTA save files were found for the selected profile.");
        }
        if jobs.iter().map(|(_, _, s)| *s).sum::<u64>() > MAX_SAVE_TOTAL_BYTES {
            bail!("This save backup is too large to import safely.");
        }

        let profile_dir = profiles.join(&profile);
        std::fs::create_dir_all(&profile_dir)?;
        let mut written_total = 0u64;
        for (k, file_name, _) in &jobs {
            let mut entry = archive.by_index(*k).with_context(|| format!("reading {file_name} from the backup"))?;
            let dest = profile_dir.join(file_name);
            backup_existing(gta_dir, &profile, file_name, &dest)?;
            let tmp = profile_dir.join(format!(".{file_name}.importing"));
            let _ = std::fs::remove_file(&tmp);
            let result = (|| -> Result<u64> {
                let mut out = File::create(&tmp)?;
                let mut limited = (&mut entry).take(MAX_SAVE_ENTRY_BYTES + 1);
                let copied = std::io::copy(&mut limited, &mut out)?;
                if copied > MAX_SAVE_ENTRY_BYTES {
                    bail!("{} is too large to be a GTA V save file.", file_name);
                }
                out.sync_all()?;
                Ok(copied)
            })();
            let copied = match result {
                Ok(copied) => copied,
                Err(e) => {
                    let _ = std::fs::remove_file(&tmp);
                    return Err(e);
                }
            };
            written_total = written_total.saturating_add(copied);
            if written_total > MAX_SAVE_TOTAL_BYTES {
                let _ = std::fs::remove_file(&tmp);
                bail!("This save backup is too large to import safely.");
            }
            if let Err(e) = replace_save(&tmp, &dest) {
                let _ = std::fs::remove_file(&tmp);
                return Err(e).with_context(|| format!("saving {}", dest.display()));
            }
        }
        Ok(profile)
    } else {
        if !source_name.starts_with("SGTA") {
            bail!("Choose a GTA V save file (SGTA*) or a .zip save backup. Game data archives must be imported from the Home screen.");
        }
        let size = std::fs::metadata(source)?.len();
        if size == 0 {
            bail!("{} is empty and cannot be a valid save file.", source_name);
        }
        if size > MAX_SAVE_ENTRY_BYTES {
            bail!("{} is too large to be a GTA V save file.", source_name);
        }
        let profile = resolve_save_profile(gta_dir, profile_hint)?;
        let profile_dir = profiles.join(&profile);
        std::fs::create_dir_all(&profile_dir)?;
        let dest = profile_dir.join(&source_name);
        backup_existing(gta_dir, &profile, &source_name, &dest)?;
        let tmp = profile_dir.join(format!(".{source_name}.importing"));
        let _ = std::fs::remove_file(&tmp);
        if let Err(e) = std::fs::copy(source, &tmp).with_context(|| format!("copying {}", source.display())) {
            let _ = std::fs::remove_file(&tmp);
            return Err(e);
        }
        if let Err(e) = replace_save(&tmp, &dest) {
            let _ = std::fs::remove_file(&tmp);
            return Err(e).with_context(|| format!("saving {}", dest.display()));
        }
        Ok(profile)
    }
}

fn tidy_lists(data: &Path) -> Result<()> {
    let dlc = data.join("common/data/dlcList.xml");
    if let Ok(text) = std::fs::read_to_string(&dlc) {
        let kept: Vec<&str> = text.lines().filter(|l| !SKIPPED_DIRS.iter().any(|d| l.to_ascii_lowercase().contains(d))).collect();
        std::fs::write(&dlc, kept.join("\n") + "\n")?;
    }
    let manifest_path = data.join("manifest.json");
    let manifest = crate::game_data::load_manifest(data)?;
    std::fs::write(&manifest_path, serde_json::to_vec(&manifest)?)?;
    Ok(())
}

#[cfg(target_os = "ios")]
mod ffi {
    use std::ffi::{c_char, CStr, CString};
    use std::sync::Mutex;

    static ERROR: Mutex<Option<CString>> = Mutex::new(None);
    static IMPORTED_PROFILE: Mutex<Option<CString>> = Mutex::new(None);

    #[no_mangle]
    pub extern "C" fn muguet_import(zip: *const c_char, progress: extern "C" fn(u64, u64)) -> bool {
        let path = unsafe { CStr::from_ptr(zip) }.to_string_lossy().into_owned();
        let doc_root = crate::config::support_dir();
        let dest = crate::config::import_dest();
        match super::import(std::path::Path::new(&path), &dest, false, |d, t| progress(d, t)) {
            Ok(()) => {
                crate::game_folder::select_root(&doc_root, &dest);
                *ERROR.lock().unwrap() = None;
                true
            }
            Err(e) => {
                *ERROR.lock().unwrap() = CString::new(format!("{e:#}")).ok();
                false
            }
        }
    }

    #[no_mangle]
    pub extern "C" fn muguet_import_save(save: *const c_char, profile: *const c_char) -> bool {
        if save.is_null() {
            *ERROR.lock().unwrap() = CString::new("No save file was selected.").ok();
            return false;
        }
        let path = unsafe { CStr::from_ptr(save) }.to_string_lossy().into_owned();
        let profile_hint = if profile.is_null() {
            String::new()
        } else {
            unsafe { CStr::from_ptr(profile) }.to_string_lossy().into_owned()
        };
        let gta_dir = crate::config::support_dir().join("saves/userdata/Documents/Rockstar Games/GTA V");
        match super::import_save(std::path::Path::new(&path), &profile_hint, &gta_dir) {
            Ok(chosen) => {
                *ERROR.lock().unwrap() = None;
                eprintln!("[save] imported save data for profile [{chosen}]");
                *IMPORTED_PROFILE.lock().unwrap() = CString::new(chosen).ok();
                true
            }
            Err(e) => {
                *IMPORTED_PROFILE.lock().unwrap() = None;
                *ERROR.lock().unwrap() = CString::new(format!("{e:#}")).ok();
                false
            }
        }
    }

    #[no_mangle]
    pub extern "C" fn muguet_imported_profile() -> *const c_char {
        IMPORTED_PROFILE.lock().unwrap().as_ref().map(|s| s.as_ptr()).unwrap_or(std::ptr::null())
    }

    #[no_mangle]
    pub extern "C" fn muguet_import_error() -> *const c_char {
        ERROR.lock().unwrap().as_ref().map(|s| s.as_ptr()).unwrap_or(std::ptr::null())
    }

    #[no_mangle]
    pub extern "C" fn muguet_game_ready() -> bool {
        crate::config::game_ready()
    }

    #[no_mangle]
    pub extern "C" fn muguet_has_game_code() -> bool {
        crate::has_game_code()
    }
}
