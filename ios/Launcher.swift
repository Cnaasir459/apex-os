// Apex OS - Launcher.swift
// Constantin Clerc (c22dev) - 0.1

import SwiftUI
import UIKit
import UniformTypeIdentifiers

private enum ObsidianPalette {
    static let background = Color(red: 0.0392, green: 0.0510, blue: 0.0706)
    static let cyan = Color(red: 0, green: 0.898, blue: 1)
    static let amber = Color(red: 1, green: 0.702, blue: 0)
    static let panel = Color(red: 0.055, green: 0.075, blue: 0.10)
    static let border = Color.white.opacity(0.12)
}

private struct HiddenScrollContentBackground: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 16.0, *) {
            content.scrollContentBackground(.hidden)
        } else {
            content
        }
    }
}

let configURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    .appendingPathComponent("config.json")

final class Settings: ObservableObject {
    @Published var mode = 2
    @Published var scale = 0.5
    @Published var fps = 60
    @Published var textures = 0
    @Published var touch = 1.5
    @Published var aimSensitivity = 0.8
    @Published var aimMode = "toggle"
    @Published var fireAim = true
    @Published var mute = false
    @Published var multiplayer = false
    @Published var host = false
    @Published var server = "18.143.103.253"
    @Published var name = "Player" + String(Int.random(in: 100...999))
    @Published var roomDigits = String(Int.random(in: 1000...9999))
    @Published var joinCode = ""
    @Published var roomPass = ""
    @Published var roomMode = "create" // "create", "join", "public", "lan"
    @Published var pvp = false
    @Published var promotionSync = false
    @Published var deepOptimization = false
    @Published var maxPlayers = 32

    // Granular game graphics options
    @Published var shadowQuality = 1 // 1: Normal, 2: High, 3: Very High
    @Published var shadowDistance = 1.0 // 0.5: Short, 1.0: Normal, 1.5: Far
    @Published var reflectionQuality = 1 // 1: Normal, 2: High, 3: Very High
    @Published var grassQuality = 0 // 0: Normal, 1: High, 2: Very High
    @Published var waterQuality = 0 // 0: Normal, 1: High, 2: Very High
    @Published var particleQuality = 0 // 0: Normal, 1: High, 2: Very High
    @Published var postFx = 0 // 0: Normal, 1: High, 2: Very High
    @Published var anisotropicFiltering = 0 // 0: Off, 4: x4, 8: x8, 16: x16
    @Published var fxaa = true // true / false
    @Published var cityDensity = 0.5 // 0.0: Empty, 0.5: Medium, 1.0: Dense
    @Published var pedDensity = 0.5 // 0.0: Low, 0.5: Medium, 1.0: High
    @Published var distanceScaling = 0.0 // -0.5: Potato, 0.0: Normal, 0.5: Extended

    @Published var buttonScale = 1.0
    @Published var buttonOffsetX = 0.0
    @Published var buttonOffsetY = 0.0
    @Published var buttonOpacity = 0.22
    @Published var stickOffsetX = 0.0
    @Published var stickOffsetY = 0.0
    @Published var customButtons: [Int: [Double]] = [:]
    var extra: [String: Any] = [:]

    func apply120FpsBoost() {
        fps = 120
        scale = 0.5
        textures = 0
        shadowQuality = 1
        shadowDistance = 0.5
        reflectionQuality = 1
        grassQuality = 0
        waterQuality = 0
        particleQuality = 0
        postFx = 0
        anisotropicFiltering = 0
        fxaa = true
        cityDensity = 0.0
        pedDensity = 0.0
        distanceScaling = -0.5
        deepOptimization = true
        promotionSync = true
        do { try save() } catch {}
        muguet_reload_settings()
    }

    func applyLowRamMode() {
        fps = 30
        scale = 0.35
        textures = 0
        shadowQuality = 1
        shadowDistance = 0.5
        reflectionQuality = 1
        grassQuality = 0
        waterQuality = 0
        particleQuality = 0
        postFx = 0
        anisotropicFiltering = 0
        fxaa = false
        cityDensity = 0.0
        pedDensity = 0.0
        distanceScaling = -0.5
        deepOptimization = true
        promotionSync = false
        do { try save() } catch {}
        _ = muguet_apply_low_ram_preset()
        muguet_reload_settings()
    }

    var formattedCreateCode: String {
        let m = mode == 1 ? "S" : "B"
        let p = pvp ? "X" : "P"
        return "\(m)\(p)-\(roomDigits)"
    }

