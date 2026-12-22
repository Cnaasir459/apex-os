// Apex OS - config.rs
// Constantin Clerc (c22dev) - 0.1

use std::path::{Path, PathBuf};

#[cfg_attr(target_os = "ios", allow(dead_code))]
pub struct Startup {
    pub wasm_path: PathBuf,
    pub cache_dir: PathBuf,

    pub engine_args: Vec<String>,
}

const DEFAULT_CONFIG: &str = r#"{
  "scale": 0.5,
  "mouse_sensitivity": 2.0,
  "fullscreen": true,
  "fps_limit": 30,
  "start_mode": 2,
  "mute": false,
  "multiplayer": false,
  "host": false,
  "server": "",
  "player_name": "",
  "deep_optimization": true,
  "extra_args": []
}
"#;

pub(crate) fn support_dir() -> PathBuf {
    let home = std::env::var("HOME").unwrap_or_else(|_| "/tmp".into());
    if cfg!(target_os = "ios") {
        return PathBuf::from(home).join("Documents");
    }
    let base = PathBuf::from(home).join("Library/Application Support");
    let current = base.join("Apex OS");
    let legacy = base.join("Muguet");
    if current.exists() || !legacy.exists() { current } else { legacy }
}

pub fn game_dir() -> PathBuf {
    crate::game_folder::active_root(&support_dir())
}

/// Destination for a new ZIP import. Imports always use the standard
/// `Documents/game` folder (or a legacy `game/gamedat`) instead of replacing
/// an arbitrary folder that automatic detection found.
pub fn import_dest() -> PathBuf {
    let standard = support_dir().join("game");
    let old = standard.join("gamedat");
    if !standard.join("data").exists() && old.join("data/manifest.json").exists() {
        old
    } else {
        standard
    }
}

pub fn game_ready() -> bool {
    let dir = game_dir();
    let data = crate::game_folder::data_dir_for_root(&dir);
    data.join("manifest.json").is_file() && build_dir(&dir).is_some_and(|b| !cfg!(feature = "jit") || crate::code_embedded() || b.join("game.wasm").exists())
}

pub fn bundled_resources() -> Option<PathBuf> {
    let exe = std::env::current_exe().ok()?;
    let res = exe.parent()?.parent()?.join("Resources");
    (exe.parent()?.ends_with("Contents/MacOS") && res.is_dir()).then_some(res)
}

fn build_dir(root: &Path) -> Option<PathBuf> {
    crate::game_folder::find_build(root)
}

pub fn validate_game_files() -> anyhow::Result<()> {
    validate_game_files_with_progress(|_, _| {})
}

pub fn validate_game_files_with_progress(progress: impl FnMut(usize, usize)) -> anyhow::Result<()> {
    use anyhow::Context;
    let root = game_dir();
    let data = crate::game_folder::data_dir_for_root(&root);
    let data_manifest = data.join("manifest.json");
    anyhow::ensure!(data_manifest.is_file(), "Game data is missing. Import a complete compatible game.zip");
    // Validate old imports too, before streaming starts, and give HTTPFS the
    // reconciled manifest rather than the stale sizes in the original ZIP.
    let manifest = crate::game_data::load_manifest_with_progress(&data, progress)?;
    let build = build_dir(&root).context("Missing shader pack")?;
    let index = build.join("shaders/index.json");
    anyhow::ensure!(std::fs::metadata(&index)?.len() <= 64 << 20, "Shader index is too large");
    let shaders: serde_json::Value = serde_json::from_slice(&std::fs::read(index)?).context("Invalid shader index")?;
    anyhow::ensure!(shaders.as_object().is_some_and(|o| !o.is_empty()), "Shader pack is empty");
    let _ = crate::game_data::RUNTIME_MANIFEST.set(std::sync::Arc::from(serde_json::to_vec(&manifest)?));
    eprintln!("[config] verified game manifest and shader pack");
    Ok(())
}

fn set_default(key: &str, value: impl AsRef<std::ffi::OsStr>) {
    if std::env::var_os(key).is_none() {
        std::env::set_var(key, value);
    }
}

fn redirect_logs_if_detached() {
    extern "C" {
        fn isatty(fd: i32) -> i32;
        fn dup2(old: i32, new: i32) -> i32;
    }

    if cfg!(target_os = "ios") {
        return;
    }
    let in_bundle = std::env::current_exe().map(|p| p.to_string_lossy().contains(".app/Contents/MacOS/")).unwrap_or(false);
    if !in_bundle || unsafe { isatty(2) } != 0 {
        return;
    }
    let home = std::env::var("HOME").unwrap_or_else(|_| "/tmp".into());
    let path = PathBuf::from(home).join("Library/Logs/Apex OS.log");
    if let Ok(f) = std::fs::File::create(&path) {
        use std::os::fd::IntoRawFd;
        let fd = f.into_raw_fd();
        unsafe {
            dup2(fd, 2);
            dup2(fd, 1);
        }
    }
}

pub fn setup() -> anyhow::Result<Startup> {
    redirect_logs_if_detached();
    let support = support_dir();
    std::fs::create_dir_all(support.join("saves"))?;

    let cfg_path = support.join("config.json");
    if !cfg_path.exists() {
        std::fs::write(&cfg_path, DEFAULT_CONFIG)?;
    }
    let engine_args = settings(&cfg_path);
    #[cfg(target_os = "ios")]
    crate::touch::update_settings_from_env();

    set_default("MUGUET_FSROOT", support.join("saves"));
    #[cfg(not(target_os = "ios"))]
    let build = locate()?;
    // On iOS the launcher must be able to open before game data is imported so
    // the user can install a .zip from Files. Use an absolute placeholder under
    // the app's support directory instead of `PathBuf::default()` (whose
    // `join("game.wasm")` produced a relative path that looked like installed
    // data). `validate_game_files()` and `load_module()` still reject missing
    // data before any game module is loaded, and `game_ready()` reports false
    // to the launcher UI so it shows the missing-game-data state.
    #[cfg(target_os = "ios")]
    let build = match locate() {
        Ok(build) => build,
        Err(e) => {
            eprintln!("[config] {e:#}; opening launcher in missing-game-data state");
            support.join("missing-game-data")
        }
    };
    Ok(Startup { wasm_path: build.join("game.wasm"), cache_dir: support, engine_args })
}

fn locate() -> anyhow::Result<PathBuf> {
    let root = game_dir();
    let data = crate::game_folder::data_dir_for_root(&root);
    let build = build_dir(&root).filter(|_| game_ready()).ok_or_else(|| anyhow::anyhow!("no game data: paste the extracted game folder into Files › On My iPhone › APEX OS and rescan, or import a complete game.zip from the launcher"))?;
    std::env::set_var("MUGUET_DATA", data);
    std::env::set_var("MUGUET_SHADERS", build.join("shaders"));
    eprintln!("[config] game {}", root.display());
    Ok(build)
}

const SETTING_VARS: &[&str] = &[
    "MUGUET_SCALE", "MUGUET_MOUSE_SENS", "MUGUET_TOUCH_SENS", "MUGUET_AIM_SENS", "MUGUET_AIM_MODE", "MUGUET_FIRE_AIM",
    "MUGUET_RES", "MUGUET_FULLSCREEN", "MUGUET_MUTE", "MUGUET_HOST", "MUGUET_SERVER", "MUGUET_ROOM", "MUGUET_NAME", "MUGUET_PVP",
    "MUGUET_MODE", "MUGUET_PROMOTION_SYNC", "MUGUET_DEEP_OPTIMIZATION", "MUGUET_BUTTON_SCALE", "MUGUET_BUTTON_OFFSET_X", "MUGUET_BUTTON_OFFSET_Y",
    "MUGUET_BUTTON_OPACITY", "MUGUET_STICK_OFFSET_X", "MUGUET_STICK_OFFSET_Y", "MUGUET_MAX_PLAYERS"
];