    init() {
        guard let data = try? Data(contentsOf: configURL),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return }
        extra = json
        if let v = json["start_mode"] as? Int, (1...2).contains(v) { mode = v }
        if let v = json["scale"] as? Double { scale = v }
        if let v = json["fps_limit"] as? Int, [30, 60, 120].contains(v) { fps = v }
        if let v = json["max_players"] as? Int, [16, 32, 64].contains(v) { maxPlayers = v }
        if let v = json["texture_quality"] as? Int, (0...2).contains(v) { textures = v }
        if let v = json["touch_sensitivity"] as? Double { touch = max(0.1, min(10.0, v)) }
        if let v = json["aim_sensitivity"] as? Double { aimSensitivity = max(0.1, min(5.0, v)) }
        if let v = json["aim_mode"] as? String, ["toggle", "hold"].contains(v) { aimMode = v }
        if let v = json["fire_aim"] as? Bool { fireAim = v }
        if let v = json["mute"] as? Bool { mute = v }
        if let v = json["multiplayer"] as? Bool { multiplayer = v }
        if let v = json["host"] as? Bool { host = v }
        if let v = json["server"] as? String, !v.trimmingCharacters(in: .whitespaces).isEmpty { server = v }
        if let v = json["room_digits"] as? String, !v.trimmingCharacters(in: .whitespaces).isEmpty {
            roomDigits = v
        } else if let v = json["room"] as? String {
            let digits = v.filter { $0.isNumber }
            if !digits.isEmpty { roomDigits = String(digits.prefix(4)) }
        }
        if let v = json["join_code"] as? String { joinCode = v }
        if let v = json["room_pass"] as? String { roomPass = v }
        if let v = json["room_mode"] as? String, ["create", "join", "public", "lan"].contains(v) { roomMode = v }
        if let v = json["pvp"] as? Bool { pvp = v }
        if let v = json["promotion_sync"] as? Bool { promotionSync = v }
        if let v = json["deep_optimization"] as? Bool { deepOptimization = v }
        if let v = json["shadow_quality"] as? Int, (1...3).contains(v) { shadowQuality = v }
        if let v = json["shadow_distance"] as? Double { shadowDistance = max(0.5, min(2.0, v)) }
        if let v = json["reflection_quality"] as? Int, (1...3).contains(v) { reflectionQuality = v }
        if let v = json["grass_quality"] as? Int, (0...2).contains(v) { grassQuality = v }
        if let v = json["water_quality"] as? Int, (0...2).contains(v) { waterQuality = v }
        if let v = json["particle_quality"] as? Int, (0...2).contains(v) { particleQuality = v }
        if let v = json["postfx"] as? Int, (0...2).contains(v) { postFx = v }
        if let v = json["anisotropic_filtering"] as? Int, [0, 2, 4, 8, 16].contains(v) { anisotropicFiltering = v }
        if let v = json["fxaa"] as? Bool { fxaa = v }
        if let v = json["city_density"] as? Double { cityDensity = max(0.0, min(1.0, v)) }
        if let v = json["ped_density"] as? Double { pedDensity = max(0.0, min(1.0, v)) }
        if let v = json["distance_scaling"] as? Double { distanceScaling = max(-0.5, min(1.0, v)) }
        if let v = json["button_scale"] as? Double { buttonScale = max(0.6, min(2.0, v)) }
        if let v = json["button_offset_x"] as? Double { buttonOffsetX = max(-150.0, min(150.0, v)) }
        if let v = json["button_offset_y"] as? Double { buttonOffsetY = max(-150.0, min(150.0, v)) }
        if let v = json["button_opacity"] as? Double { buttonOpacity = max(0.1, min(0.9, v)) }
        if let v = json["stick_offset_x"] as? Double { stickOffsetX = max(-100.0, min(150.0, v)) }
        if let v = json["stick_offset_y"] as? Double { stickOffsetY = max(-100.0, min(150.0, v)) }
        if let v = json["player_name"] as? String, !v.trimmingCharacters(in: .whitespaces).isEmpty && v != "iPhone" && v != "iPad" {
            name = v
        }
        if let dict = json["custom_buttons"] as? [String: [Double]] {
            for (k, v) in dict {
                if let idx = Int(k), v.count >= 3 {
                    customButtons[idx] = v
                }
            }
        }
        applyCustomLayout()
    }

    func parseJoinCode(_ code: String) {
        let clean = code.trimmingCharacters(in: .whitespaces).uppercased()
        if clean.hasPrefix("S") {
            mode = 1
        } else if clean.hasPrefix("B") {
            mode = 2
        }
        if clean.contains("X") {
            pvp = true
        } else if clean.contains("P") {
            pvp = false
        }
    }

    func save() throws {
        var json = extra
        let srv = server.trimmingCharacters(in: .whitespaces)
        json["server"] = srv.isEmpty ? "18.143.103.253" : srv
        json["multiplayer"] = multiplayer
        json["host"] = (roomMode == "lan")
        json["room_mode"] = roomMode
        json["promotion_sync"] = promotionSync
        json["deep_optimization"] = deepOptimization
        json["max_players"] = maxPlayers
        json["room_digits"] = roomDigits
        json["join_code"] = joinCode

        if multiplayer {
            if roomMode == "create" {
                let m = mode == 1 ? "story" : "sandbox"
                let r = pvp ? "pvp" : "peace"
                let rm = "\(m)-\(r)-\(roomDigits)"
                json["room"] = rm
                json["room_pass"] = roomPass.trimmingCharacters(in: .whitespaces)
                json["start_mode"] = mode
                json["pvp"] = pvp
            } else if roomMode == "join" {
                parseJoinCode(joinCode)
                let m = mode == 1 ? "story" : "sandbox"
                let r = pvp ? "pvp" : "peace"
                let digits = joinCode.filter { $0.isNumber }
                let rm = "\(m)-\(r)-\(digits.isEmpty ? "default" : digits)"
                json["room"] = rm
                json["room_pass"] = roomPass.trimmingCharacters(in: .whitespaces)
                json["start_mode"] = mode
                json["pvp"] = pvp
            } else if roomMode == "public" {
                let m = mode == 1 ? "story" : "sandbox"
                json["room"] = "\(m)-public"
                json["room_pass"] = ""
                json["start_mode"] = mode
                json["pvp"] = false
            } else { // lan
                let m = mode == 1 ? "story" : "sandbox"
                json["room"] = "\(m)-lan"
                json["room_pass"] = ""
                json["start_mode"] = mode
                json["pvp"] = pvp
            }
        } else {
            json["start_mode"] = mode
            json["room"] = "default"
            json["room_pass"] = ""
            json["pvp"] = false
        }

        json["scale"] = scale
        json["fps_limit"] = fps
        json["texture_quality"] = textures
        json["shadow_quality"] = shadowQuality
        json["shadow_distance"] = shadowDistance
        json["reflection_quality"] = reflectionQuality
        json["grass_quality"] = grassQuality
        json["water_quality"] = waterQuality
        json["particle_quality"] = particleQuality
        json["postfx"] = postFx
        json["anisotropic_filtering"] = anisotropicFiltering
        json["fxaa"] = fxaa
        json["city_density"] = cityDensity
        json["ped_density"] = pedDensity
        json["distance_scaling"] = distanceScaling
        json["touch_sensitivity"] = (touch * 100).rounded() / 100
        json["aim_sensitivity"] = (aimSensitivity * 100).rounded() / 100
        json["aim_mode"] = aimMode
        json["fire_aim"] = fireAim
        json["mute"] = mute
        json["button_scale"] = (buttonScale * 100).rounded() / 100
        json["button_offset_x"] = (buttonOffsetX * 10).rounded() / 10
        json["button_offset_y"] = (buttonOffsetY * 10).rounded() / 10
        json["button_opacity"] = (buttonOpacity * 100).rounded() / 100
        json["stick_offset_x"] = (stickOffsetX * 10).rounded() / 10
        json["stick_offset_y"] = (stickOffsetY * 10).rounded() / 10
        let nm = name.trimmingCharacters(in: .whitespaces)
        json["player_name"] = nm.isEmpty ? "Player" : nm
        var cbJson: [String: [Double]] = [:]
        for (idx, v) in customButtons {
            cbJson[String(idx)] = v
        }
        json["custom_buttons"] = cbJson
        if json["extra_args"] == nil { json["extra_args"] = [String]() }
        let data = try JSONSerialization.data(withJSONObject: json, options: [.prettyPrinted, .sortedKeys])
        try data.write(to: configURL)
    }

    func resetLayout() {
        buttonScale = 1.0
        buttonOffsetX = 0.0
        buttonOffsetY = 0.0
        buttonOpacity = 0.22
        stickOffsetX = 0.0
        stickOffsetY = 0.0
        customButtons.removeAll()
        muguet_reset_button_layout()
        muguet_apply_button_layout()
    }

    func applyCustomLayout() {
        muguet_reset_button_layout()
        for (idx, v) in customButtons {
            if v.count >= 3 {
                muguet_set_button_layout(UInt32(idx), v[0], v[1], v[2])
            }
        }
        muguet_apply_button_layout()
    }
}

@_silgen_name("muguet_import")
func muguet_import(_ zip: UnsafePointer<CChar>, _ progress: @convention(c) (UInt64, UInt64) -> Void) -> Bool
@_silgen_name("muguet_import_error")
func muguet_import_error() -> UnsafePointer<CChar>?
@_silgen_name("muguet_game_ready")
func muguet_game_ready() -> Bool
@_silgen_name("muguet_has_game_code")
func muguet_has_game_code() -> Bool
@_silgen_name("muguet_reload_settings")
func muguet_reload_settings()
@_silgen_name("muguet_apply_cheat")
func muguet_apply_cheat(_ code: UnsafePointer<CChar>)
@_silgen_name("muguet_is_multiplayer")
func muguet_is_multiplayer() -> Bool
@_silgen_name("muguet_toggle_first_person")
func muguet_toggle_first_person()
@_silgen_name("muguet_set_button_layout")
func muguet_set_button_layout(_ idx: UInt32, _ dx: Double, _ dy: Double, _ scale: Double)
@_silgen_name("muguet_reset_button_layout")
func muguet_reset_button_layout()
@_silgen_name("muguet_apply_button_layout")
func muguet_apply_button_layout()
@_silgen_name("muguet_reset_game_settings")
func muguet_reset_game_settings() -> Bool
@_silgen_name("muguet_apply_low_ram_preset")
func muguet_apply_low_ram_preset() -> Bool

final class Importer: ObservableObject {
    static let shared = Importer()
    @Published var ready = muguet_game_ready()
    @Published var progress: Double?
    @Published var error: String?
    private var lastProgressTime = 0.0

    func run(_ url: URL) {
        error = nil
        progress = 0
        DispatchQueue.global(qos: .userInitiated).async {
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            // File providers must finish materializing the selected ZIP before
            // Rust seeks to its central directory at the end of the archive.
            var coordinationError: NSError?
            var ok = false
            NSFileCoordinator(filePresenter: nil).coordinate(readingItemAt: url, options: [], error: &coordinationError) { localURL in
                ok = localURL.path.withCString { muguet_import($0) { done, total in
                    let now = ProcessInfo.processInfo.systemUptime
                    guard done == total || now - Importer.shared.lastProgressTime >= 0.05 else { return }
                    Importer.shared.lastProgressTime = now
                    let p = total > 0 ? Double(done) / Double(total) : 0
                    DispatchQueue.main.async { Importer.shared.progress = p }
                } }
            }
            let message = ok ? nil : coordinationError?.localizedDescription
                ?? muguet_import_error().map { String(cString: $0) } ?? "unknown error"
            DispatchQueue.main.async {
                self.progress = nil
                self.ready = muguet_game_ready()
                if let message { self.error = "Import failed: \(message)" }
            }
        }
    }
}

struct CheatItem: Identifiable {
    let id = UUID()
    let code: String
    let name: String
    let desc: String
    let category: String
}