#[no_mangle]
pub extern "C" fn muguet_reload_settings() {
    #[cfg(target_os = "ios")]
    {
        let _ = reload();
    }
}

#[cfg(target_os = "ios")]
pub fn reload() -> Vec<String> {
    for v in SETTING_VARS { std::env::remove_var(v); }
    let args = settings(&support_dir().join("config.json"));
    if let Err(e) = locate() {
        eprintln!("[config] {e:#}");
    }
    crate::touch::update_settings_from_env();
    eprintln!("[config] launcher settings applied: {}", args.join(" "));
    args
}

fn settings(cfg_path: &Path) -> Vec<String> {
    let _ = SETTING_VARS;
    let cfg: serde_json::Value = std::fs::read_to_string(&cfg_path)
        .ok()
        .and_then(|t| serde_json::from_str(&t).map_err(|e| eprintln!("[config] {}: {e}", cfg_path.display())).ok())
        .unwrap_or_else(|| serde_json::from_str(DEFAULT_CONFIG).unwrap());
    let num = |k: &str| cfg.get(k).and_then(|v| v.as_f64());
    let flag = |k: &str| cfg.get(k).and_then(|v| v.as_bool()).unwrap_or(false);
    if let Some(v) = num("scale") { set_default("MUGUET_SCALE", v.to_string()); }
    if let Some(v) = num("mouse_sensitivity") { set_default("MUGUET_MOUSE_SENS", v.to_string()); }
    if let Some(v) = num("touch_sensitivity") { set_default("MUGUET_TOUCH_SENS", v.to_string()); }
    set_default("MUGUET_AIM_SENS", num("aim_sensitivity").unwrap_or(0.8).clamp(0.1, 5.0).to_string());
    set_default("MUGUET_AIM_MODE", cfg.get("aim_mode").and_then(|v| v.as_str()).unwrap_or("toggle"));
    set_default("MUGUET_FIRE_AIM", if cfg.get("fire_aim").and_then(|v| v.as_bool()).unwrap_or(true) { "1" } else { "0" });
    if let Some(r) = cfg.get("resolution").and_then(|v| v.as_str()) { set_default("MUGUET_RES", r); }
    if flag("fullscreen") { set_default("MUGUET_FULLSCREEN", "1"); }
    if flag("mute") { set_default("MUGUET_MUTE", "1"); }

    if let Some(v) = num("button_scale") { set_default("MUGUET_BUTTON_SCALE", v.to_string()); }
    if let Some(v) = num("button_offset_x") { set_default("MUGUET_BUTTON_OFFSET_X", v.to_string()); }
    if let Some(v) = num("button_offset_y") { set_default("MUGUET_BUTTON_OFFSET_Y", v.to_string()); }
    if let Some(v) = num("button_opacity") { set_default("MUGUET_BUTTON_OPACITY", v.to_string()); }
    if let Some(v) = num("stick_offset_x") { set_default("MUGUET_STICK_OFFSET_X", v.to_string()); }
    if let Some(v) = num("stick_offset_y") { set_default("MUGUET_STICK_OFFSET_Y", v.to_string()); }

    let deep_optimization = cfg.get("deep_optimization").and_then(|v| v.as_bool()).unwrap_or(true);
    set_default("MUGUET_DEEP_OPTIMIZATION", if deep_optimization { "1" } else { "0" });

    let promotion_sync = cfg.get("promotion_sync").and_then(|v| v.as_bool()).unwrap_or(false);
    crate::performance::set_promotion_sync(promotion_sync);
    set_default("MUGUET_PROMOTION_SYNC", if promotion_sync { "1" } else { "0" });

    let text = |k: &str| cfg.get(k).and_then(|v| v.as_str()).map(str::trim).filter(|v| !v.is_empty());
    if flag("multiplayer") {
        if flag("host") {
            set_default("MUGUET_HOST", "1");
        } else {
            let srv = text("server").unwrap_or("18.143.103.253");
            set_default("MUGUET_SERVER", srv);
        }
    }
    if let Some(v) = text("room") {
        let pass = text("room_pass").unwrap_or("");
        let full_room = if pass.is_empty() {
            v.to_string()
        } else {
            format!("{v}#{pass}")
        };
        set_default("MUGUET_ROOM", full_room);
    }
    if let Some(v) = text("player_name") { set_default("MUGUET_NAME", v); }
    set_default("MUGUET_PVP", if flag("pvp") { "1" } else { "0" });
    let max_players = cfg.get("max_players").and_then(|v| v.as_u64()).unwrap_or(32).clamp(2, 64);
    set_default("MUGUET_MAX_PLAYERS", max_players.to_string());

    let mut engine_args = Vec::new();

    let fps = std::env::var("MUGUET_FPS").ok().and_then(|v| v.parse::<f64>().ok()).or_else(|| num("fps_limit")).unwrap_or(60.0);
    crate::performance::set_frame_limit(fps);
    engine_args.push(format!("-frameLimit={}", crate::performance::engine_frame_limit(fps)));

    let start_mode = std::env::var("MUGUET_START").ok().and_then(|v| v.parse::<f64>().ok()).or_else(|| num("start_mode")).unwrap_or(2.0) as i64;
    let start_mode = if (1..=2).contains(&start_mode) { start_mode } else { 2 };
    let mode_name = if start_mode == 1 { "story" } else { "sandbox" };
    set_default("MUGUET_MODE", mode_name);
    if !std::env::args().any(|a| a.starts_with("-wasmstartchoice")) {
        engine_args.push(format!("-wasmstartchoice={start_mode}"));
    }
    if let Some(extra) = cfg.get("extra_args").and_then(|v| v.as_array()) {
        engine_args.extend(extra.iter().filter_map(|a| a.as_str().map(String::from)));
    }
    let gfx = CustomGraphics {
        texture_quality: num("texture_quality").map(|q| q as i64),
        shadow_quality: num("shadow_quality").map(|q| q as i64).unwrap_or(1),
        shadow_distance: num("shadow_distance").unwrap_or(0.5),
        reflection_quality: num("reflection_quality").map(|q| q as i64).unwrap_or(1),
        grass_quality: num("grass_quality").map(|q| q as i64).unwrap_or(0),
        water_quality: num("water_quality").map(|q| q as i64).unwrap_or(0),
        particle_quality: num("particle_quality").map(|q| q as i64).unwrap_or(0),
        postfx: num("postfx").map(|q| q as i64).unwrap_or(0),
        anisotropic_filtering: num("anisotropic_filtering").map(|q| q as i64).unwrap_or(0),
        fxaa: cfg.get("fxaa").and_then(|v| v.as_bool()).unwrap_or(true),
        city_density: num("city_density").unwrap_or(0.0),
        ped_density: num("ped_density").unwrap_or(0.5),
        distance_scaling: num("distance_scaling").unwrap_or(0.0),
        deep_optimization,
    };
    fix_settings(gfx);
    engine_args
}

const DEFAULT_SAFE_SETTINGS_XML: &str = r#"<?xml version="1.0" encoding="UTF-8"?>
<Settings>
  <version value="27" />
  <configSource>SMC_AUTO</configSource>
  <graphics>
    <TextureQuality value="0" />
    <ShaderQuality value="1" />
    <ShadowQuality value="1" />
    <ReflectionQuality value="1" />
    <ReflectionMSAA value="0" />
    <SSAO value="0" />
    <AnisotropicFiltering value="0" />
    <MSAA value="0" />
    <MSAAFragments value="0" />
    <MSAAPostProcess value="0" />
    <WaterQuality value="0" />
    <ParticleQuality value="0" />
    <GrassQuality value="0" />
    <DeepSurfaceQuality value="0" />
    <PedLodBias value="0.200000" />
    <VehicleLodBias value="0.000000" />
    <Shadow_Distance value="1.000000" />
    <Shadow_SoftShadows value="0" />
    <Shadow_ParticleShadows value="false" />
    <Shadow_SplitZStart value="0.930000" />
    <Shadow_SplitZEnd value="0.890000" />
    <Shadow_aircraftExpBloom value="0.300000" />
    <Shadow_DisableScreenSizeCheck value="false" />
    <Reflection_MipBlur value="true" />
    <FXAA value="true" />
    <TXAA value="false" />
    <Lighting_FogVolumes value="false" />
    <Shader_SSA value="false" />
    <DX_Version value="2" />
    <CityDensity value="0.000000" />
    <PedVarietyMultiplier value="0.000000" />
    <VehicleVarietyMultiplier value="0.000000" />
    <PostFX value="0" />
    <DoF value="false" />
    <HdStreamingInFlight value="false" />
    <MaxLodScale value="0.000000" />
    <MotionBlurStrength value="0.000000" />
  </graphics>
  <system>
    <Windowed value="2" />
  </system>
  <video>
    <Windowed value="2" />
    <VSync value="1" />
  </video>