let CHEAT_LIST: [CheatItem] = [
    CheatItem(code: "PAINKILLER", name: "Invincibility (5 min)", desc: "Take no damage for 5 minutes", category: "Player"),
    CheatItem(code: "TURTLE", name: "Max Health & Armor", desc: "Restore 100% health, armor, and repair vehicle", category: "Player"),
    CheatItem(code: "TOOLUP", name: "All Weapons", desc: "Receive all weapons and full ammo", category: "Player"),
    CheatItem(code: "LAWYERUP", name: "Clear Wanted Level", desc: "Lower wanted level to 0 stars", category: "Player"),
    CheatItem(code: "FUGITIVE", name: "Raise Wanted Level", desc: "Increase wanted level by 1 star", category: "Player"),
    CheatItem(code: "POWERUP", name: "Recharge Ability", desc: "Refill special ability bar", category: "Player"),
    CheatItem(code: "CATCHME", name: "Fast Run", desc: "Increase sprint speed to maximum", category: "Player"),
    CheatItem(code: "GOTGILLS", name: "Fast Swim", desc: "Increase swimming speed", category: "Player"),
    CheatItem(code: "HOPTOIT", name: "Super Jump", desc: "Jump much higher than normal", category: "Player"),
    CheatItem(code: "SKYDIVE", name: "Give Parachute", desc: "Equip a parachute for skydiving", category: "Player"),
    CheatItem(code: "LIQUOR", name: "Drunk Mode", desc: "Toggle stumbling drunk effect", category: "Player"),

    CheatItem(code: "BUZZOFF", name: "Spawn Buzzard", desc: "Attack helicopter with guns & missiles", category: "Vehicles"),
    CheatItem(code: "COMET", name: "Spawn Comet", desc: "Fast 2-door sports car", category: "Vehicles"),
    CheatItem(code: "RAPIDGT", name: "Spawn Rapid GT", desc: "High-end sports coupe", category: "Vehicles"),
    CheatItem(code: "ROCKET", name: "Spawn PCJ-600", desc: "High-speed sport motorcycle", category: "Vehicles"),
    CheatItem(code: "OFFROAD", name: "Spawn Sanchez", desc: "Off-road dirt bike", category: "Vehicles"),
    CheatItem(code: "BANDIT", name: "Spawn BMX", desc: "Stunt bicycle", category: "Vehicles"),
    CheatItem(code: "BARNSTORM", name: "Spawn Stunt Plane", desc: "Propeller stunt aircraft", category: "Vehicles"),
    CheatItem(code: "VINEWOOD", name: "Spawn Stretch Limo", desc: "Long luxury limousine", category: "Vehicles"),
    CheatItem(code: "TRASHED", name: "Spawn Trashmaster", desc: "Heavy garbage truck", category: "Vehicles"),
    CheatItem(code: "DEATHCAR", name: "Spawn Duke O'Death", desc: "Armored muscle car", category: "Vehicles"),
    CheatItem(code: "BUBBLES", name: "Spawn Kraken Sub", desc: "Compact research submarine", category: "Vehicles"),
    CheatItem(code: "FLYSPRAY", name: "Spawn Duster", desc: "Classic biplane crop duster", category: "Vehicles"),

    CheatItem(code: "HOTHANDS", name: "Explosive Melee", desc: "Melee punches cause explosions", category: "Combat"),
    CheatItem(code: "INCENDIARY", name: "Flaming Bullets", desc: "Bullets ignite targets on impact", category: "Combat"),
    CheatItem(code: "HIGHEX", name: "Explosive Bullets", desc: "Every shot creates an explosion", category: "Combat"),
    CheatItem(code: "DEADEYE", name: "Slow Motion Aim", desc: "Slow down time while aiming", category: "Combat"),

    CheatItem(code: "SKYFALL", name: "Skyfall", desc: "Drop player from high in the sky", category: "World"),
    CheatItem(code: "SLOWMO", name: "Slow Motion", desc: "Cinematic slow-motion gameplay", category: "World"),
    CheatItem(code: "FLOATER", name: "Moon Gravity", desc: "Low gravity for vehicles and peds", category: "World"),
    CheatItem(code: "MAKEITRAIN", name: "Change Weather", desc: "Cycle sun, rain, and storm weather", category: "World"),
    CheatItem(code: "SNOW", name: "Snow Weather", desc: "Toggle snow across the map", category: "World")
]