</Settings>
"#;

fn find_all_settings_files(dir: &Path) -> Vec<PathBuf> {
    let mut out = Vec::new();
    if !dir.is_dir() { return out; }
    if let Ok(entries) = std::fs::read_dir(dir) {
        for entry in entries.flatten() {
            let p = entry.path();
            if p.is_dir() {
                out.extend(find_all_settings_files(&p));
            } else if p.file_name().and_then(|n| n.to_str()) == Some("settings.xml") {
                out.push(p);
            }
        }
    }
    out
}

#[no_mangle]
pub extern "C" fn muguet_reset_game_settings() -> bool {
    let base = support_dir().join("saves");
    let mut modified = false;
    let paths = find_all_settings_files(&base);
    for p in paths {
        let _ = std::fs::remove_file(&p);
        modified = true;
    }
    let default_dir = base.join("userdata/Documents/Rockstar Games/GTA V");
    let _ = std::fs::create_dir_all(&default_dir);
    let _ = std::fs::write(default_dir.join("settings.xml"), DEFAULT_SAFE_SETTINGS_XML);
    eprintln!("[config] game settings reset to safe defaults");
    modified
}

const LOW_RAM_POTATO_SETTINGS_XML: &str = r#"<?xml version="1.0" encoding="UTF-8"?>
<Settings>
  <version value="27" />
  <configSource>SMC_AUTO</configSource>
  <graphics>
    <TextureQuality value="0" />
    <ShaderQuality value="1" />
    <ShadowQuality value="1" />
    <ReflectionQuality value="1" />
    <ReflectionMSAA value="0" />
    <SSAO value="0" />
    <AnisotropicFiltering value="0" />
    <MSAA value="0" />
    <MSAAFragments value="0" />
    <MSAAPostProcess value="0" />
    <WaterQuality value="0" />
    <ParticleQuality value="0" />
    <GrassQuality value="0" />
    <DeepSurfaceQuality value="0" />
    <PedLodBias value="-0.500000" />
    <VehicleLodBias value="-0.500000" />
    <Shadow_Distance value="0.500000" />
    <Shadow_SoftShadows value="0" />
    <Shadow_ParticleShadows value="false" />
    <Shadow_SplitZStart value="0.930000" />
    <Shadow_SplitZEnd value="0.890000" />
    <Shadow_aircraftExpBloom value="0.000000" />
    <Shadow_DisableScreenSizeCheck value="true" />
    <Reflection_MipBlur value="false" />
    <FXAA value="false" />
    <TXAA value="false" />
    <Lighting_FogVolumes value="false" />
    <Shader_SSA value="false" />
    <DX_Version value="2" />
    <CityDensity value="0.000000" />
    <PedVarietyMultiplier value="0.000000" />
    <VehicleVarietyMultiplier value="0.000000" />
    <PostFX value="0" />
    <DoF value="false" />
    <HdStreamingInFlight value="false" />
    <MaxLodScale value="0.000000" />
    <MotionBlurStrength value="0.000000" />
  </graphics>
  <system>
    <Windowed value="2" />
  </system>
  <video>
    <Windowed value="2" />
    <VSync value="1" />
  </video>
</Settings>
"#;

#[no_mangle]
pub extern "C" fn muguet_apply_low_ram_preset() -> bool {
    let base = support_dir().join("saves");
    let mut ok = true;
    for p in find_all_settings_files(&base) {
        if let Err(e) = std::fs::write(&p, LOW_RAM_POTATO_SETTINGS_XML) {
            eprintln!("[config] failed to write low-RAM preset to {}: {e}", p.display());
            ok = false;
        }
    }
    let default_path = base.join("userdata/Documents/Rockstar Games/GTA V/settings.xml");
    if let Some(parent) = default_path.parent() {
        if let Err(e) = std::fs::create_dir_all(parent) {
            eprintln!("[config] failed to create {}: {e}", parent.display());
            ok = false;
        }
    }
    if let Err(e) = std::fs::write(&default_path, LOW_RAM_POTATO_SETTINGS_XML) {
        eprintln!("[config] failed to write low-RAM preset to {}: {e}", default_path.display());
        ok = false;
    }
    if ok {
        eprintln!("[config] applied low-memory graphics preset to settings.xml");
    }
    ok
}

#[derive(Clone, Copy)]
pub struct CustomGraphics {
    pub texture_quality: Option<i64>,
    pub shadow_quality: i64,
    pub shadow_distance: f64,
    pub reflection_quality: i64,
    pub grass_quality: i64,
    pub water_quality: i64,
    pub particle_quality: i64,
    pub postfx: i64,
    pub anisotropic_filtering: i64,
    pub fxaa: bool,
    pub city_density: f64,
    pub ped_density: f64,
    pub distance_scaling: f64,
    pub deep_optimization: bool,
}