struct CheatMenuView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var customCode = ""
    @State private var toastMessage: String?
    let onApply: (String) -> Void

    var body: some View {
        NavigationView {
            List {
                Section(header: Text("Enter Custom Code")) {
                    HStack {
                        TextField("Enter cheat code (e.g. PAINKILLER)", text: $customCode)
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                        Button("Apply") {
                            let c = customCode.trimmingCharacters(in: .whitespaces).uppercased()
                            guard !c.isEmpty else { return }
                            apply(c)
                        }
                        .buttonStyle(.borderedProminent)
                    }
                }

                ForEach(["Player", "Vehicles", "Combat", "World"], id: \.self) { cat in
                    Section(header: Text(cat)) {
                        ForEach(CHEAT_LIST.filter { $0.category == cat }) { item in
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    HStack {
                                        Text(item.name).fontWeight(.semibold)
                                        Text("(\(item.code))").font(.caption.monospaced()).foregroundStyle(.secondary)
                                    }
                                    Text(item.desc).font(.caption2).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button(action: { apply(item.code) }) {
                                    Text("Activate").font(.caption.weight(.bold)).padding(.horizontal, 10).padding(.vertical, 4)
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(ObsidianPalette.cyan)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Cheat Codes")
            .navigationBarTitleDisplayMode(.inline)
            .modifier(HiddenScrollContentBackground())
            .listRowBackground(ObsidianPalette.panel.opacity(0.92))
            .background(ObsidianPalette.background.ignoresSafeArea())
            .tint(ObsidianPalette.cyan)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .overlay(alignment: .bottom) {
                if let msg = toastMessage {
                    Text(msg)
                        .font(.callout.bold())
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(.ultraThinMaterial)
                        .clipShape(Capsule())
                        .shadow(radius: 5)
                        .padding(.bottom, 20)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }

    private func apply(_ code: String) {
        onApply(code)
        withAnimation { toastMessage = "Sent cheat code: \(code)" }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            dismiss()
        }
    }
}

struct HUDButtonDef: Identifiable {
    let id: Int
    let name: String
    let label: String
    let anchorType: AnchorType
    let baseOffset: CGPoint
    let baseRadius: CGFloat
}

enum AnchorType {
    case topLeft
    case topRight
    case bottomRight
    case stick
}

let HUD_BUTTON_DEFS: [HUDButtonDef] = [
    HUDButtonDef(id: 0, name: "FIRE (Shoot / Accelerate)", label: "FIRE", anchorType: .bottomRight, baseOffset: CGPoint(x: 62, y: 68), baseRadius: 44),
    HUDButtonDef(id: 1, name: "AIM (Aim / Brake)", label: "AIM", anchorType: .bottomRight, baseOffset: CGPoint(x: 158, y: 46), baseRadius: 31),
    HUDButtonDef(id: 2, name: "JUMP (Jump / Handbrake)", label: "JUMP", anchorType: .bottomRight, baseOffset: CGPoint(x: 58, y: 168), baseRadius: 28),
    HUDButtonDef(id: 3, name: "ENTER (Enter/Exit Vehicle)", label: "ENTER", anchorType: .bottomRight, baseOffset: CGPoint(x: 140, y: 132), baseRadius: 26),
    HUDButtonDef(id: 4, name: "RELOAD (Reload / Horn)", label: "RELOAD", anchorType: .bottomRight, baseOffset: CGPoint(x: 222, y: 98), baseRadius: 24),
    HUDButtonDef(id: 5, name: "WEAPON (Weapon Wheel)", label: "WEAPON", anchorType: .topRight, baseOffset: CGPoint(x: 30, y: 30), baseRadius: 22),
    HUDButtonDef(id: 6, name: "COVER (Cover / Radio)", label: "COVER", anchorType: .topRight, baseOffset: CGPoint(x: 84, y: 30), baseRadius: 22),
    HUDButtonDef(id: 7, name: "CROUCH (Crouch / Look Back)", label: "CROUCH", anchorType: .topRight, baseOffset: CGPoint(x: 138, y: 30), baseRadius: 22),
    HUDButtonDef(id: 8, name: "CAM (Camera Angle)", label: "CAM", anchorType: .topRight, baseOffset: CGPoint(x: 192, y: 30), baseRadius: 22),
    HUDButtonDef(id: 9, name: "MENU (Apex OS Menu)", label: "MENU", anchorType: .topRight, baseOffset: CGPoint(x: 246, y: 30), baseRadius: 22),
    HUDButtonDef(id: 10, name: "PAUSE (Pause Menu)", label: "PAUSE", anchorType: .topLeft, baseOffset: CGPoint(x: 30, y: 30), baseRadius: 22),
    HUDButtonDef(id: 11, name: "PHONE (Mobile Phone)", label: "PHONE", anchorType: .topLeft, baseOffset: CGPoint(x: 84, y: 30), baseRadius: 22),
    HUDButtonDef(id: 12, name: "MENU KEYS (Arrow Keys)", label: "MENU\nKEYS", anchorType: .topLeft, baseOffset: CGPoint(x: 138, y: 30), baseRadius: 22),
    HUDButtonDef(id: 13, name: "SWITCH (Switch Character)", label: "SWITCH", anchorType: .topLeft, baseOffset: CGPoint(x: 192, y: 30), baseRadius: 22),
    HUDButtonDef(id: 14, name: "1ST POV (First-Person View)", label: "1ST\nPOV", anchorType: .topLeft, baseOffset: CGPoint(x: 246, y: 30), baseRadius: 22),
    HUDButtonDef(id: 15, name: "FIRE Alt (Left Fire)", label: "FIRE", anchorType: .topLeft, baseOffset: CGPoint(x: 45, y: 112), baseRadius: 29),
    HUDButtonDef(id: 16, name: "JOYSTICK (Movement Stick)", label: "", anchorType: .stick, baseOffset: CGPoint(x: 0, y: 0), baseRadius: 58)
]

struct HUDEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var settings: Settings
    @State private var selectedId: Int = 0
    @State private var offsets: [Int: CGSize] = [:]
    @State private var scales: [Int: Double] = [:]
    @State private var draggingId: Int? = nil
    @State private var dragTranslation: CGSize = .zero
    @State private var toastMessage: String?
    @State private var isCollapsed: Bool = false
    @State private var manualDockTop: Bool? = nil

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.black.ignoresSafeArea()
                    .overlay(ObsidianPalette.background.opacity(0.8))

                // Subtle grid background
                Path { path in
                    let step: CGFloat = 40
                    for x in stride(from: 0, through: geo.size.width, by: step) {
                        path.move(to: CGPoint(x: x, y: 0))
                        path.addLine(to: CGPoint(x: x, y: geo.size.height))
                    }
                    for y in stride(from: 0, through: geo.size.height, by: step) {
                        path.move(to: CGPoint(x: 0, y: y))
                        path.addLine(to: CGPoint(x: geo.size.width, y: y))
                    }
                }
                .stroke(Color.white.opacity(0.04), lineWidth: 1)
                .ignoresSafeArea()

                // Screen center crosshair
                Path { path in
                    let cx = geo.size.width / 2
                    let cy = geo.size.height / 2
                    path.move(to: CGPoint(x: cx - 20, y: cy))
                    path.addLine(to: CGPoint(x: cx + 20, y: cy))
                    path.move(to: CGPoint(x: cx, y: cy - 20))
                    path.addLine(to: CGPoint(x: cx, y: cy + 20))
                }
                .stroke(Color.white.opacity(0.15), lineWidth: 1)

                // Render Buttons Canvas
                ForEach(HUD_BUTTON_DEFS) { def in
                    renderButton(def, in: geo)
                }

                // Floating Dynamic Toolbar (never obscures selected button)
                VStack(spacing: 6) {
                    if isCollapsed {
                        if shouldDockTop(in: geo) {
                            collapsedBar(geo: geo, isTop: true)
                        } else {
                            collapsedBar(geo: geo, isTop: false)
                        }
                    } else {
                        let isTop = shouldDockTop(in: geo)
                        if isTop {
                            editorToolbar(geo: geo, isTop: true)
                            selectedButtonControls
                        } else {
                            selectedButtonControls
                            editorToolbar(geo: geo, isTop: false)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                // Disable only the transparent background; disabling this parent
                // also disables its toolbar buttons and sliders.
                .background(Color.clear.allowsHitTesting(false))
                .frame(maxWidth: .infinity, maxHeight: .infinity,
                       alignment: shouldDockTop(in: geo) ? .top : .bottom)
                .animation(.easeInOut(duration: 0.25), value: isCollapsed)
                .animation(.easeInOut(duration: 0.25), value: manualDockTop)
                .animation(.easeInOut(duration: 0.25), value: selectedId)

                // Toast notification
                if let msg = toastMessage {
                    VStack {
                        Spacer()
                        Text(msg)
                            .font(.callout.bold())
                            .foregroundColor(.white)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(Color.black.opacity(0.85))
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(ObsidianPalette.cyan.opacity(0.75), lineWidth: 1))
                            .shadow(radius: 6)
                            .padding(.bottom, 24)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                    .allowsHitTesting(false)
                }
            }
            .coordinateSpace(name: "hudCanvas")
        }
        .onAppear(perform: loadLayout)
    }

    private func shouldDockTop(in geo: GeometryProxy) -> Bool {
        if let manual = manualDockTop { return manual }
        return false
    }

    private func editorToolbar(geo: GeometryProxy, isTop: Bool) -> some View {
        HStack(spacing: 10) {
            Button("Cancel") {
                dismiss()
            }
            .buttonStyle(.bordered)
            .tint(.secondary)

            Button(action: {
                let current = shouldDockTop(in: geo)
                manualDockTop = !current
            }) {
                HStack(spacing: 4) {
                    Image(systemName: isTop ? "arrow.down.to.line" : "arrow.up.to.line")
                    Text(isTop ? "Move Down" : "Move Up")
                }
                .font(.caption.bold())
            }
            .buttonStyle(.bordered)
            .tint(.cyan)

            Spacer()

            Text("HUD EDITOR")
                .font(.subheadline.bold())
                .foregroundColor(.white)

            Spacer()

            Button(action: {
                isCollapsed = true
            }) {
                HStack(spacing: 4) {
                    Image(systemName: "arrow.down.right.and.arrow.up.left")
                    Text("Collapse")
                }
                .font(.caption.bold())
            }
            .buttonStyle(.bordered)
            .tint(ObsidianPalette.amber)

            Button("Reset All") {
                for i in 0..<17 {
                    offsets[i] = .zero
                    scales[i] = 1.0
                }
                showToast("Reset all buttons to default")
            }
            .buttonStyle(.bordered)
            .tint(.red)

            Button("Save & Apply") {
                saveLayout()
                dismiss()
            }
            .buttonStyle(.borderedProminent)
            .tint(ObsidianPalette.amber)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .allowsHitTesting(true)
    }

    private func collapsedBar(geo: GeometryProxy, isTop: Bool) -> some View {
        HStack(spacing: 12) {
            Button("Cancel") { dismiss() }
                .buttonStyle(.bordered)
                .tint(.secondary)

            Spacer()

            Button(action: { isCollapsed = false }) {
                HStack(spacing: 6) {
                    Image(systemName: "slider.horizontal.3")
                    Text("Show HUD Editor Panel")
                }
                .font(.caption.bold())
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
            }
            .buttonStyle(.borderedProminent)
            .tint(ObsidianPalette.cyan)

            Spacer()

            Button("Save & Apply") {
                saveLayout()
                dismiss()
            }
            .buttonStyle(.borderedProminent)
            .tint(ObsidianPalette.amber)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(.ultraThinMaterial)
        .clipShape(Capsule())
        .shadow(radius: 6)
        .allowsHitTesting(true)
    }

    private var selectedButtonControls: some View {
        let currentDef = HUD_BUTTON_DEFS.first(where: { $0.id == selectedId }) ?? HUD_BUTTON_DEFS[0]
        let currentScale = scales[selectedId] ?? 1.0

        return HStack(spacing: 14) {
            // Button selector picker
            Menu {
                ForEach(HUD_BUTTON_DEFS) { def in
                    Button(def.name) {
                        selectedId = def.id
                    }
                }
            } label: {
                HStack(spacing: 4) {
                    Text(currentDef.name)
                        .font(.caption.bold())
                        .foregroundColor(.cyan)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption2)
                        .foregroundColor(.cyan)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.cyan.opacity(0.15))
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }

            Divider().frame(height: 20)

            // Scale slider & buttons
            HStack(spacing: 6) {
                Text("Size:")
                    .font(.caption)
                    .foregroundColor(.secondary)

                Button(action: { adjustScale(-0.05) }) {
                    Image(systemName: "minus.circle")
                        .font(.caption.bold())
                }

                Slider(value: Binding(
                    get: { scales[selectedId] ?? 1.0 },
                    set: { scales[selectedId] = (round($0 * 20) / 20) }
                ), in: 0.5...2.2, step: 0.05)
                .frame(width: 110)

                Button(action: { adjustScale(0.05) }) {
                    Image(systemName: "plus.circle")
                        .font(.caption.bold())
                }

                Text(String(format: "%.2f×", currentScale))
                    .font(.caption.monospacedDigit())
                    .frame(width: 42, alignment: .trailing)
            }

            Divider().frame(height: 20)

            // D-Pad nudge arrows
            HStack(spacing: 3) {
                Text("Move:")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Button(action: { nudge(dx: -4, dy: 0) }) {
                    Image(systemName: "arrow.left.square.fill")
                }
                Button(action: { nudge(dx: 0, dy: -4) }) {
                    Image(systemName: "arrow.up.square.fill")
                }
                Button(action: { nudge(dx: 0, dy: 4) }) {
                    Image(systemName: "arrow.down.square.fill")
                }
                Button(action: { nudge(dx: 4, dy: 0) }) {
                    Image(systemName: "arrow.right.square.fill")
                }
            }
            .font(.body)

            Divider().frame(height: 20)

            Button("Reset Button") {
                offsets[selectedId] = .zero
                scales[selectedId] = 1.0
                showToast("Reset \(currentDef.name)")
            }
            .font(.caption)
            .buttonStyle(.bordered)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .allowsHitTesting(true)
    }

    private func renderButton(_ def: HUDButtonDef, in geo: GeometryProxy) -> some View {
        let isSelected = (selectedId == def.id)
        let pos = buttonCenter(for: def, in: geo)
        let bScale = CGFloat(settings.buttonScale)
        let cScale = CGFloat(scales[def.id] ?? 1.0)
        let radius = def.baseRadius * bScale * cScale
        let diameter = radius * 2.0

        return ZStack {
            if def.id == 16 {
                Circle()
                    .stroke(isSelected ? Color.yellow : Color.white.opacity(0.35), lineWidth: isSelected ? 3 : 1.5)
                    .background(Circle().fill(Color.white.opacity(0.12)))
                    .frame(width: diameter, height: diameter)
                Circle()
                    .fill(isSelected ? Color.yellow.opacity(0.7) : Color.white.opacity(0.35))
                    .frame(width: diameter * (26.0 / 58.0), height: diameter * (26.0 / 58.0))
            } else {
                Circle()
                    .stroke(isSelected ? Color.yellow : Color.white.opacity(0.4), lineWidth: isSelected ? 3 : 1.5)
                    .background(Circle().fill(isSelected ? Color.white.opacity(0.45) : Color.white.opacity(settings.buttonOpacity)))
                    .frame(width: diameter, height: diameter)
                    .shadow(color: isSelected ? Color.yellow.opacity(0.8) : Color.black.opacity(0.3), radius: isSelected ? 6 : 2)

                Text(def.label)
                    .font(.system(size: max(8, min(16, radius * 0.42)), weight: .bold))
                    .foregroundColor(Color.white.opacity(0.95))
                    .multilineTextAlignment(.center)
            }
        }
        // Keep the hit region the size of the button, before positioning it.
        .frame(width: diameter, height: diameter)
        .contentShape(Circle().scale(1.3))
        .gesture(
            DragGesture(minimumDistance: 0, coordinateSpace: .named("hudCanvas"))
                .onChanged { value in
                    if selectedId != def.id {
                        selectedId = def.id
                    }
                    draggingId = def.id
                    dragTranslation = value.translation
                }
                .onEnded { value in
                    let base = offsets[def.id] ?? .zero
                    offsets[def.id] = CGSize(
                        width: base.width + value.translation.width,
                        height: base.height + value.translation.height
                    )
                    dragTranslation = .zero
                    draggingId = nil
                }
        )
        .position(x: pos.x, y: pos.y)
    }

    private func buttonCenter(for def: HUDButtonDef, in geo: GeometryProxy) -> CGPoint {
        let sw = geo.size.width
        let sh = geo.size.height

        let bScale = CGFloat(settings.buttonScale)
        let bOx = CGFloat(settings.buttonOffsetX)
        let bOy = CGFloat(settings.buttonOffsetY)

        let saved = offsets[def.id] ?? .zero
        let currentDrag = (draggingId == def.id) ? dragTranslation : .zero
        let cDx = saved.width + currentDrag.width
        let cDy = saved.height + currentDrag.height
        let cScale = CGFloat(scales[def.id] ?? 1.0)

        var x: CGFloat = 0
        var y: CGFloat = 0

        switch def.anchorType {
        case .bottomRight:
            x = sw - def.baseOffset.x * bScale - bOx + cDx
            y = sh - def.baseOffset.y * bScale - bOy + cDy
        case .topRight:
            x = sw - def.baseOffset.x * bScale + cDx
            y = def.baseOffset.y * bScale + cDy
        case .topLeft:
            x = def.baseOffset.x * bScale + cDx
            y = def.baseOffset.y * bScale + cDy
        case .stick:
            let sOx = CGFloat(settings.stickOffsetX)
            let sOy = CGFloat(settings.stickOffsetY)
            let stickRadius = 58.0 * bScale * cScale
            x = 40.0 + stickRadius + sOx + cDx
            y = sh - 30.0 - stickRadius - sOy + cDy
        }

        return CGPoint(x: x, y: y)
    }

    private func loadLayout() {
        for i in 0..<17 {
            if let arr = settings.customButtons[i], arr.count >= 3 {
                offsets[i] = CGSize(width: arr[0], height: arr[1])
                scales[i] = arr[2]
            } else {
                offsets[i] = .zero
                scales[i] = 1.0
            }
        }
    }

    private func saveLayout() {
        for i in 0..<17 {
            let off = offsets[i] ?? .zero
            let sc = scales[i] ?? 1.0
            if abs(off.width) < 0.5 && abs(off.height) < 0.5 && abs(sc - 1.0) < 0.01 {
                settings.customButtons.removeValue(forKey: i)
            } else {
                settings.customButtons[i] = [Double(off.width), Double(off.height), sc]
            }
        }
        do { try settings.save() } catch {}
        settings.applyCustomLayout()
    }

    private func adjustScale(_ delta: Double) {
        let current = scales[selectedId] ?? 1.0
        let next = max(0.5, min(2.2, (round((current + delta) * 20) / 20)))
        scales[selectedId] = next
    }

    private func nudge(dx: CGFloat, dy: CGFloat) {
        let current = offsets[selectedId] ?? .zero
        offsets[selectedId] = CGSize(width: current.width + dx, height: current.height + dy)
    }

    private func showToast(_ msg: String) {
        withAnimation { toastMessage = msg }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            withAnimation { toastMessage = nil }
        }
    }
}

struct LauncherView: View {
    @StateObject private var s = Settings()
    @ObservedObject private var importer = Importer.shared
    @State private var error: String?
    @State private var picking = false
    @State private var showingCheatSheet = false
    @State private var showingHUDEditor = false
    @State private var showingResetAlert = false
    @State private var resetAlertMessage = ""
    var isOverlay: Bool = false
    let play: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 16) {
                Text(isOverlay ? "GTAV RP / CONTROL" : "GTAV RP")
                    .font(.system(size: 30, weight: .black, design: .rounded))
                    .tracking(1.5)
                    .foregroundStyle(.white)
                Text("OBSIDIAN GAME SYSTEM  •  RP EDITION")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .tracking(1.1)
                    .foregroundStyle(ObsidianPalette.cyan)
                if !muguet_has_game_code() {
                    Text("This build has no game code: build it with ./make-ios.sh <game.zip>.")
                        .foregroundStyle(.red).font(.callout).multilineTextAlignment(.center)
                } else if !importer.ready || importer.progress != nil {
                    importView
                } else if isOverlay {
                    Button(action: resumeAndSave) {
                        Text("Resume").font(.title3.weight(.semibold)).frame(maxWidth: 220)
                    }
                    .controlSize(.large)
                    .buttonStyle(.borderedProminent)
                    .tint(ObsidianPalette.amber)

                    Button(action: { exit(0) }) {
                        Text("Exit App").font(.callout.weight(.medium)).frame(maxWidth: 220)
                    }
                    .controlSize(.regular)
                    .buttonStyle(.bordered)
                    .tint(.red)
                } else {
                    if let error { Text(error).foregroundStyle(.red).font(.callout).multilineTextAlignment(.center) }
                    playButton
                    Button("Import other game data…") { picking = true }.font(.caption)
                }
                Text("proudly made by c22dev").font(.caption).foregroundStyle(.secondary)
                Text("Rebuild: iOSVN").font(.caption).foregroundStyle(.secondary)
            }
            .padding(24)
            .frame(maxWidth: .infinity)
            .background(.ultraThinMaterial)
            .overlay(alignment: .trailing) { Rectangle().fill(ObsidianPalette.border).frame(width: 1) }
            Form {
                Section("Player Name") {
                    HStack {
                        Image(systemName: "person.crop.circle.fill")
                            .foregroundStyle(ObsidianPalette.cyan)
                        TextField("Enter player name...", text: $s.name)
                            .textInputAutocapitalization(.words)
                            .autocorrectionDisabled()
                    }
                    Text("This name is displayed above your character in multiplayer.")
                        .font(.caption).foregroundStyle(.secondary)
                }

                if !s.multiplayer {
                    Picker("Mode", selection: $s.mode) {
                        Text("Story Mode").tag(1)
                        Text("Sandbox (Free Roam)").tag(2)
                    }
                }

                Section("Graphics Presets & 120 FPS") {
                    HStack(spacing: 10) {
                        Button(action: {
                            s.apply120FpsBoost()
                            resetAlertMessage = "Activated 120 FPS Performance preset!"
                            showingResetAlert = true
                        }) {
                            HStack(spacing: 4) {
                                Image(systemName: "bolt.fill")
                                Text("120 FPS Performance").bold()
                            }
                            .font(.subheadline)
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(ObsidianPalette.cyan)
                        .controlSize(.regular)

                        Button(action: {
                            s.applyLowRamMode()
                            resetAlertMessage = "Activated Low-RAM Saver preset (~800 MB)!"
                            showingResetAlert = true
                        }) {
                            HStack(spacing: 4) {
                                Image(systemName: "leaf.fill")
                                Text("Low-RAM Saver").bold()
                            }
                            .font(.subheadline)
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .tint(ObsidianPalette.amber)
                        .controlSize(.regular)
                    }
                    .padding(.vertical, 2)

                    Picker("Frame Limit", selection: $s.fps) {
                        Text("30 fps (Battery Saver)").tag(30)
                        Text("60 fps (Default)").tag(60)
                        Text("120 fps (ProMotion Unlocked)").tag(120)
                    }

                    Picker("Resolution Scale", selection: $s.scale) {
                        Text("35% (Ultra Light)").tag(0.35)
                        Text("50% (Recommended for 120 FPS)").tag(0.5)
                        Text("65% (Balanced)").tag(0.65)
                        Text("75% (Sharp)").tag(0.75)
                        Text("100% (Native Resolution)").tag(1.0)
                    }

                    Picker("Texture Quality", selection: $s.textures) {
                        Text("Normal / Low (Saves RAM)").tag(0)
                        Text("Cao").tag(1)
                        Text("Very High").tag(2)
                    }

                    Toggle("ProMotion 120Hz V-Sync (CADisplayLink)", isOn: $s.promotionSync)
                    Text("Synchronizes frame pacing with 60Hz/120Hz displays to reduce stutter.")
                        .font(.caption).foregroundStyle(.secondary)

                    Toggle("Deep Optimization (60-120 FPS Boost)", isOn: $s.deepOptimization)
                    Text("Automatically limits shadows, grass, and anti-aliasing in settings.xml to sustain higher FPS.")
                        .font(.caption).foregroundStyle(.secondary)

                    Button(action: {
                        resetGraphicsSettings()
                        s.scale = 0.5
                        s.textures = 0
                        s.fps = 120
                        s.shadowQuality = 1
                        s.shadowDistance = 1.0
                        s.reflectionQuality = 1
                        s.grassQuality = 0
                        s.waterQuality = 0
                        s.particleQuality = 0
                        s.postFx = 0
                        s.anisotropicFiltering = 0
                        s.fxaa = true
                        s.cityDensity = 0.5
                        s.pedDensity = 0.5
                        s.distanceScaling = 0.0
                        s.deepOptimization = true
                        s.promotionSync = true
                        try? s.save()
                        muguet_reload_settings()
                        resetAlertMessage = "Restored safe default graphics settings (Shader High, MSAA Off, Shadows Normal, 120 FPS). Black screen caused by high settings has been cleared."
                        showingResetAlert = true
                    }) {
                        Label("Reset Safe Graphics (Fix Black Screen)", systemImage: "arrow.counterclockwise.circle.fill")
                            .font(.subheadline.bold())
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .tint(.red)
                }

                Section("In-Game Graphics") {
                    Text("Configure in-game graphics options directly.")
                        .font(.caption).foregroundStyle(.secondary)

                    Picker("Shadow Quality", selection: $s.shadowQuality) {
                        Text("Normal (Fastest)").tag(1)
                        Text("Cao").tag(2)
                        Text("Very High").tag(3)
                    }

                    Picker("Shadow Distance", selection: $s.shadowDistance) {
                        Text("Short (0.5x - Saves RAM)").tag(0.5)
                        Text("Standard (1.0x)").tag(1.0)
                        Text("Xa (1.5×)").tag(1.5)
                    }

                    Picker("Reflection Quality", selection: $s.reflectionQuality) {
                        Text("Normal").tag(1)
                        Text("Cao").tag(2)
                        Text("Very High").tag(3)
                    }

                    Picker("Grass Quality", selection: $s.grassQuality) {
                        Text("Normal (Best FPS)").tag(0)
                        Text("Cao").tag(1)
                        Text("Very High").tag(2)
                    }

                    Picker("Water Quality", selection: $s.waterQuality) {
                        Text("Normal").tag(0)
                        Text("Cao").tag(1)
                        Text("Very High").tag(2)
                    }

                    Picker("Particle Quality", selection: $s.particleQuality) {
                        Text("Normal").tag(0)
                        Text("Cao").tag(1)
                        Text("Very High").tag(2)
                    }

                    Picker("Post FX", selection: $s.postFx) {
                        Text("Normal (Best FPS)").tag(0)
                        Text("High (Bloom & Light Shafts)").tag(1)
                        Text("Very High").tag(2)
                    }

                    Picker("Anisotropic Filtering", selection: $s.anisotropicFiltering) {
                        Text("Off (x0)").tag(0)
                        Text("x4").tag(4)
                        Text("x8").tag(8)
                        Text("x16 (Crisp Roads)").tag(16)
                    }

                    Toggle("Anti-Aliasing (FXAA)", isOn: $s.fxaa)

                    Picker("Traffic Density", selection: $s.cityDensity) {
                        Text("Low (0% - Fastest)").tag(0.0)
                        Text("Medium (50%)").tag(0.5)
                        Text("High (100% - PC)").tag(1.0)
                    }

                    Picker("Pedestrian Density", selection: $s.pedDensity) {
                        Text("Low (0% - Saves RAM)").tag(0.0)
                        Text("Medium (50%)").tag(0.5)
                        Text("High (100%)").tag(1.0)
                    }

                    Picker("LOD Distance Scale", selection: $s.distanceScaling) {
                        Text("Low RAM (-0.5)").tag(-0.5)
                        Text("Standard (0.0)").tag(0.0)
                        Text("Far (+0.5)").tag(0.5)
                    }
                }

                Section("Touch Controls") {
                    Button(action: { showingHUDEditor = true }) {
                        Label("Customize Button Layout (HUD Editor)", systemImage: "hand.draw.fill")
                            .font(.subheadline.bold())
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(ObsidianPalette.cyan)

                    Button("Reset Button Layout") {
                        s.resetLayout()
                    }
                    .font(.caption)
                    .foregroundStyle(.orange)
                }

                HStack {
                    Text("Look sensitivity")
                    Slider(value: $s.touch, in: 0.25...6.0, step: 0.25)
                    Text(String(format: "%.2f×", s.touch)).monospacedDigit().frame(width: 55, alignment: .trailing)
                }
                Section("Aiming") {
                    Picker("Aim button", selection: $s.aimMode) {
                        Text("Tap to toggle").tag("toggle")
                        Text("Hold to aim").tag("hold")
                    }
                    Toggle("Aim while firing", isOn: $s.fireAim)
                    HStack {
                        Text("Aim sensitivity")
                        Slider(value: $s.aimSensitivity, in: 0.1...3.0, step: 0.1)
                        Text(String(format: "%.2f×", s.aimSensitivity)).monospacedDigit().frame(width: 55, alignment: .trailing)
                    }
                    Text("Drag on the right FIRE button to adjust aim while shooting. The left FIRE button frees your right thumb to aim.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Toggle("Mute audio", isOn: $s.mute)

                Section("Multiplayer") {
                    Toggle("Enable Multiplayer", isOn: $s.multiplayer)
                    if s.multiplayer {
                        Picker("Room Mode", selection: $s.roomMode) {
                            Text("Create Room").tag("create")
                            Text("Join Room").tag("join")
                            Text("Public Lobby").tag("public")
                            Text("LAN Host").tag("lan")
                        }
                        .pickerStyle(.segmented)

                        if s.roomMode == "create" {
                            VStack(alignment: .leading, spacing: 12) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("1. Game Mode:").font(.subheadline.bold())
                                    Picker("Mode", selection: $s.mode) {
                                        Text("Story Mode").tag(1)
                                        Text("Sandbox (Free Roam)").tag(2)
                                    }
                                    .pickerStyle(.segmented)
                                }

                                VStack(alignment: .leading, spacing: 4) {
                                    Text("2. Damage Rules (PvP):").font(.subheadline.bold())
                                    Picker("PvP", selection: $s.pvp) {
                                        Text("Peaceful (Co-op)").tag(false)
                                        Text("PvP Enabled").tag(true)
                                    }
                                    .pickerStyle(.segmented)
                                    Text(s.pvp ? "PvP On: Players can damage each other." : "Peaceful: No friendly fire between players.")
                                        .font(.caption2).foregroundStyle(.secondary)
                                }

                                VStack(alignment: .leading, spacing: 4) {
                                    Text("3. Max Players:").font(.subheadline.bold())
                                    Picker("Player Limit", selection: $s.maxPlayers) {
                                        Text("32 Players").tag(32)
                                        Text("64 Players").tag(64)
                                    }
                                    .pickerStyle(.segmented)
                                    Text("Supports up to \(s.maxPlayers) players online at once.")
                                        .font(.caption2).foregroundStyle(.secondary)
                                }

                                VStack(alignment: .leading, spacing: 4) {
                                    Text("4. Room Code:").font(.subheadline.bold())
                                    HStack(spacing: 8) {
                                        Text(s.formattedCreateCode)
                                            .font(.title2.monospaced().bold())
                                            .foregroundStyle(.green)
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 6)
                                            .background(Color.green.opacity(0.15))
                                            .clipShape(RoundedRectangle(cornerRadius: 8))
                                            .fixedSize(horizontal: true, vertical: false)
                                            .layoutPriority(2)

                                        Spacer(minLength: 4)

                                        Button(action: {
                                            s.roomDigits = String(Int.random(in: 1000...9999))
                                        }) {
                                            Image(systemName: "arrow.clockwise")
                                                .font(.caption.bold())
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 7)
                                        }
                                        .buttonStyle(.bordered)
                                        .help("Regenerate Code")

                                        Button(action: {
                                            UIPasteboard.general.string = s.formattedCreateCode
                                        }) {
                                            HStack(spacing: 4) {
                                                Image(systemName: "doc.on.doc")
                                                Text("Copy")
                                            }
                                            .font(.caption.bold())
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 7)
                                        }
                                        .buttonStyle(.borderedProminent)
                                        .fixedSize()
                                    }
                                }

                                HStack {
                                    Image(systemName: "lock.fill").foregroundStyle(.secondary)
                                    TextField("Room password (optional)", text: $s.roomPass)
                                        .textInputAutocapitalization(.never)
                                        .autocorrectionDisabled()
                                }

                                HStack(spacing: 8) {
                                    Label(s.mode == 1 ? "Story Mode" : "Sandbox", systemImage: "gamecontroller")
                                        .font(.caption.bold())
                                        .foregroundStyle(s.mode == 1 ? .orange : .cyan)
                                    Text("•")
                                    Label(s.pvp ? "PvP On" : "Peaceful Co-op", systemImage: s.pvp ? "burst.fill" : "shield.fill")
                                        .font(.caption.bold())
                                        .foregroundStyle(s.pvp ? .red : .green)
                                    Text("•")
                                    Label(s.roomPass.isEmpty ? "Open Room" : "Password", systemImage: s.roomPass.isEmpty ? "lock.open" : "lock")
                                        .font(.caption.bold())
                                        .foregroundStyle(.secondary)
                                }
                                .padding(8)
                                .background(Color.secondary.opacity(0.1))
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                        } else if s.roomMode == "join" {
                            VStack(alignment: .leading, spacing: 12) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Enter Room Code:").font(.subheadline.bold())
                                    TextField("e.g. SP-8621 or BX-5520", text: $s.joinCode)
                                        .font(.title3.monospaced().bold())
                                        .textInputAutocapitalization(.characters)
                                        .autocorrectionDisabled()
                                        .onChange(of: s.joinCode) { val in
                                            s.parseJoinCode(val)
                                        }
                                }

                                let clean = s.joinCode.trimmingCharacters(in: .whitespaces).uppercased()
                                if !clean.isEmpty {
                                    HStack(spacing: 8) {
                                        Label(s.mode == 1 ? "Story Mode" : "Sandbox", systemImage: "gamecontroller")
                                            .font(.caption.bold())
                                            .foregroundStyle(s.mode == 1 ? .orange : .cyan)
                                        Text("•")
                                        Label(s.pvp ? "PvP On" : "Peaceful Co-op", systemImage: s.pvp ? "burst.fill" : "shield.fill")
                                            .font(.caption.bold())
                                            .foregroundStyle(s.pvp ? .red : .green)
                                        Spacer()
                                        Text("Auto-synced")
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                    .padding(8)
                                    .background(Color.green.opacity(0.12))
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                                } else {
                                    Text("Game mode (Story / Sandbox) and PvP rules sync automatically from the host.")
                                        .font(.caption2).foregroundStyle(.secondary)
                                }

                                HStack {
                                    Image(systemName: "lock.fill").foregroundStyle(.secondary)
                                    TextField("Room password (if required)", text: $s.roomPass)
                                        .textInputAutocapitalization(.never)
                                        .autocorrectionDisabled()
                                }

                                Text("Note: PvP rules and game mode are controlled by the room host.")
                                    .font(.caption2).foregroundStyle(.orange)
                            }
                        } else if s.roomMode == "public" {
                            VStack(alignment: .leading, spacing: 10) {
                                Picker("Public Region", selection: $s.mode) {
                                    Text("Story Mode Public").tag(1)
                                    Text("Sandbox Public").tag(2)
                                }
                                .pickerStyle(.segmented)

                                HStack {
                                    Image(systemName: "globe.americas.fill").foregroundStyle(.green)
                                    Text("Public Lobby (32 / 64 players per room)")
                                        .fontWeight(.medium)
                                }
                                Text("Automatically connects to the public lobby. Peaceful mode is enabled by default.")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        } else {
                            VStack(alignment: .leading, spacing: 8) {
                                Picker("LAN Mode", selection: $s.mode) {
                                    Text("Story Mode").tag(1)
                                    Text("Sandbox").tag(2)
                                }
                                .pickerStyle(.segmented)
                                Text("Host over Wi-Fi (up to \(s.maxPlayers) players): Connect via \(localIPs().joined(separator: " or "))")
                                    .font(.callout).textSelection(.enabled)
                            }
                        }

                        DisclosureGroup("Server (Advanced)") {
                            HStack {
                                Text("Server IP:")
                                TextField("18.143.103.253", text: $s.server)
                                    .keyboardType(.numbersAndPunctuation)
                                    .autocorrectionDisabled()
                                    .textInputAutocapitalization(.never)
                            }
                            HStack {
                                Circle().fill(Color.green).frame(width: 8, height: 8)
                                Text("Public Singapore Server (32 / 64 players)")
                                    .font(.caption2).foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                if !s.multiplayer {
                    Section("Cheat Codes (Offline Only)") {
                        Button(action: { showingCheatSheet = true }) {
                            Label("Open Cheat Menu", systemImage: "wand.and.stars")
                        }
                        Text("Browse and activate cheat codes in offline Story Mode. Cheats are automatically disabled online.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }

                Section("Save Data") {
                    Button("Share / Backup saves") { shareSaves() }
                    Text("In game: save via Phone > Quick Save, or Pause > Game > Save Game. Saves are stored in the GTA V Files folder > saves.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Section("Diagnostics") {
                    Button("Share startup / memory logs") { shareDiagnostics() }
                    Text("After a crash, reopen Apex OS and share the previous log. Logs contain connection addresses and runtime errors, not game files.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity)
            .modifier(HiddenScrollContentBackground())
            .listRowBackground(ObsidianPalette.panel.opacity(0.92))
            .background(ObsidianPalette.background)
        }
        .background(ObsidianPalette.background.ignoresSafeArea())
        .tint(ObsidianPalette.cyan)
        .preferredColorScheme(.dark)
        .fileImporter(isPresented: $picking, allowedContentTypes: [.zip]) { result in
            if case .success(let url) = result { importer.run(url) }
        }
        .sheet(isPresented: $showingCheatSheet) {
            CheatMenuView(onApply: { code in
                code.withCString { muguet_apply_cheat($0) }
            })
        }
        .fullScreenCover(isPresented: $showingHUDEditor) {
            HUDEditorView(settings: s)
        }
        .alert("Graphics Notice", isPresented: $showingResetAlert) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(resetAlertMessage)
        }
    }

    @ViewBuilder var importView: some View {
        VStack(spacing: 12) {
            if let p = importer.progress {
                ProgressView(value: p)
                Text("Importing… \(Int(p * 100)) %").font(.callout).monospacedDigit()
            } else {
                Button("Import game data .zip") { picking = true }
                    .controlSize(.large)
                    .buttonStyle(.borderedProminent)

                VStack(alignment: .leading, spacing: 5) {
                    Text("Quick Setup via Files App:")
                        .font(.caption.bold())
                        .foregroundStyle(.orange)
                    Text("1. Extract your game data .zip on a computer or in the Files app.\n2. Open Files > On My iPhone/iPad > GTAV RP.\n3. Create a lowercase 'game' folder.\n4. Copy the 'data' and 'b' folders inside 'game'.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Divider().padding(.vertical, 2)
                    Text("Storage note: Installed game data requires ~21 GB. Extracting on-device requires ~42 GB free temporarily (21 GB zip + 21 GB extracted). Extracting on a computer first uses only ~21 GB on-device.")
                        .font(.caption2)
                        .foregroundStyle(.yellow)
                }
                .padding(10)
                .background(Color.secondary.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            if let e = importer.error { Text(e).foregroundStyle(.red).font(.callout).multilineTextAlignment(.center) }
        }
    }

    @ViewBuilder var playButton: some View {
        let button = Button(action: start) {
            Text("Play").font(.title3.weight(.semibold)).frame(maxWidth: 220)
        }
        .controlSize(.large)
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            button.buttonStyle(.glassProminent)
        } else {
            button.buttonStyle(.borderedProminent)
        }
        #else
        button.buttonStyle(.borderedProminent)
        #endif
    }

    func resumeAndSave() {
        do { try s.save() } catch {}
        s.applyCustomLayout()
        play()
        muguet_reload_settings()
    }

    func start() {
        if s.multiplayer && s.roomMode == "join" {
            let digits = s.joinCode.filter { $0.isNumber }
            if digits.isEmpty {
                error = "Enter a room code (e.g. SP-8621) to join."
                return
            }
        }
        if s.multiplayer && s.roomMode != "lan" && s.server.trimmingCharacters(in: .whitespaces).isEmpty {
            error = "Enter a server address to connect."
            return
        }
        if s.name.trimmingCharacters(in: .whitespaces).isEmpty {
            s.name = "Player" + String(Int.random(in: 100...999))
        }
        do { try s.save() } catch { self.error = "Could not save settings: \(error.localizedDescription)"; return }
        s.applyCustomLayout()
        play()
    }
}

@_cdecl("muguet_physical_memory")
public func muguetPhysicalMemory() -> UInt64 { ProcessInfo.processInfo.physicalMemory }

private final class RefreshHint: NSObject {
    static let shared = RefreshHint()
    var link: CADisplayLink?
    private let condition = NSCondition()
    private var vsyncCount: UInt64 = 0
    var lockedPacingEnabled: Bool = false

    @objc func tick(_ link: CADisplayLink) {
        guard lockedPacingEnabled else { return }
        condition.lock()
        vsyncCount &+= 1
        condition.broadcast()
        condition.unlock()
    }

    func set(_ requested: UInt32, lockedPacing: Bool = false) {
        self.lockedPacingEnabled = lockedPacing
        let screenMax = Float(UIScreen.main.maximumFramesPerSecond)
        let maximum = max(120.0, screenMax)
        let rate = requested == 0 ? maximum : min(maximum, Float(requested))
        if link == nil {
            link = CADisplayLink(target: self, selector: #selector(tick(_:)))
            link?.add(to: .main, forMode: .common)
        }
        if lockedPacing {
            link?.preferredFrameRateRange = CAFrameRateRange(minimum: rate, maximum: rate, preferred: rate)
        } else {
            link?.preferredFrameRateRange = CAFrameRateRange(minimum: min(30, rate), maximum: rate, preferred: rate)
        }
    }

    func waitVsync(timeoutMs: UInt32) -> Bool {
        guard lockedPacingEnabled else { return true }
        condition.lock()
        let current = vsyncCount
        let deadline = Date(timeIntervalSinceNow: Double(timeoutMs) / 1000.0)
        var signaled = false
        while vsyncCount == current {
            if !condition.wait(until: deadline) {
                break
            }
            signaled = true
        }
        condition.unlock()
        return signaled
    }
}

@_cdecl("muguet_set_refresh_rate")
public func muguetSetRefreshRate(_ fps: UInt32) {
    let settings = Settings()
    DispatchQueue.main.async { RefreshHint.shared.set(fps, lockedPacing: settings.promotionSync) }
}

@_cdecl("muguet_wait_vsync")
public func muguetWaitVsync(_ timeoutMs: UInt32) -> Bool {
    return RefreshHint.shared.waitVsync(timeoutMs: timeoutMs)
}

@_cdecl("muguet_open_menu")
public func muguetOpenMenu() {
    DispatchQueue.main.async {
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let window = scene.windows.first(where: { $0.isKeyWindow }),
              let root = window.rootViewController else { return }
        var presenter = root
        while let child = presenter.presentedViewController { presenter = child }

        let alert = UIAlertController(title: "Apex OS Menu", message: nil, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Resume", style: .cancel))

        alert.addAction(UIAlertAction(title: "Edit HUD Layout", style: .default, handler: { _ in
            let host = UIHostingController(rootView: HUDEditorView(settings: Settings()))
            host.modalPresentationStyle = .fullScreen
            presenter.present(host, animated: true)
        }))

        let isMp = muguet_is_multiplayer()
        if !isMp {
            alert.addAction(UIAlertAction(title: "Cheat Menu", style: .default, handler: { _ in
                let cheatHost = UIHostingController(rootView: CheatMenuView(onApply: { code in
                    code.withCString { muguet_apply_cheat($0) }
                }))
                cheatHost.modalPresentationStyle = .formSheet
                presenter.present(cheatHost, animated: true)
            }))
        }

        alert.addAction(UIAlertAction(title: "Settings", style: .default, handler: { _ in
            weak var sheet: UIViewController?
            let host = UIHostingController(rootView: LauncherView(isOverlay: true, play: {
                sheet?.dismiss(animated: true)
                muguet_reload_settings()
            }))
            sheet = host
            host.modalPresentationStyle = .fullScreen
            host.isModalInPresentation = true
            presenter.present(host, animated: true)
        }))

        alert.addAction(UIAlertAction(title: "Reset Safe Graphics (Fix Black Screen)", style: .destructive, handler: { _ in
            resetGraphicsSettings()
        }))

        alert.addAction(UIAlertAction(title: "Exit App", style: .destructive, handler: { _ in
            exit(0)
        }))

        presenter.present(alert, animated: true)
    }
}

func resetGraphicsSettings() {
    let folder = configURL.deletingLastPathComponent().appendingPathComponent("saves")
    let fm = FileManager.default
    if let enumerator = fm.enumerator(at: folder, includingPropertiesForKeys: nil) {
        for case let fileURL as URL in enumerator {
            if fileURL.lastPathComponent == "settings.xml" {
                try? fm.removeItem(at: fileURL)
            }
        }
    }
    _ = muguet_reset_game_settings()
    muguet_reload_settings()
}

func shareDiagnostics() {
    let folder = configURL.deletingLastPathComponent()
    let logs = ["apex-os-previous.log", "apex-os-runtime.log", "apex-os-crash.log"].map { folder.appendingPathComponent($0) }
        .filter { FileManager.default.fileExists(atPath: $0.path) }
    guard !logs.isEmpty,
          let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
          let window = scene.windows.first(where: { $0.isKeyWindow }),
          let root = window.rootViewController else { return }
    var presenter = root
    while let child = presenter.presentedViewController { presenter = child }
    let sheet = UIActivityViewController(activityItems: logs, applicationActivities: nil)
    if let popover = sheet.popoverPresentationController {
        popover.sourceView = presenter.view
        popover.sourceRect = CGRect(x: presenter.view.bounds.midX, y: presenter.view.bounds.midY, width: 1, height: 1)
    }
    presenter.present(sheet, animated: true)
}

func shareSaves() {
    let folder = configURL.deletingLastPathComponent().appendingPathComponent("saves")
    try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
          let window = scene.windows.first(where: { $0.isKeyWindow }),
          let root = window.rootViewController else { return }
    var presenter = root
    while let child = presenter.presentedViewController { presenter = child }
    let sheet = UIActivityViewController(activityItems: [folder], applicationActivities: nil)
    if let popover = sheet.popoverPresentationController {
        popover.sourceView = presenter.view
        popover.sourceRect = CGRect(x: presenter.view.bounds.midX, y: presenter.view.bounds.midY, width: 1, height: 1)
    }
    presenter.present(sheet, animated: true)
}

func localIPs() -> [String] {
    var out: [String] = []
    var ifs: UnsafeMutablePointer<ifaddrs>?
    guard getifaddrs(&ifs) == 0, let first = ifs else { return ["?"] }
    defer { freeifaddrs(ifs) }
    for p in sequence(first: first, next: { $0.pointee.ifa_next }) {
        guard let a = p.pointee.ifa_addr, a.pointee.sa_family == UInt8(AF_INET) else { continue }
        var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
        if getnameinfo(a, socklen_t(a.pointee.sa_len), &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST) == 0 {
            let ip = String(cString: host)
            if !ip.hasPrefix("127.") && !out.contains(ip) { out.append(ip) }
        }
    }
    return out.isEmpty ? ["?"] : out
}

@_cdecl("muguet_show_launcher")
public func muguetShowLauncher(_ viewController: UnsafeMutableRawPointer, _ done: @convention(c) () -> Void) {
    let parent = Unmanaged<UIViewController>.fromOpaque(viewController).takeUnretainedValue()
    weak var sheet: UIViewController?
    let host = UIHostingController(rootView: LauncherView(isOverlay: false, play: {
        if let sheet {
            sheet.dismiss(animated: true, completion: { done() })
        } else {
            done()
        }
    }))
    sheet = host
    host.modalPresentationStyle = .fullScreen
    host.isModalInPresentation = true
    parent.present(host, animated: false)
}