fn set_num(new: &mut String, tag: &str, fix: impl Fn(i64) -> i64) {
    let re = regex::Regex::new(&format!(r#"<{tag}\s+value="(\d+)"\s*/>"#)).unwrap();
    if let Some(c) = re.captures(new) {
        if let Ok(v) = c[1].parse::<i64>() {
            let to = fix(v);
            if to != v {
                *new = re.replace(new, format!(r#"<{tag} value="{to}" />"#).as_str()).into_owned();
                eprintln!("[config] {tag} {v} -> {to}");
            }
        }
    }
}

fn set_float(new: &mut String, tag: &str, target: f64) {
    let re = regex::Regex::new(&format!(r#"<{tag}\s+value="[^"]*"\s*/>"#)).unwrap();
    if re.is_match(new) {
        *new = re.replace(new, format!(r#"<{tag} value="{target:.6}" />"#).as_str()).into_owned();
    }
}

fn set_bool(new: &mut String, tag: &str, target: bool) {
    let re = regex::Regex::new(&format!(r#"<{tag}\s+value="(?:true|false|\d+)"\s*/>"#)).unwrap();
    let target_str = if target { "true" } else { "false" };
    if re.is_match(new) {
        *new = re.replace(new, format!(r#"<{tag} value="{target_str}" />"#).as_str()).into_owned();
    }
}

fn fix_settings(gfx: CustomGraphics) {
    let base = support_dir().join("saves");
    let mut paths = find_all_settings_files(&base);
    let default_path = base.join("userdata/Documents/Rockstar Games/GTA V/settings.xml");
    if !default_path.exists() {
        if let Some(parent) = default_path.parent() {
            let _ = std::fs::create_dir_all(parent);
        }
        let _ = std::fs::write(&default_path, DEFAULT_SAFE_SETTINGS_XML);
    }
    if !paths.contains(&default_path) {
        paths.push(default_path);
    }
    for path in paths {
        let Ok(xml) = std::fs::read_to_string(&path) else { continue };
        let mut new = xml.clone();

        // CRITICAL FIX: ShaderQuality MUST be 1 (High).
        // The shader pack (shaders/index.json) only contains WGSL shaders compiled for Quality 1.
        // Quality 2 (Very High) causes missing shaders -> pipeline returns None -> all draw calls skipped -> black screen!
        set_num(&mut new, "ShaderQuality", |_| 1);
        set_num(&mut new, "DX_Version", |_| 2);
        set_num(&mut new, "Windowed", |_| 2);

        // MSAA and TXAA must be disabled on iOS (causes massive VRAM spikes > 3GB and Metal attachment failures)
        set_num(&mut new, "MSAA", |_| 0);
        set_num(&mut new, "MSAAFragments", |_| 0);
        set_num(&mut new, "MSAAPostProcess", |_| 0);
        set_num(&mut new, "ReflectionMSAA", |_| 0);
        set_bool(&mut new, "TXAA", false);

        // Tessellation is unsupported and causes WebAssembly / Metal pipeline failures
        set_num(&mut new, "Tessellation", |_| 0);

        // Disable heavy soft shadows and flying streaming
        set_num(&mut new, "Shadow_SoftShadows", |_| 0);
        set_bool(&mut new, "Lighting_FogVolumes", false);
        set_bool(&mut new, "Shader_SSA", false);
        set_bool(&mut new, "DoF", false);
        set_bool(&mut new, "HdStreamingInFlight", false);

        // Cap texture quality to prevent OOM exceeding iOS 2.8GB app ceiling
        if let Some(q) = gfx.texture_quality {
            set_num(&mut new, "TextureQuality", move |_| q.clamp(0, 2));
        } else {
            set_num(&mut new, "TextureQuality", |v| v.min(1));
        }

        if gfx.deep_optimization {
            set_num(&mut new, "ShadowQuality", |_| gfx.shadow_quality.clamp(1, 2));
            set_num(&mut new, "GrassQuality", |_| gfx.grass_quality.clamp(0, 1));
            set_num(&mut new, "ReflectionQuality", |_| gfx.reflection_quality.clamp(1, 2));
            set_num(&mut new, "WaterQuality", |_| gfx.water_quality.clamp(0, 1));
            set_num(&mut new, "ParticleQuality", |_| gfx.particle_quality.clamp(0, 1));
            set_num(&mut new, "PostFX", |_| gfx.postfx.clamp(0, 1));
        } else {
            set_num(&mut new, "ShadowQuality", |_| gfx.shadow_quality.clamp(1, 3));
            set_num(&mut new, "GrassQuality", |_| gfx.grass_quality.clamp(0, 2));
            set_num(&mut new, "ReflectionQuality", |_| gfx.reflection_quality.clamp(1, 3));
            set_num(&mut new, "WaterQuality", |_| gfx.water_quality.clamp(0, 2));
            set_num(&mut new, "ParticleQuality", |_| gfx.particle_quality.clamp(0, 2));
            set_num(&mut new, "PostFX", |_| gfx.postfx.clamp(0, 2));
        }

        set_float(&mut new, "Shadow_Distance", gfx.shadow_distance.clamp(0.5, 2.0));
        set_num(&mut new, "AnisotropicFiltering", |_| gfx.anisotropic_filtering.clamp(0, 16));
        set_bool(&mut new, "FXAA", gfx.fxaa);
        set_float(&mut new, "CityDensity", gfx.city_density.clamp(0.0, 1.0));
        set_float(&mut new, "PedVarietyMultiplier", gfx.ped_density.clamp(0.0, 1.0));
        set_float(&mut new, "VehicleVarietyMultiplier", gfx.city_density.clamp(0.0, 1.0));
        set_float(&mut new, "PedLodBias", gfx.distance_scaling.clamp(-0.5, 1.0));
        set_float(&mut new, "VehicleLodBias", gfx.distance_scaling.clamp(-0.5, 1.0));

        if new != xml {
            let _ = std::fs::write(&path, new.as_bytes());
            eprintln!("[config] sanitized and updated settings at {}", path.display());
        }
    }
}
