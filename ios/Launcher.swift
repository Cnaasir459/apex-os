// APEX OS - Launcher.swift
// Based on Muguet by Constantin Clerc (c22dev), licensed under GPL-3.0.

import SwiftUI
import UIKit
import UniformTypeIdentifiers

// MARK: - Obsidian Game Console Theme

private enum ObsidianPalette {
    static let background = Color(red: 0.035, green: 0.043, blue: 0.059)
    static let surface = Color(red: 0.066, green: 0.082, blue: 0.110)
    static let surfaceRaised = Color(red: 0.094, green: 0.116, blue: 0.153)
    static let panel = surface
    static let border = Color.white.opacity(0.10)
    static let borderStrong = Color.white.opacity(0.18)
    static let cyan = Color(red: 0.20, green: 0.86, blue: 1.0)
    static let amber = Color(red: 1.0, green: 0.70, blue: 0.16)
    static let green = Color(red: 0.30, green: 0.86, blue: 0.56)
    static let red = Color(red: 1.0, green: 0.36, blue: 0.36)
    static let violet = Color(red: 0.70, green: 0.55, blue: 1.0)
    static let textSecondary = Color.white.opacity(0.64)
    static let textTertiary = Color.white.opacity(0.42)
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

private extension View {
    func obsidianCard(padding: CGFloat = 16, radius: CGFloat = 18, fill: Color = ObsidianPalette.surface) -> some View {
        self.padding(padding)
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(fill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(ObsidianPalette.border, lineWidth: 1)
            )
    }
}

private struct ConsoleBackground: View {
    var body: some View {
        ZStack {
            ObsidianPalette.background.ignoresSafeArea()
            RadialGradient(
                colors: [ObsidianPalette.cyan.opacity(0.11), Color.clear],
                center: .topLeading,
                startRadius: 0,
                endRadius: 520
            )
            .ignoresSafeArea()
            RadialGradient(
                colors: [ObsidianPalette.violet.opacity(0.08), Color.clear],
                center: .bottomTrailing,
                startRadius: 0,
                endRadius: 560
            )
            .ignoresSafeArea()
        }
    }
}

private struct StatusPill: View {
    let icon: String
    let text: String
    let tint: Color

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.caption.weight(.bold))
            Text(text)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(tint.opacity(0.12), in: Capsule())
        .overlay(Capsule().stroke(tint.opacity(0.28), lineWidth: 1))
    }
}

private struct ConsoleCardHeader: View {
    let icon: String
    let title: String
    var subtitle: String? = nil
    var tint: Color = ObsidianPalette.cyan

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(tint.opacity(0.14))
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(tint)
            }
            .frame(width: 38, height: 38)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.white)
                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(ObsidianPalette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
    }
}

private struct ConsoleToast: View {
    let message: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(ObsidianPalette.green)
            Text(message)
                .font(.callout.weight(.semibold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.leading)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().stroke(ObsidianPalette.cyan.opacity(0.55), lineWidth: 1))
        .shadow(color: .black.opacity(0.45), radius: 12, y: 5)
        .padding(.horizontal, 20)
    }
}

private struct ErrorBanner: View {
    let message: String

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(ObsidianPalette.red)
            Text(message)
                .font(.callout)
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(ObsidianPalette.red.opacity(0.14), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(ObsidianPalette.red.opacity(0.35), lineWidth: 1))
    }
}

private struct CollapsibleCard<Content: View>: View {
    let icon: String
    let title: String
    let subtitle: String
    var tint: Color = ObsidianPalette.cyan
    @Binding var expanded: Bool
    let content: Content

    init(icon: String, title: String, subtitle: String, tint: Color = ObsidianPalette.cyan, expanded: Binding<Bool>, @ViewBuilder content: () -> Content) {
        self.icon = icon
        self.title = title
        self.subtitle = subtitle
        self.tint = tint
        self._expanded = expanded
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Button(action: {
                withAnimation(.easeInOut(duration: 0.2)) { expanded.toggle() }
            }) {
                HStack(spacing: 12) {
                    ConsoleCardHeader(icon: icon, title: title, subtitle: subtitle, tint: tint)
                    Image(systemName: expanded ? "chevron.up.circle.fill" : "chevron.down.circle.fill")
                        .font(.title3)
                        .foregroundStyle(ObsidianPalette.textSecondary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if expanded {
                Divider().overlay(ObsidianPalette.border)
                content
            }
        }
        .obsidianCard()
    }
}

private struct ChoiceRow<SelectionValue: Hashable>: View {
    let title: String
    var caption: String? = nil
    let options: [(String, SelectionValue)]
    @Binding var selection: SelectionValue

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                Spacer(minLength: 8)
                Picker(title, selection: $selection) {
                    ForEach(Array(options.enumerated()), id: \.offset) { _, option in
                        Text(option.0).tag(option.1)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .tint(ObsidianPalette.cyan)
            }
            if let caption {
                Text(caption)
                    .font(.caption)
                    .foregroundStyle(ObsidianPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

private struct LabeledSlider: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    var caption: String? = nil
    var format: String = "%.2f×"

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                Spacer(minLength: 8)
                Text(String(format: format, value))
                    .font(.caption.monospacedDigit().weight(.semibold))
                    .foregroundStyle(ObsidianPalette.cyan)
                    .frame(minWidth: 52, alignment: .trailing)
            }
            Slider(value: $value, in: range, step: step)
                .tint(ObsidianPalette.cyan)
            if let caption {
                Text(caption)
                    .font(.caption)
                    .foregroundStyle(ObsidianPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

// MARK: - Paths and shared helpers

let documentsURL: URL = {
    FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
        ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
}()
let configURL = documentsURL.appendingPathComponent("config.json")
let saveProfilesURL = documentsURL.appendingPathComponent("saves/userdata/Documents/Rockstar Games/GTA V/Profiles", isDirectory: true)
let saveProfilesDisplayPath = "Documents/saves/userdata/Documents/Rockstar Games/GTA V/Profiles"

private func snapDouble(_ value: Double, allowed: [Double], fallback: Double) -> Double {
    allowed.min(by: { abs($0 - value) < abs($1 - value) }) ?? fallback
}

private func snapInt(_ value: Int, allowed: [Int], fallback: Int) -> Int {
    allowed.min(by: { abs($0 - value) < abs($1 - value) }) ?? fallback
}

// MARK: - Settings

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
    @Published var roomMode = "create"
    @Published var pvp = false
    @Published var promotionSync = false
    @Published var deepOptimization = false
    @Published var maxPlayers = 32

    // Granular in-game graphics options.
    @Published var shadowQuality = 1
    @Published var shadowDistance = 1.0
    @Published var reflectionQuality = 1
    @Published var grassQuality = 0
    @Published var waterQuality = 0
    @Published var particleQuality = 0
    @Published var postFx = 0
    @Published var anisotropicFiltering = 0
    @Published var fxaa = true
    @Published var cityDensity = 0.5
    @Published var pedDensity = 0.5
    @Published var distanceScaling = 0.0

    @Published var buttonScale = 1.0
    @Published var buttonOffsetX = 0.0
    @Published var buttonOffsetY = 0.0
    @Published var buttonOpacity = 0.22
    @Published var stickOffsetX = 0.0
    @Published var stickOffsetY = 0.0
    @Published var customButtons: [Int: [Double]] = [:]
    var extra: [String: Any] = [:]

    var normalizedJoinCode: String {
        joinCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
    }

    var isValidJoinCode: Bool {
        normalizedJoinCode.range(of: "^[SB][PX]-[0-9]{4}$", options: .regularExpression) != nil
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
        if let v = json["scale"] as? Double { scale = snapDouble(v, allowed: [0.35, 0.5, 0.65, 0.75, 1.0], fallback: 0.5) }
        if let v = json["fps_limit"] as? Int { fps = snapInt(v, allowed: [30, 60, 120], fallback: 60) }
        if let v = json["max_players"] as? Int { maxPlayers = snapInt(v, allowed: [16, 32, 64], fallback: 32) }
        if let v = json["texture_quality"] as? Int, (0...2).contains(v) { textures = v }
        if let v = json["touch_sensitivity"] as? Double { touch = max(0.1, min(10.0, v)) }
        if let v = json["aim_sensitivity"] as? Double { aimSensitivity = max(0.1, min(5.0, v)) }
        if let v = json["aim_mode"] as? String, ["toggle", "hold"].contains(v) { aimMode = v }
        if let v = json["fire_aim"] as? Bool { fireAim = v }
        if let v = json["mute"] as? Bool { mute = v }
        if let v = json["multiplayer"] as? Bool { multiplayer = v }
        if let v = json["promotion_sync"] as? Bool { promotionSync = v }
        if let v = json["deep_optimization"] as? Bool { deepOptimization = v }
        if let v = json["pvp"] as? Bool { pvp = v }
        if let v = json["room_mode"] as? String, ["create", "join", "public", "lan"].contains(v) { roomMode = v }
        if let v = json["server"] as? String, !v.trimmingCharacters(in: .whitespaces).isEmpty { server = v }
        if let v = json["join_code"] as? String { joinCode = v }
        if let v = json["room_pass"] as? String { roomPass = v }
        if let v = json["room_digits"] as? String {
            let digits = v.filter { $0.isNumber }
            if digits.count == 4 { roomDigits = digits }
        }
        if let v = json["shadow_quality"] as? Int, (1...3).contains(v) { shadowQuality = v }
        if let v = json["shadow_distance"] as? Double { shadowDistance = snapDouble(v, allowed: [0.5, 1.0, 1.5], fallback: 1.0) }
        if let v = json["reflection_quality"] as? Int, (1...3).contains(v) { reflectionQuality = v }
        if let v = json["grass_quality"] as? Int, (0...2).contains(v) { grassQuality = v }
        if let v = json["water_quality"] as? Int, (0...2).contains(v) { waterQuality = v }
        if let v = json["particle_quality"] as? Int, (0...2).contains(v) { particleQuality = v }
        if let v = json["postfx"] as? Int, (0...2).contains(v) { postFx = v }
        if let v = json["anisotropic_filtering"] as? Int { anisotropicFiltering = snapInt(v, allowed: [0, 4, 8, 16], fallback: 0) }
        if let v = json["fxaa"] as? Bool { fxaa = v }
        if let v = json["city_density"] as? Double { cityDensity = snapDouble(v, allowed: [0.0, 0.5, 1.0], fallback: 0.5) }
        if let v = json["ped_density"] as? Double { pedDensity = snapDouble(v, allowed: [0.0, 0.5, 1.0], fallback: 0.5) }
        if let v = json["distance_scaling"] as? Double { distanceScaling = snapDouble(v, allowed: [-0.5, 0.0, 0.5], fallback: 0.0) }
        if let v = json["button_scale"] as? Double { buttonScale = max(0.6, min(2.0, v)) }
        if let v = json["button_offset_x"] as? Double { buttonOffsetX = max(-150.0, min(150.0, v)) }
        if let v = json["button_offset_y"] as? Double { buttonOffsetY = max(-150.0, min(150.0, v)) }
        if let v = json["button_opacity"] as? Double { buttonOpacity = max(0.1, min(0.9, v)) }
        if let v = json["stick_offset_x"] as? Double { stickOffsetX = max(-100.0, min(150.0, v)) }
        if let v = json["stick_offset_y"] as? Double { stickOffsetY = max(-100.0, min(150.0, v)) }
        if let v = json["player_name"] as? String, !v.trimmingCharacters(in: .whitespaces).isEmpty, v != "iPhone", v != "iPad" {
            name = v
        }
        if let dict = json["custom_buttons"] as? [String: [Double]] {
            for (key, value) in dict {
                if let idx = Int(key), (0..<17).contains(idx), value.count >= 3 {
                    customButtons[idx] = value
                }
            }
        }
        // Older configs may have stored host as true without LAN mode.
        host = roomMode == "lan"
        applyCustomLayout()
    }

    func parseJoinCode(_ code: String) {
        let clean = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard clean.range(of: "^[SB][PX]-[0-9]{4}$", options: .regularExpression) != nil else { return }
        mode = clean.hasPrefix("S") ? 1 : 2
        pvp = clean.dropFirst().first == "X"
    }

    func save() throws {
        var json = extra
        let trimmedServer = server.trimmingCharacters(in: .whitespacesAndNewlines)
        json["server"] = trimmedServer.isEmpty ? "18.143.103.253" : trimmedServer
        json["multiplayer"] = multiplayer
        json["host"] = (roomMode == "lan")
        json["room_mode"] = roomMode
        json["promotion_sync"] = promotionSync
        json["deep_optimization"] = deepOptimization
        json["max_players"] = maxPlayers
        json["room_digits"] = roomDigits
        json["join_code"] = normalizedJoinCode

        if multiplayer {
            if roomMode == "create" {
                let m = mode == 1 ? "story" : "sandbox"
                let r = pvp ? "pvp" : "peace"
                json["room"] = "\(m)-\(r)-\(roomDigits)"
                json["room_pass"] = roomPass.trimmingCharacters(in: .whitespacesAndNewlines)
                json["start_mode"] = mode
                json["pvp"] = pvp
            } else if roomMode == "join" {
                parseJoinCode(joinCode)
                let m = mode == 1 ? "story" : "sandbox"
                let r = pvp ? "pvp" : "peace"
                let digits = normalizedJoinCode.filter { $0.isNumber }
                let validDigits = digits.count == 4 ? digits : "default"
                json["room"] = "\(m)-\(r)-\(validDigits)"
                json["room_pass"] = roomPass.trimmingCharacters(in: .whitespacesAndNewlines)
                json["start_mode"] = mode
                json["pvp"] = pvp
            } else if roomMode == "public" {
                let m = mode == 1 ? "story" : "sandbox"
                json["room"] = "\(m)-public"
                json["room_pass"] = ""
                json["start_mode"] = mode
                json["pvp"] = false
            } else {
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

        json["scale"] = snapDouble(scale, allowed: [0.35, 0.5, 0.65, 0.75, 1.0], fallback: 0.5)
        json["fps_limit"] = snapInt(fps, allowed: [30, 60, 120], fallback: 60)
        json["texture_quality"] = max(0, min(2, textures))
        json["shadow_quality"] = max(1, min(3, shadowQuality))
        json["shadow_distance"] = snapDouble(shadowDistance, allowed: [0.5, 1.0, 1.5], fallback: 1.0)
        json["reflection_quality"] = max(1, min(3, reflectionQuality))
        json["grass_quality"] = max(0, min(2, grassQuality))
        json["water_quality"] = max(0, min(2, waterQuality))
        json["particle_quality"] = max(0, min(2, particleQuality))
        json["postfx"] = max(0, min(2, postFx))
        json["anisotropic_filtering"] = snapInt(anisotropicFiltering, allowed: [0, 4, 8, 16], fallback: 0)
        json["fxaa"] = fxaa
        json["city_density"] = snapDouble(cityDensity, allowed: [0.0, 0.5, 1.0], fallback: 0.5)
        json["ped_density"] = snapDouble(pedDensity, allowed: [0.0, 0.5, 1.0], fallback: 0.5)
        json["distance_scaling"] = snapDouble(distanceScaling, allowed: [-0.5, 0.0, 0.5], fallback: 0.0)
        json["touch_sensitivity"] = (max(0.1, min(10.0, touch)) * 100).rounded() / 100
        json["aim_sensitivity"] = (max(0.1, min(5.0, aimSensitivity)) * 100).rounded() / 100
        json["aim_mode"] = aimMode == "hold" ? "hold" : "toggle"
        json["fire_aim"] = fireAim
        json["mute"] = mute
        json["button_scale"] = (max(0.6, min(2.0, buttonScale)) * 100).rounded() / 100
        json["button_offset_x"] = (max(-150.0, min(150.0, buttonOffsetX)) * 10).rounded() / 10
        json["button_offset_y"] = (max(-150.0, min(150.0, buttonOffsetY)) * 10).rounded() / 10
        json["button_opacity"] = (max(0.1, min(0.9, buttonOpacity)) * 100).rounded() / 100
        json["stick_offset_x"] = (max(-100.0, min(150.0, stickOffsetX)) * 10).rounded() / 10
        json["stick_offset_y"] = (max(-100.0, min(150.0, stickOffsetY)) * 10).rounded() / 10
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        json["player_name"] = cleanName.isEmpty ? "Player" + String(Int.random(in: 100...999)) : cleanName
        var customJSON: [String: [Double]] = [:]
        for (idx, value) in customButtons where (0..<17).contains(idx) && value.count >= 3 {
            customJSON[String(idx)] = value
        }
        json["custom_buttons"] = customJSON
        if json["extra_args"] == nil { json["extra_args"] = [String]() }
        let data = try JSONSerialization.data(withJSONObject: json, options: [.prettyPrinted, .sortedKeys])
        try data.write(to: configURL, options: .atomic)
    }

    func apply120FpsBoost() throws {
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
        try save()
        muguet_reload_settings()
    }

    func applyBalancedPreset() throws {
        fps = 60
        scale = 0.65
        textures = 0
        shadowQuality = 2
        shadowDistance = 1.0
        reflectionQuality = 2
        grassQuality = 1
        waterQuality = 1
        particleQuality = 1
        postFx = 1
        anisotropicFiltering = 4
        fxaa = true
        cityDensity = 0.5
        pedDensity = 0.5
        distanceScaling = 0.0
        deepOptimization = false
        promotionSync = true
        try save()
        muguet_reload_settings()
    }

    func applyLowRamMode() throws {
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
        try save()
        let applied = muguet_apply_low_ram_preset()
        muguet_reload_settings()
        if !applied {
            throw NSError(domain: "ApexOS", code: 1, userInfo: [NSLocalizedDescriptionKey: "Could not update the game's settings.xml. Check free storage and try again."])
        }
    }

    func applySafeGraphicsReset() throws {
        fps = 120
        scale = 0.5
        textures = 0
        shadowQuality = 1
        shadowDistance = 1.0
        reflectionQuality = 1
        grassQuality = 0
        waterQuality = 0
        particleQuality = 0
        postFx = 0
        anisotropicFiltering = 0
        fxaa = true
        cityDensity = 0.5
        pedDensity = 0.5
        distanceScaling = 0.0
        deepOptimization = true
        promotionSync = true
        try save()
        resetGraphicsSettings()
    }

    func resetLayout() throws {
        buttonScale = 1.0
        buttonOffsetX = 0.0
        buttonOffsetY = 0.0
        buttonOpacity = 0.22
        stickOffsetX = 0.0
        stickOffsetY = 0.0
        customButtons.removeAll()
        try save()
        muguet_reset_button_layout()
        muguet_apply_button_layout()
    }

    func applyCustomLayout() {
        muguet_reset_button_layout()
        for (idx, value) in customButtons where (0..<17).contains(idx) && value.count >= 3 {
            muguet_set_button_layout(UInt32(idx), value[0], value[1], value[2])
        }
        muguet_apply_button_layout()
    }
}

// MARK: - Rust / native bridge

@_silgen_name("muguet_import")
func muguet_import(_ zip: UnsafePointer<CChar>, _ progress: @convention(c) (UInt64, UInt64) -> Void) -> Bool
@_silgen_name("muguet_import_save")
func muguet_import_save(_ save: UnsafePointer<CChar>, _ profile: UnsafePointer<CChar>) -> Bool
@_silgen_name("muguet_imported_profile")
func muguet_imported_profile() -> UnsafePointer<CChar>?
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

// MARK: - Game data importer

final class Importer: ObservableObject {
    static let shared = Importer()
    @Published var ready = muguet_game_ready()
    @Published var progress: Double?
    @Published var error: String?
    private var lastProgressTime = 0.0

    func run(_ url: URL) {
        guard url.pathExtension.lowercased() == "zip" else {
            DispatchQueue.main.async {
                self.error = "Choose the complete game data .zip archive. SGTA save files and save backups belong in Save Data, not Import Game Data."
            }
            return
        }
        DispatchQueue.main.async {
            self.error = nil
            self.progress = 0
            self.lastProgressTime = 0
        }
        DispatchQueue.global(qos: .userInitiated).async {
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            // File providers must finish materializing the selected ZIP before
            // Rust seeks to its central directory at the end of the archive.
            var coordinationError: NSError?
            var ok = false
            NSFileCoordinator(filePresenter: nil).coordinate(readingItemAt: url, options: [], error: &coordinationError) { localURL in
                ok = localURL.path.withCString { path in
                    muguet_import(path) { done, total in
                        let now = ProcessInfo.processInfo.systemUptime
                        guard done == total || now - Importer.shared.lastProgressTime >= 0.05 else { return }
                        Importer.shared.lastProgressTime = now
                        let value = total > 0 ? Double(done) / Double(total) : 0
                        DispatchQueue.main.async { Importer.shared.progress = value }
                    }
                }
            }
            let rustMessage = muguet_import_error().map { String(cString: $0) }
            let message: String?
            if ok {
                message = nil
            } else if let coordinationError {
                message = coordinationError.localizedDescription
            } else if let rustMessage, !rustMessage.isEmpty {
                message = rustMessage
            } else {
                message = "The archive could not be read. Make sure it is a complete game data .zip and try again."
            }
            DispatchQueue.main.async {
                self.progress = nil
                self.ready = muguet_game_ready()
                if let message {
                    self.error = "Import failed: \(message)"
                } else if !self.ready {
                    self.error = "Import finished, but required game files are still missing. Use a complete .zip containing data/ and b/."
                } else {
                    self.error = nil
                }
            }
        }
    }
}

// MARK: - Cheat data

struct CheatItem: Identifiable {
    let id = UUID()
    let code: String
    let name: String
    let desc: String
    let category: String
}

let CHEAT_CATEGORIES = ["Player", "Vehicles", "Combat", "World"]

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


// MARK: - Cheat Menu

struct CheatMenuView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var customCode = ""
    @State private var searchText = ""
    @State private var selectedCategory = "All"
    @State private var toastMessage: String?
    @State private var toastToken = UUID()
    let isOnline: Bool
    let onApply: (String) -> Void
    var onClose: (() -> Void)? = nil

    init(isOnline: Bool = false, onApply: @escaping (String) -> Void, onClose: (() -> Void)? = nil) {
        self.isOnline = isOnline
        self.onApply = onApply
        self.onClose = onClose
    }

    private func close() {
        if let onClose {
            onClose()
        } else {
            dismiss()
        }
    }

    private var filteredCheats: [CheatItem] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return CHEAT_LIST.filter { item in
            let inCategory = selectedCategory == "All" || item.category == selectedCategory
            guard inCategory else { return false }
            guard !query.isEmpty else { return true }
            return item.name.lowercased().contains(query)
                || item.code.lowercased().contains(query)
                || item.desc.lowercased().contains(query)
                || item.category.lowercased().contains(query)
        }
    }

    var body: some View {
        ZStack {
            ConsoleBackground()

            VStack(spacing: 0) {
                topBar
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        if isOnline {
                            ErrorBanner(message: "Cheat codes are disabled while Multiplayer is enabled. Turn off Multiplayer and restart the game to use offline cheats.")
                        }
                        customCodeCard
                        categoryFilter
                        if filteredCheats.isEmpty {
                            emptyState
                        } else {
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 250), spacing: 12)], spacing: 12) {
                                ForEach(filteredCheats) { item in
                                    cheatCard(item)
                                }
                            }
                        }
                    }
                    .padding(20)
                    .frame(maxWidth: 1040)
                    .frame(maxWidth: .infinity)
                }
            }

            if let toastMessage {
                VStack {
                    Spacer()
                    ConsoleToast(message: toastMessage)
                        .padding(.bottom, 18)
                }
                .allowsHitTesting(false)
            }
        }
        .preferredColorScheme(.dark)
    }

    private var topBar: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(ObsidianPalette.violet.opacity(0.16))
                Image(systemName: "wand.and.stars")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(ObsidianPalette.violet)
            }
            .frame(width: 40, height: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text("CHEAT MENU")
                    .font(.headline.weight(.heavy))
                    .tracking(1.1)
                    .foregroundStyle(.white)
                Text("Offline Story Mode • \(CHEAT_LIST.count) codes + custom input")
                    .font(.caption)
                    .foregroundStyle(ObsidianPalette.textSecondary)
            }
            Spacer(minLength: 8)
            Button(action: { close() }) {
                Label("Close", systemImage: "xmark")
                    .font(.callout.weight(.semibold))
            }
            .buttonStyle(.bordered)
            .tint(.white)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(ObsidianPalette.surface.opacity(0.96))
        .overlay(alignment: .bottom) {
            Rectangle().fill(ObsidianPalette.border).frame(height: 1)
        }
    }

    private var customCodeCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            ConsoleCardHeader(icon: "keyboard", title: "Custom Cheat Code", subtitle: "Type any GTA V cheat code and send it to the in-game console.", tint: ObsidianPalette.amber)
            HStack(spacing: 10) {
                TextField("Enter cheat code (e.g. PAINKILLER)", text: $customCode)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .font(.system(.callout, design: .monospaced).weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(ObsidianPalette.surfaceRaised, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(ObsidianPalette.border, lineWidth: 1))
                    .foregroundStyle(.white)
                    .disabled(isOnline)
                Button(action: { submitCustomCode() }) {
                    Text("Apply")
                        .font(.callout.weight(.bold))
                        .padding(.horizontal, 6)
                }
                .buttonStyle(.borderedProminent)
                .tint(ObsidianPalette.violet)
                .disabled(isOnline || customCode.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .obsidianCard()
    }

    private var categoryFilter: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(ObsidianPalette.textSecondary)
                TextField("Search cheats, codes, or effects", text: $searchText)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .foregroundStyle(.white)
                if !searchText.isEmpty {
                    Button(action: { searchText = "" }) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(ObsidianPalette.textSecondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(ObsidianPalette.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(ObsidianPalette.border, lineWidth: 1))

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    categoryPill("All")
                    ForEach(CHEAT_CATEGORIES, id: \.self) { category in
                        categoryPill(category)
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    private func categoryPill(_ category: String) -> some View {
        let selected = selectedCategory == category
        return Button(action: {
            withAnimation(.easeInOut(duration: 0.16)) { selectedCategory = category }
        }) {
            HStack(spacing: 5) {
                if category != "All" {
                    Image(systemName: categoryIcon(category))
                        .font(.caption2.weight(.bold))
                }
                Text(category)
                    .font(.caption.weight(.bold))
            }
            .foregroundStyle(selected ? ObsidianPalette.background : .white.opacity(0.82))
            .padding(.horizontal, 13)
            .padding(.vertical, 8)
            .background(selected ? ObsidianPalette.cyan : ObsidianPalette.surface, in: Capsule())
            .overlay(Capsule().stroke(selected ? Color.clear : ObsidianPalette.border, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func categoryIcon(_ category: String) -> String {
        switch category {
        case "Player": return "person.fill"
        case "Vehicles": return "car.fill"
        case "Combat": return "scope"
        default: return "globe.americas.fill"
        }
    }

    private func cheatCard(_ item: CheatItem) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(item.name)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                    Text(item.desc)
                        .font(.caption)
                        .foregroundStyle(ObsidianPalette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 6)
                Text(item.code)
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(ObsidianPalette.cyan)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 4)
                    .background(ObsidianPalette.cyan.opacity(0.12), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            HStack(spacing: 8) {
                Label(item.category, systemImage: categoryIcon(item.category))
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(ObsidianPalette.textSecondary)
                Spacer(minLength: 6)
                Button(action: { apply(item.code) }) {
                    HStack(spacing: 4) {
                        Image(systemName: "bolt.fill")
                        Text("Activate")
                    }
                    .font(.caption.weight(.bold))
                    .padding(.horizontal, 5)
                }
                .buttonStyle(.borderedProminent)
                .tint(ObsidianPalette.cyan)
                .disabled(isOnline)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ObsidianPalette.surface, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).stroke(ObsidianPalette.border, lineWidth: 1))
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.largeTitle)
                .foregroundStyle(ObsidianPalette.textTertiary)
            Text("No cheats match this filter")
                .font(.headline)
                .foregroundStyle(.white)
            Text("Try another search or choose All categories.")
                .font(.caption)
                .foregroundStyle(ObsidianPalette.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 36)
        .obsidianCard()
    }

    private func submitCustomCode() {
        let code = customCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !code.isEmpty, !isOnline else { return }
        apply(code)
        customCode = ""
    }

    private func apply(_ code: String) {
        guard !isOnline else {
            showToast("Cheats are unavailable while Multiplayer is enabled")
            return
        }
        onApply(code)
        showToast("Activated \(code)")
    }

    private func showToast(_ message: String) {
        let token = UUID()
        toastToken = token
        withAnimation(.easeOut(duration: 0.16)) { toastMessage = message }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
            guard toastToken == token else { return }
            withAnimation(.easeIn(duration: 0.18)) { toastMessage = nil }
        }
    }
}

// MARK: - HUD Editor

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
    HUDButtonDef(id: 3, name: "ENTER (Enter / Exit Vehicle)", label: "ENTER", anchorType: .bottomRight, baseOffset: CGPoint(x: 140, y: 132), baseRadius: 26),
    HUDButtonDef(id: 4, name: "RELOAD (Reload / Horn)", label: "RELOAD", anchorType: .bottomRight, baseOffset: CGPoint(x: 222, y: 98), baseRadius: 24),
    HUDButtonDef(id: 5, name: "WEAPON (Weapon Wheel)", label: "WEAPON", anchorType: .topRight, baseOffset: CGPoint(x: 30, y: 30), baseRadius: 22),
    HUDButtonDef(id: 6, name: "COVER (Cover / Radio)", label: "COVER", anchorType: .topRight, baseOffset: CGPoint(x: 84, y: 30), baseRadius: 22),
    HUDButtonDef(id: 7, name: "CROUCH (Crouch / Look Back)", label: "CROUCH", anchorType: .topRight, baseOffset: CGPoint(x: 138, y: 30), baseRadius: 22),
    HUDButtonDef(id: 8, name: "CAM (Camera Angle)", label: "CAM", anchorType: .topRight, baseOffset: CGPoint(x: 192, y: 30), baseRadius: 22),
    HUDButtonDef(id: 9, name: "MENU (APEX OS Menu)", label: "MENU", anchorType: .topRight, baseOffset: CGPoint(x: 246, y: 30), baseRadius: 22),
    HUDButtonDef(id: 10, name: "PAUSE (Pause Menu)", label: "PAUSE", anchorType: .topLeft, baseOffset: CGPoint(x: 30, y: 30), baseRadius: 22),
    HUDButtonDef(id: 11, name: "PHONE (Mobile Phone)", label: "PHONE", anchorType: .topLeft, baseOffset: CGPoint(x: 84, y: 30), baseRadius: 22),
    HUDButtonDef(id: 12, name: "MENU KEYS (Arrow Keys)", label: "MENU\nKEYS", anchorType: .topLeft, baseOffset: CGPoint(x: 138, y: 30), baseRadius: 22),
    HUDButtonDef(id: 13, name: "SWITCH (Switch Character)", label: "SWITCH", anchorType: .topLeft, baseOffset: CGPoint(x: 192, y: 30), baseRadius: 22),
    HUDButtonDef(id: 14, name: "1ST POV (First-Person View)", label: "1ST\nPOV", anchorType: .topLeft, baseOffset: CGPoint(x: 246, y: 30), baseRadius: 22),
    HUDButtonDef(id: 15, name: "FIRE Alt (Left Fire)", label: "FIRE", anchorType: .topLeft, baseOffset: CGPoint(x: 45, y: 112), baseRadius: 29),
    HUDButtonDef(id: 16, name: "JOYSTICK (Movement Stick)", label: "", anchorType: .stick, baseOffset: .zero, baseRadius: 58)
]

struct HUDEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var settings: Settings
    var onClose: (() -> Void)? = nil
    @State private var selectedId = 0
    @State private var offsets: [Int: CGSize] = [:]
    @State private var scales: [Int: Double] = [:]
    @State private var draggingId: Int?
    @State private var dragTranslation: CGSize = .zero
    @State private var toastMessage: String?
    @State private var toastToken = UUID()
    @State private var inspectorVisible = true

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.black.ignoresSafeArea()
                ConsoleBackground().opacity(0.9)

                gridBackground(in: geo)

                // Screen-center reference crosshair.
                Path { path in
                    let cx = geo.size.width / 2
                    let cy = geo.size.height / 2
                    path.move(to: CGPoint(x: cx - 22, y: cy))
                    path.addLine(to: CGPoint(x: cx + 22, y: cy))
                    path.move(to: CGPoint(x: cx, y: cy - 22))
                    path.addLine(to: CGPoint(x: cx, y: cy + 22))
                }
                .stroke(Color.white.opacity(0.16), lineWidth: 1)

                ForEach(HUD_BUTTON_DEFS) { def in
                    renderButton(def, in: geo)
                }

                editorOverlay(in: geo)

                if let toastMessage {
                    VStack {
                        Spacer()
                        ConsoleToast(message: toastMessage)
                            .padding(.bottom, max(84, geo.safeAreaInsets.bottom + 76))
                    }
                    .allowsHitTesting(false)
                }
            }
            .coordinateSpace(name: "hudCanvas")
        }
        .onAppear(perform: loadLayout)
        .preferredColorScheme(.dark)
    }

    private func gridBackground(in geo: GeometryProxy) -> some View {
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
        .stroke(Color.white.opacity(0.045), lineWidth: 1)
        .ignoresSafeArea()
    }

    private func editorOverlay(in geo: GeometryProxy) -> some View {
        let def = HUD_BUTTON_DEFS.first(where: { $0.id == selectedId }) ?? HUD_BUTTON_DEFS[0]
        let selectedCenter = buttonCenter(for: def, in: geo)
        let dockControlsAtTop = selectedCenter.y > geo.size.height * 0.58
        return VStack(spacing: 8) {
            editorToolbar
            if inspectorVisible && dockControlsAtTop {
                selectedButtonControls
            }
            Spacer(minLength: 0)
            if inspectorVisible && !dockControlsAtTop {
                selectedButtonControls
            }
            if !inspectorVisible {
                Text("Controls hidden • drag any button to move it • tap to select")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(ObsidianPalette.textSecondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(.ultraThinMaterial, in: Capsule())
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, max(8, geo.safeAreaInsets.top + 4))
        .padding(.bottom, max(10, geo.safeAreaInsets.bottom + 6))
        .animation(.easeInOut(duration: 0.2), value: inspectorVisible)
        .animation(.easeInOut(duration: 0.2), value: selectedId)
        .frame(width: geo.size.width, height: geo.size.height)
    }

    private var editorToolbar: some View {
        HStack(spacing: 8) {
            Button(action: { close() }) {
                Label("Cancel", systemImage: "xmark")
                    .font(.caption.weight(.bold))
            }
            .buttonStyle(.bordered)
            .tint(.white)

            VStack(alignment: .leading, spacing: 1) {
                Text("HUD EDITOR")
                    .font(.caption.weight(.heavy))
                    .tracking(0.8)
                    .foregroundStyle(.white)
                Text("Tap a button to select • drag to move")
                    .font(.caption2)
                    .foregroundStyle(ObsidianPalette.textSecondary)
            }
            .lineLimit(1)

            Spacer(minLength: 6)

            Button(action: {
                withAnimation(.easeInOut(duration: 0.2)) { inspectorVisible.toggle() }
            }) {
                Label(inspectorVisible ? "Hide Controls" : "Show Controls", systemImage: inspectorVisible ? "eye.slash" : "slider.horizontal.3")
                    .font(.caption.weight(.bold))
            }
            .buttonStyle(.bordered)
            .tint(ObsidianPalette.cyan)

            Button(action: { resetAllButtons() }) {
                Label("Reset All", systemImage: "arrow.counterclockwise")
                    .font(.caption.weight(.bold))
            }
            .buttonStyle(.bordered)
            .tint(ObsidianPalette.red)

            Button(action: {
                if saveLayout() { close() }
            }) {
                Label("Done", systemImage: "checkmark")
                    .font(.caption.weight(.bold))
            }
            .buttonStyle(.borderedProminent)
            .tint(ObsidianPalette.amber)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(ObsidianPalette.borderStrong, lineWidth: 1))
    }

    private var selectedButtonControls: some View {
        let currentDef = HUD_BUTTON_DEFS.first(where: { $0.id == selectedId }) ?? HUD_BUTTON_DEFS[0]
        let currentScale = scales[selectedId] ?? 1.0
        return VStack(spacing: 8) {
            HStack(spacing: 10) {
                Menu {
                    ForEach(HUD_BUTTON_DEFS) { def in
                        Button(def.name) {
                            selectedId = def.id
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "scope")
                        Text(currentDef.name)
                            .lineLimit(1)
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.caption2)
                    }
                    .font(.caption.weight(.bold))
                    .foregroundStyle(ObsidianPalette.cyan)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(ObsidianPalette.cyan.opacity(0.13), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(ObsidianPalette.cyan.opacity(0.3), lineWidth: 1))
                }

                Spacer(minLength: 6)

                Text("Nudge")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(ObsidianPalette.textSecondary)

                nudgeButton(icon: "arrow.left", dx: -4, dy: 0, label: "Nudge left")
                nudgeButton(icon: "arrow.up", dx: 0, dy: -4, label: "Nudge up")
                nudgeButton(icon: "arrow.down", dx: 0, dy: 4, label: "Nudge down")
                nudgeButton(icon: "arrow.right", dx: 4, dy: 0, label: "Nudge right")

                Button(action: {
                    offsets[selectedId] = .zero
                    scales[selectedId] = 1.0
                    showToast("\(shortButtonName(currentDef)) aligned to default")
                }) {
                    Label("Default Position", systemImage: "arrow.uturn.backward")
                        .font(.caption.weight(.bold))
                }
                .buttonStyle(.bordered)
                .tint(ObsidianPalette.amber)
            }

            HStack(spacing: 10) {
                Text("Size")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(ObsidianPalette.textSecondary)
                Button(action: { adjustScale(-0.05) }) {
                    Image(systemName: "minus.circle.fill")
                        .font(.body)
                }
                .buttonStyle(.plain)
                .foregroundStyle(ObsidianPalette.cyan)
                Slider(value: Binding(
                    get: { scales[selectedId] ?? 1.0 },
                    set: { scales[selectedId] = (($0 * 20).rounded() / 20) }
                ), in: 0.5...2.2, step: 0.05)
                .tint(ObsidianPalette.cyan)
                Button(action: { adjustScale(0.05) }) {
                    Image(systemName: "plus.circle.fill")
                        .font(.body)
                }
                .buttonStyle(.plain)
                .foregroundStyle(ObsidianPalette.cyan)
                Text(String(format: "%.2f×", currentScale))
                    .font(.caption.monospacedDigit().weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 46, alignment: .trailing)
                Spacer(minLength: 4)
                Text("Changes apply when you tap Done")
                    .font(.caption2)
                    .foregroundStyle(ObsidianPalette.textSecondary)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(ObsidianPalette.borderStrong, lineWidth: 1))
    }

    private func nudgeButton(icon: String, dx: CGFloat, dy: CGFloat, label: String) -> some View {
        Button(action: { nudge(dx: dx, dy: dy) }) {
            Image(systemName: icon)
                .font(.caption.weight(.bold))
                .frame(width: 24, height: 24)
        }
        .buttonStyle(.bordered)
        .tint(ObsidianPalette.cyan)
        .accessibilityLabel(label)
    }

    private func shortButtonName(_ def: HUDButtonDef) -> String {
        def.label.isEmpty ? def.name : def.label.replacingOccurrences(of: "\n", with: " ")
    }

    private func renderButton(_ def: HUDButtonDef, in geo: GeometryProxy) -> some View {
        let isSelected = selectedId == def.id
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
        .frame(width: diameter, height: diameter)
        .contentShape(Circle())
        .gesture(
            DragGesture(minimumDistance: 0, coordinateSpace: .named("hudCanvas"))
                .onChanged { value in
                    if selectedId != def.id { selectedId = def.id }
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
        let currentDrag = draggingId == def.id ? dragTranslation : .zero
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
            let stickRadius = 58.0 * bScale * cScale
            x = 40.0 + stickRadius + CGFloat(settings.stickOffsetX) + cDx
            y = sh - 30.0 - stickRadius - CGFloat(settings.stickOffsetY) + cDy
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

    private func saveLayout() -> Bool {
        for i in 0..<17 {
            let off = offsets[i] ?? .zero
            let sc = scales[i] ?? 1.0
            if abs(off.width) < 0.5 && abs(off.height) < 0.5 && abs(sc - 1.0) < 0.01 {
                settings.customButtons.removeValue(forKey: i)
            } else {
                settings.customButtons[i] = [Double(off.width), Double(off.height), sc]
            }
        }
        do {
            try settings.save()
        } catch {
            showToast("Could not save layout: \(error.localizedDescription)")
            return false
        }
        settings.applyCustomLayout()
        return true
    }

    private func resetAllButtons() {
        for i in 0..<17 {
            offsets[i] = .zero
            scales[i] = 1.0
        }
        showToast("All buttons reset to default — tap Done to apply")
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

    private func close() {
        if let onClose {
            onClose()
        } else {
            dismiss()
        }
    }

    private func showToast(_ message: String) {
        let token = UUID()
        toastToken = token
        withAnimation(.easeOut(duration: 0.16)) { toastMessage = message }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
            guard toastToken == token else { return }
            withAnimation(.easeIn(duration: 0.18)) { toastMessage = nil }
        }
    }
}

// MARK: - Home / Launcher

private struct QuickAccessCard: View {
    let icon: String
    let title: String
    let subtitle: String
    let tint: Color
    var badge: String? = nil

    var body: some View {
        HStack(spacing: 13) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(tint.opacity(0.14))
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(tint)
            }
            .frame(width: 42, height: 42)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(title)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    if let badge {
                        Text(badge)
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundStyle(tint)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(tint.opacity(0.14), in: Capsule())
                    }
                }
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(ObsidianPalette.textSecondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 4)
            Image(systemName: "chevron.right")
                .font(.caption.weight(.bold))
                .foregroundStyle(ObsidianPalette.textTertiary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ObsidianPalette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(ObsidianPalette.border, lineWidth: 1))
        .contentShape(Rectangle())
    }
}

struct LauncherView: View {
    @StateObject private var s = Settings()
    @ObservedObject private var importer = Importer.shared
    @State private var error: String?
    @State private var picking = false
    @State private var showingCheatSheet = false
    @State private var storageText = "Checking storage…"
    @State private var storageIcon = "internaldrive"
    @State private var storageTint = ObsidianPalette.textSecondary
    var isOverlay: Bool = false
    let play: () -> Void

    private var hasGameCode: Bool { muguet_has_game_code() }
    private var canPlay: Bool { importer.ready && hasGameCode }
    private var onlineCheatsBlocked: Bool { s.multiplayer }

    private var versionText: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "2.1"
        return "v\(version)"
    }

    var body: some View {
        NavigationView {
            ZStack {
                ConsoleBackground()
                ScrollView {
                    VStack(spacing: 18) {
                        header
                        if isOverlay { overlayResumeCard }
                        statusRow
                        if !hasGameCode {
                            ErrorBanner(message: "This build has no embedded game code. Build it with ./make-ios.sh <game.zip> to embed game code from data you are authorized to use.")
                        }
                        if isOverlay {
                            EmptyView()
                        } else if !importer.ready || importer.progress != nil {
                            importCard
                        } else {
                            modeAndPlayCard
                        }
                        if let error {
                            ErrorBanner(message: error)
                        }
                        quickAccessGrid
                        footer
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                    .padding(.bottom, 28)
                    .frame(maxWidth: 1000)
                    .frame(maxWidth: .infinity)
                }
            }
            .navigationBarHidden(true)
        }
        .navigationViewStyle(.stack)
        .background(ObsidianPalette.background.ignoresSafeArea())
        .tint(ObsidianPalette.cyan)
        .preferredColorScheme(.dark)
        .onAppear(perform: refreshStorage)
        .fileImporter(isPresented: $picking, allowedContentTypes: [.zip]) { result in
            switch result {
            case .success(let url):
                error = nil
                importer.run(url)
            case .failure(let err):
                if (err as NSError).code != NSUserCancelledError {
                    error = "Could not open the file picker: \(err.localizedDescription)"
                }
            }
        }
        .sheet(isPresented: $showingCheatSheet) {
            CheatMenuView(isOnline: onlineCheatsBlocked || muguet_is_multiplayer(), onApply: { code in
                code.withCString { muguet_apply_cheat($0) }
            })
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [ObsidianPalette.cyan.opacity(0.28), ObsidianPalette.violet.opacity(0.20)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .stroke(ObsidianPalette.cyan.opacity(0.45), lineWidth: 1)
                        Image(systemName: "gamecontroller.fill")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundStyle(ObsidianPalette.cyan)
                    }
                    .frame(width: 46, height: 46)

                    Text("APEX OS")
                        .font(.system(size: 38, weight: .black, design: .rounded))
                        .tracking(1.8)
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)

                    Text(versionText)
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(ObsidianPalette.cyan)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(ObsidianPalette.cyan.opacity(0.12), in: Capsule())
                        .overlay(Capsule().stroke(ObsidianPalette.cyan.opacity(0.3), lineWidth: 1))
                }
                Text(isOverlay ? "PAUSED  •  SESSION SETTINGS" : "OBSIDIAN GAME SYSTEM  •  SOURCE EDITION")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .tracking(1.2)
                    .foregroundStyle(ObsidianPalette.cyan)
            }
            Spacer(minLength: 0)
            if !isOverlay {
                Image(systemName: "bolt.shield.fill")
                    .font(.title2)
                    .foregroundStyle(ObsidianPalette.amber.opacity(0.85))
                    .padding(.top, 4)
            }
        }
    }

    private var overlayResumeCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            ConsoleCardHeader(icon: "pause.circle.fill", title: "Game Paused", subtitle: "Resume the current session or adjust settings below. Changes are saved when you resume.", tint: ObsidianPalette.amber)
            HStack(spacing: 10) {
                Button(action: resumeAndSave) {
                    HStack(spacing: 7) {
                        Image(systemName: "play.fill")
                        Text("Resume")
                            .font(.headline.weight(.bold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 3)
                }
                .buttonStyle(.borderedProminent)
                .tint(ObsidianPalette.amber)
                .controlSize(.large)

                Button(action: { exit(0) }) {
                    HStack(spacing: 7) {
                        Image(systemName: "power")
                        Text("Exit App")
                            .font(.headline.weight(.bold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 3)
                }
                .buttonStyle(.bordered)
                .tint(ObsidianPalette.red)
                .controlSize(.large)
            }
        }
        .obsidianCard()
    }

    private var statusRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                StatusPill(
                    icon: importer.ready ? (hasGameCode ? "checkmark.circle.fill" : "exclamationmark.triangle.fill") : "exclamationmark.triangle.fill",
                    text: importer.ready ? (hasGameCode ? "Game files detected" : "Game code missing") : "Game files missing",
                    tint: importer.ready ? (hasGameCode ? ObsidianPalette.green : ObsidianPalette.amber) : ObsidianPalette.amber
                )
                StatusPill(
                    icon: storageIcon,
                    text: storageText,
                    tint: storageTint
                )
                StatusPill(
                    icon: "memorychip.fill",
                    text: ramLabel,
                    tint: ObsidianPalette.cyan
                )
            }
            .padding(.vertical, 1)
        }
    }

    private var ramLabel: String {
        let bytes = ProcessInfo.processInfo.physicalMemory
        let gb = Double(bytes) / 1_073_741_824.0
        if gb >= 1 { return String(format: "%.0f GB RAM", gb) }
        return String(format: "%.1f GB RAM", gb)
    }

    private func refreshStorage() {
        guard let values = try? documentsURL.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]),
              let bytes = values.volumeAvailableCapacityForImportantUsage else {
            storageText = "Storage check unavailable"
            storageIcon = "internaldrive"
            storageTint = ObsidianPalette.textSecondary
            return
        }
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useGB, .useMB]
        formatter.countStyle = .file
        formatter.includesUnit = true
        storageText = "\(formatter.string(fromByteCount: Int64(bytes))) free"
        if bytes >= Int64(24) * 1_000_000_000 {
            storageIcon = "internaldrive.fill"
            storageTint = ObsidianPalette.green
        } else if bytes >= Int64(8) * 1_000_000_000 {
            storageIcon = "internaldrive.fill"
            storageTint = ObsidianPalette.amber
        } else {
            storageIcon = "exclamationmark.triangle.fill"
            storageTint = ObsidianPalette.red
        }
    }

    private var importCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            ConsoleCardHeader(
                icon: "shippingbox.fill",
                title: "Install Game Data",
                subtitle: "Required before the first launch. Use a complete game data .zip containing data/ and b/.",
                tint: ObsidianPalette.amber
            )
            if let p = importer.progress {
                VStack(alignment: .leading, spacing: 6) {
                    ProgressView(value: p)
                        .tint(ObsidianPalette.cyan)
                    Text("Importing… \(Int((p * 100).rounded())) %")
                        .font(.callout.monospacedDigit().weight(.semibold))
                        .foregroundStyle(.white)
                }
            } else {
                Button(action: { picking = true }) {
                    HStack(spacing: 8) {
                        Image(systemName: "square.and.arrow.down.fill")
                        Text("Import game data .zip")
                            .font(.headline.weight(.bold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
                }
                .buttonStyle(.borderedProminent)
                .tint(ObsidianPalette.cyan)
                .controlSize(.large)
            }
            if let e = importer.error {
                ErrorBanner(message: e)
            }
            VStack(alignment: .leading, spacing: 6) {
                Text("Quick setup with the Files app")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(ObsidianPalette.amber)
                Text("1. Extract your game data .zip on a computer or in the Files app.\n2. Open Files › On My iPhone › APEX OS.\n3. Create a lowercase game folder.\n4. Copy the data and b folders inside game.")
                    .font(.caption)
                    .foregroundStyle(ObsidianPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Divider().overlay(ObsidianPalette.border)
                Text("Storage: installed game data needs about 21 GB. Extracting on-device temporarily needs about 42 GB free (archive plus extracted files). Extracting on a computer first needs about 21 GB on-device.")
                    .font(.caption)
                    .foregroundStyle(ObsidianPalette.amber.opacity(0.9))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
            .background(ObsidianPalette.surfaceRaised, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .obsidianCard()
    }

    private var modeAndPlayCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: "flag.checkered")
                    .foregroundStyle(ObsidianPalette.cyan)
                Text("Start Game")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.white)
                Spacer()
                Text(s.multiplayer ? "Multiplayer" : "Single Player")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(s.multiplayer ? ObsidianPalette.violet : ObsidianPalette.textSecondary)
            }

            Picker("Game Mode", selection: $s.mode) {
                Text("Story Mode").tag(1)
                Text("Sandbox (Free Roam)").tag(2)
            }
            .pickerStyle(.segmented)
            .disabled(s.multiplayer)

            if s.multiplayer {
                Text("Multiplayer sets the room's game mode. Configure it from the Multiplayer card below.")
                    .font(.caption)
                    .foregroundStyle(ObsidianPalette.textSecondary)
            } else {
                Text(s.mode == 1 ? "Story Mode: progress through missions and save via the in-game phone." : "Sandbox (Free Roam): explore freely with the full map and cheats available offline.")
                    .font(.caption)
                    .foregroundStyle(ObsidianPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            playButton

            if !hasGameCode {
                Text("Play unlocks after building an app that includes game code.")
                    .font(.caption)
                    .foregroundStyle(ObsidianPalette.textSecondary)
            }
        }
        .obsidianCard(padding: 18)
    }

    @ViewBuilder private var playButton: some View {
        let button = Button(action: start) {
            HStack(spacing: 9) {
                Image(systemName: "play.fill")
                Text("Play")
                    .font(.title3.weight(.bold))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 5)
        }
        .controlSize(.large)
        .disabled(!canPlay)
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            button.buttonStyle(.glassProminent).tint(ObsidianPalette.amber)
        } else {
            button.buttonStyle(.borderedProminent).tint(ObsidianPalette.amber)
        }
        #else
        button.buttonStyle(.borderedProminent).tint(ObsidianPalette.amber)
        #endif
    }

    private var quickAccessGrid: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("QUICK ACCESS")
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .tracking(1.2)
                .foregroundStyle(ObsidianPalette.textSecondary)
                .padding(.leading, 2)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 280), spacing: 12)], spacing: 12) {
                NavigationLink(destination: GraphicsPerformanceView(settings: s)) {
                    QuickAccessCard(
                        icon: "speedometer",
                        title: "Graphics & Performance",
                        subtitle: "\(s.fps) FPS • \(Int((s.scale * 100).rounded()))% scale • presets & effects",
                        tint: ObsidianPalette.cyan
                    )
                }
                .buttonStyle(.plain)

                NavigationLink(destination: ControlsView(settings: s)) {
                    QuickAccessCard(
                        icon: "gamecontroller.fill",
                        title: "Controls & HUD Editor",
                        subtitle: "Touch, aiming, on-screen buttons and HUD layout",
                        tint: ObsidianPalette.amber
                    )
                }
                .buttonStyle(.plain)

                NavigationLink(destination: SaveDataView()) {
                    QuickAccessCard(
                        icon: "externaldrive.fill",
                        title: "Save Data",
                        subtitle: "Import SGTA* saves or .zip backups into your profile",
                        tint: ObsidianPalette.green,
                        badge: "MANAGER"
                    )
                }
                .buttonStyle(.plain)

                Button(action: { showingCheatSheet = true }) {
                    QuickAccessCard(
                        icon: "wand.and.stars",
                        title: "Cheat Menu",
                        subtitle: onlineCheatsBlocked ? "Turn off Multiplayer to use offline cheats" : "\(CHEAT_LIST.count) offline codes • search, filter, custom input",
                        tint: ObsidianPalette.violet,
                        badge: onlineCheatsBlocked ? "ONLINE" : "OFFLINE"
                    )
                    .opacity(onlineCheatsBlocked ? 0.55 : 1.0)
                }
                .buttonStyle(.plain)
                .disabled(onlineCheatsBlocked)

                NavigationLink(destination: MultiplayerSettingsView(settings: s)) {
                    QuickAccessCard(
                        icon: "person.2.fill",
                        title: "Multiplayer",
                        subtitle: s.multiplayer ? "\(roomModeLabel) • up to \(s.maxPlayers) players" : "Host or join friends online, on LAN or in public",
                        tint: ObsidianPalette.violet
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var roomModeLabel: String {
        switch s.roomMode {
        case "join": return "Join Room"
        case "public": return "Public Lobby"
        case "lan": return "LAN Host"
        default: return "Create Room"
        }
    }

    private var footer: some View {
        VStack(spacing: 4) {
            Text("Based on Muguet by c22dev  •  GPL-3.0")
                .font(.caption)
                .foregroundStyle(ObsidianPalette.textSecondary)
            Text("APEX OS • Obsidian game console • GPL-3.0")
                .font(.caption2)
                .foregroundStyle(ObsidianPalette.textTertiary)
        }
        .padding(.top, 4)
    }

    private func start() {
        error = nil
        guard hasGameCode else {
            error = "This build has no game code. Build it with ./make-ios.sh <game.zip> first."
            return
        }
        guard importer.ready else {
            error = "Import complete game data before pressing Play."
            return
        }
        if s.multiplayer {
            if s.roomMode == "join" {
                guard s.isValidJoinCode else {
                    error = "Enter a full room code like SP-8621 or BX-5520 to join."
                    return
                }
                s.parseJoinCode(s.joinCode)
            }
            if s.roomMode != "lan" && s.server.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                error = "Enter a server address to connect."
                return
            }
        }
        if s.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            s.name = "Player" + String(Int.random(in: 100...999))
        }
        do {
            try s.save()
        } catch {
            self.error = "Could not save settings: \(error.localizedDescription)"
            return
        }
        s.applyCustomLayout()
        play()
    }

    private func resumeAndSave() {
        error = nil
        do {
            try s.save()
        } catch {
            self.error = "Could not save settings: \(error.localizedDescription)"
            return
        }
        s.applyCustomLayout()
        play()
        muguet_reload_settings()
    }
}

// MARK: - Reusable console controls

private struct ConsoleToggleRow: View {
    let title: String
    var caption: String? = nil
    @Binding var isOn: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Toggle(isOn: $isOn) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
            }
            .tint(ObsidianPalette.cyan)
            if let caption {
                Text(caption)
                    .font(.caption)
                    .foregroundStyle(ObsidianPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

private struct ScreenIntro: View {
    let icon: String
    let title: String
    let subtitle: String
    let tint: Color

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(tint.opacity(0.14))
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(tint)
            }
            .frame(width: 42, height: 42)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.white)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(ObsidianPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .obsidianCard(padding: 14)
    }
}

private struct PersistedToastHost: ViewModifier {
    let message: String?

    func body(content: Content) -> some View {
        content.overlay(alignment: .bottom) {
            if let message {
                VStack {
                    Spacer()
                    ConsoleToast(message: message)
                        .padding(.bottom, 18)
                }
                .allowsHitTesting(false)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
    }
}

// MARK: - Graphics & Performance

private enum GraphicsPresetKind {
    case lowRam
    case balanced
    case performance
}

private struct GraphicsPresetCard: View {
    let icon: String
    let title: String
    let subtitle: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(tint.opacity(0.16))
                        Image(systemName: icon)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(tint)
                    }
                    .frame(width: 30, height: 30)
                    Text(title)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.leading)
                        .lineLimit(2)
                    Spacer(minLength: 0)
                }
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(ObsidianPalette.textSecondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 4) {
                    Text("APPLY PRESET")
                        .font(.system(size: 9, weight: .heavy, design: .monospaced))
                    Image(systemName: "arrow.right.circle.fill")
                        .font(.caption)
                }
                .foregroundStyle(tint)
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 122, alignment: .topLeading)
            .background(ObsidianPalette.surfaceRaised, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(tint.opacity(0.28), lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

struct GraphicsPerformanceView: View {
    @ObservedObject var settings: Settings
    @State private var displayExpanded = true
    @State private var effectsExpanded = false
    @State private var populationExpanded = false
    @State private var recoveryExpanded = false
    @State private var errorMessage: String?
    @State private var toastMessage: String?
    @State private var toastToken = UUID()

    var body: some View {
        ZStack {
            ConsoleBackground()
            ScrollView {
                VStack(spacing: 16) {
                    ScreenIntro(
                        icon: "speedometer",
                        title: "Graphics & Performance",
                        subtitle: "Choose a tuned preset or fine-tune resolution, shadows, effects, and population density. Current target: \(settings.fps) FPS at \(Int((settings.scale * 100).rounded()))% resolution.",
                        tint: ObsidianPalette.cyan
                    )

                    if let errorMessage {
                        ErrorBanner(message: errorMessage)
                    }

                    presetsCard
                    displaySection
                    effectsSection
                    populationSection
                    recoverySection

                    Text("Presets are saved and reloaded immediately. Individual graphics changes are saved when you start or resume the game.")
                        .font(.caption)
                        .foregroundStyle(ObsidianPalette.textSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 12)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
                .frame(maxWidth: 960)
                .frame(maxWidth: .infinity)
            }
        }
        .navigationTitle("Graphics & Performance")
        .navigationBarTitleDisplayMode(.inline)
        .modifier(PersistedToastHost(message: toastMessage))
        .preferredColorScheme(.dark)
    }

    private var presetsCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            ConsoleCardHeader(icon: "slider.horizontal.3", title: "Quick Presets", subtitle: "One tap configures the full graphics profile for your device and reloads the settings.", tint: ObsidianPalette.cyan)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 210), spacing: 12)], spacing: 12) {
                GraphicsPresetCard(
                    icon: "leaf.fill",
                    title: "Low-RAM Sharp (30 FPS)",
                    subtitle: "35% scale • 30 FPS • lowest effects & density for memory-constrained devices.",
                    tint: ObsidianPalette.amber
                ) { applyPreset(.lowRam) }

                GraphicsPresetCard(
                    icon: "dial.medium.fill",
                    title: "Balanced",
                    subtitle: "65% scale • 60 FPS • medium effects and moderate traffic for smooth play.",
                    tint: ObsidianPalette.green
                ) { applyPreset(.balanced) }

                GraphicsPresetCard(
                    icon: "bolt.fill",
                    title: "Performance (60/120 FPS)",
                    subtitle: "50% scale • 120 FPS target • reduced density and effects for high frame rates.",
                    tint: ObsidianPalette.cyan
                ) { applyPreset(.performance) }
            }
        }
        .obsidianCard()
    }

    private var displaySection: some View {
        CollapsibleCard(
            icon: "rectangle.landscape.rotate",
            title: "Display & Resolution",
            subtitle: "Frame limit, render scale, V-Sync pacing, and deep optimization.",
            tint: ObsidianPalette.cyan,
            expanded: $displayExpanded
        ) {
            VStack(alignment: .leading, spacing: 15) {
                ChoiceRow(
                    title: "Frame Limit",
                    caption: "30 FPS saves battery and heat; 60 FPS is the default; 120 FPS unlocks ProMotion.",
                    options: [("30 fps (Battery Saver)", 30), ("60 fps (Default)", 60), ("120 fps (ProMotion)", 120)],
                    selection: $settings.fps
                )
                Divider().overlay(ObsidianPalette.border)
                ChoiceRow(
                    title: "Resolution Scale",
                    caption: "Lower percentages reduce GPU load and memory use. 50% is recommended for 120 FPS.",
                    options: [("35% (Ultra Light)", 0.35), ("50% (Recommended for 120 FPS)", 0.5), ("65% (Balanced)", 0.65), ("75% (Sharp)", 0.75), ("100% (Native Resolution)", 1.0)],
                    selection: $settings.scale
                )
                Divider().overlay(ObsidianPalette.border)
                ConsoleToggleRow(
                    title: "ProMotion 120Hz V-Sync (CADisplayLink)",
                    caption: "Synchronizes frame pacing with 60Hz/120Hz displays to reduce stutter.",
                    isOn: $settings.promotionSync
                )
                ConsoleToggleRow(
                    title: "Deep Optimization (60–120 FPS Boost)",
                    caption: "Automatically caps shadows, grass, reflections, and anti-aliasing in settings.xml to sustain higher frame rates.",
                    isOn: $settings.deepOptimization
                )
            }
        }
    }

    private var effectsSection: some View {
        CollapsibleCard(
            icon: "sparkles",
            title: "Shadows & Effects",
            subtitle: "Texture, shadow, reflection, water, particle, post-processing, and anti-aliasing quality.",
            tint: ObsidianPalette.violet,
            expanded: $effectsExpanded
        ) {
            VStack(alignment: .leading, spacing: 15) {
                ChoiceRow(
                    title: "Texture Quality",
                    caption: "Normal / Low saves the most RAM. Higher textures increase memory pressure on iOS.",
                    options: [("Normal / Low (Saves RAM)", 0), ("High", 1), ("Very High", 2)],
                    selection: $settings.textures
                )
                Divider().overlay(ObsidianPalette.border)
                ChoiceRow(
                    title: "Shadow Quality",
                    options: [("Normal (Fastest)", 1), ("High", 2), ("Very High", 3)],
                    selection: $settings.shadowQuality
                )
                ChoiceRow(
                    title: "Shadow Distance",
                    options: [("Short (0.5× – Saves RAM)", 0.5), ("Standard (1.0×)", 1.0), ("Far (1.5×)", 1.5)],
                    selection: $settings.shadowDistance
                )
                ChoiceRow(
                    title: "Reflection Quality",
                    options: [("Normal", 1), ("High", 2), ("Very High", 3)],
                    selection: $settings.reflectionQuality
                )
                ChoiceRow(
                    title: "Grass Quality",
                    options: [("Normal (Best FPS)", 0), ("High", 1), ("Very High", 2)],
                    selection: $settings.grassQuality
                )
                ChoiceRow(
                    title: "Water Quality",
                    options: [("Normal", 0), ("High", 1), ("Very High", 2)],
                    selection: $settings.waterQuality
                )
                ChoiceRow(
                    title: "Particle Quality",
                    options: [("Normal", 0), ("High", 1), ("Very High", 2)],
                    selection: $settings.particleQuality
                )
                ChoiceRow(
                    title: "Post FX",
                    options: [("Normal (Best FPS)", 0), ("High (Bloom & Light Shafts)", 1), ("Very High", 2)],
                    selection: $settings.postFx
                )
                ChoiceRow(
                    title: "Anisotropic Filtering",
                    options: [("Off (x0)", 0), ("x4", 4), ("x8", 8), ("x16 (Crisp Roads)", 16)],
                    selection: $settings.anisotropicFiltering
                )
                ConsoleToggleRow(
                    title: "Anti-Aliasing (FXAA)",
                    caption: "Lightweight edge smoothing. Disable for the lowest GPU load.",
                    isOn: $settings.fxaa
                )
            }
        }
    }

    private var populationSection: some View {
        CollapsibleCard(
            icon: "car.2.fill",
            title: "Population & Variety",
            subtitle: "Traffic density, pedestrian density, and level-of-detail distance.",
            tint: ObsidianPalette.green,
            expanded: $populationExpanded
        ) {
            VStack(alignment: .leading, spacing: 15) {
                ChoiceRow(
                    title: "Traffic Density",
                    options: [("Low (0% – Fastest)", 0.0), ("Medium (50%)", 0.5), ("High (100% – PC)", 1.0)],
                    selection: $settings.cityDensity
                )
                ChoiceRow(
                    title: "Pedestrian Density",
                    options: [("Low (0% – Saves RAM)", 0.0), ("Medium (50%)", 0.5), ("High (100%)", 1.0)],
                    selection: $settings.pedDensity
                )
                ChoiceRow(
                    title: "LOD Distance Scale",
                    caption: "Lower detail distance reduces streaming and memory use.",
                    options: [("Low RAM (-0.5)", -0.5), ("Standard (0.0)", 0.0), ("Far (+0.5)", 0.5)],
                    selection: $settings.distanceScaling
                )
            }
        }
    }

    private var recoverySection: some View {
        CollapsibleCard(
            icon: "wrench.and.screwdriver.fill",
            title: "Recovery / Reset Safe Graphics",
            subtitle: "Use this if the game shows a black screen or fails to render after changing graphics.",
            tint: ObsidianPalette.red,
            expanded: $recoveryExpanded
        ) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Restores safe defaults: Shader Quality High (required by the shader pack), MSAA and TXAA Off, Shadows Normal, FXAA On, 120 FPS, 50% scale, and Deep Optimization On. Existing graphics settings are cleared first.")
                    .font(.caption)
                    .foregroundStyle(ObsidianPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button(action: resetSafeGraphics) {
                    Label("Reset Safe Graphics (Fix Black Screen)", systemImage: "arrow.counterclockwise.circle.fill")
                        .font(.subheadline.weight(.bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 3)
                }
                .buttonStyle(.borderedProminent)
                .tint(ObsidianPalette.red)
                .controlSize(.large)
            }
        }
    }

    private func applyPreset(_ kind: GraphicsPresetKind) {
        errorMessage = nil
        do {
            switch kind {
            case .lowRam:
                try settings.applyLowRamMode()
                showToast("Applied Low-RAM Sharp (30 FPS)")
            case .balanced:
                try settings.applyBalancedPreset()
                showToast("Applied Balanced preset")
            case .performance:
                try settings.apply120FpsBoost()
                showToast("Applied Performance (60/120 FPS)")
            }
        } catch {
            errorMessage = "Could not save the graphics preset: \(error.localizedDescription)"
        }
    }

    private func resetSafeGraphics() {
        errorMessage = nil
        do {
            try settings.applySafeGraphicsReset()
            showToast("Restored safe default graphics settings")
        } catch {
            errorMessage = "Could not reset graphics settings: \(error.localizedDescription)"
        }
    }

    private func showToast(_ message: String) {
        let token = UUID()
        toastToken = token
        withAnimation(.easeOut(duration: 0.16)) { toastMessage = message }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.7) {
            guard toastToken == token else { return }
            withAnimation(.easeIn(duration: 0.18)) { toastMessage = nil }
        }
    }
}

// MARK: - Controls & HUD Editor

struct ControlsView: View {
    @ObservedObject var settings: Settings
    @State private var showingHUDEditor = false
    @State private var layoutExpanded = true
    @State private var touchExpanded = true
    @State private var aimingExpanded = true
    @State private var globalExpanded = false
    @State private var errorMessage: String?
    @State private var toastMessage: String?
    @State private var toastToken = UUID()

    var body: some View {
        ZStack {
            ConsoleBackground()
            ScrollView {
                VStack(spacing: 16) {
                    ScreenIntro(
                        icon: "gamecontroller.fill",
                        title: "Controls & HUD Editor",
                        subtitle: "Tune touch look and aiming, resize on-screen controls, or open the full-screen HUD editor to drag every button into place.",
                        tint: ObsidianPalette.amber
                    )

                    if let errorMessage {
                        ErrorBanner(message: errorMessage)
                    }

                    layoutSection
                    touchSection
                    aimingSection
                    globalSection

                    Text("Changes are saved when you start or resume the game. HUD Editor changes save immediately when you tap Done.")
                        .font(.caption)
                        .foregroundStyle(ObsidianPalette.textSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 12)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
                .frame(maxWidth: 900)
                .frame(maxWidth: .infinity)
            }
        }
        .navigationTitle("Controls & HUD Editor")
        .navigationBarTitleDisplayMode(.inline)
        .modifier(PersistedToastHost(message: toastMessage))
        .fullScreenCover(isPresented: $showingHUDEditor) {
            HUDEditorView(settings: settings)
        }
        .preferredColorScheme(.dark)
    }

    private var layoutSection: some View {
        CollapsibleCard(
            icon: "hand.draw.fill",
            title: "HUD Editor",
            subtitle: "Move, resize, nudge, and align every on-screen button and the movement stick.",
            tint: ObsidianPalette.cyan,
            expanded: $layoutExpanded
        ) {
            VStack(alignment: .leading, spacing: 12) {
                Button(action: { showingHUDEditor = true }) {
                    Label("Open HUD Editor", systemImage: "hand.draw.fill")
                        .font(.headline.weight(.bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 3)
                }
                .buttonStyle(.borderedProminent)
                .tint(ObsidianPalette.cyan)
                .controlSize(.large)

                HStack(spacing: 8) {
                    StatusPill(icon: "square.grid.3x3.fill", text: "\(settings.customButtons.count) customized buttons", tint: settings.customButtons.isEmpty ? ObsidianPalette.textSecondary : ObsidianPalette.green)
                    Spacer(minLength: 0)
                    Button(action: resetLayout) {
                        Label("Reset Button Layout", systemImage: "arrow.counterclockwise")
                            .font(.caption.weight(.bold))
                    }
                    .buttonStyle(.bordered)
                    .tint(ObsidianPalette.amber)
                }

                Text("Inside the HUD Editor, tap a button to select it, drag to move it, use the nudge arrows for 4-point steps, and choose Default Position or Reset All. Tap Done to save and apply.")
                    .font(.caption)
                    .foregroundStyle(ObsidianPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var touchSection: some View {
        CollapsibleCard(
            icon: "hand.point.up.left.fill",
            title: "Touch Look",
            subtitle: "Sensitivity of drag-to-look on the right side of the screen.",
            tint: ObsidianPalette.green,
            expanded: $touchExpanded
        ) {
            LabeledSlider(
                title: "Look Sensitivity",
                value: $settings.touch,
                range: 0.25...6.0,
                step: 0.25,
                caption: "Higher values turn the camera faster.",
                format: "%.2f×"
            )
        }
    }

    private var aimingSection: some View {
        CollapsibleCard(
            icon: "scope",
            title: "Aiming",
            subtitle: "Aim button behavior, firing while aiming, and aim drag sensitivity.",
            tint: ObsidianPalette.violet,
            expanded: $aimingExpanded
        ) {
            VStack(alignment: .leading, spacing: 15) {
                ChoiceRow(
                    title: "Aim Button",
                    options: [("Tap to toggle", "toggle"), ("Hold to aim", "hold")],
                    selection: $settings.aimMode
                )
                Divider().overlay(ObsidianPalette.border)
                ConsoleToggleRow(
                    title: "Aim While Firing",
                    caption: "Drag on the right FIRE button to adjust aim while shooting. The left FIRE button frees your right thumb to aim.",
                    isOn: $settings.fireAim
                )
                Divider().overlay(ObsidianPalette.border)
                LabeledSlider(
                    title: "Aim Sensitivity",
                    value: $settings.aimSensitivity,
                    range: 0.1...3.0,
                    step: 0.1,
                    format: "%.2f×"
                )
            }
        }
    }

    private var globalSection: some View {
        CollapsibleCard(
            icon: "slider.horizontal.below.square.and.square.filled",
            title: "Global HUD Scale & Opacity",
            subtitle: "Scale every on-screen control together or change button transparency.",
            tint: ObsidianPalette.amber,
            expanded: $globalExpanded
        ) {
            VStack(alignment: .leading, spacing: 15) {
                LabeledSlider(
                    title: "Global Button & Stick Scale",
                    value: $settings.buttonScale,
                    range: 0.6...2.0,
                    step: 0.05,
                    format: "%.2f×"
                )
                LabeledSlider(
                    title: "Button Opacity",
                    value: $settings.buttonOpacity,
                    range: 0.1...0.9,
                    step: 0.02,
                    format: "%.2f"
                )
            }
        }
    }

    private func resetLayout() {
        errorMessage = nil
        do {
            try settings.resetLayout()
            showToast("Button layout reset to defaults")
        } catch {
            errorMessage = "Could not reset the button layout: \(error.localizedDescription)"
        }
    }

    private func showToast(_ message: String) {
        let token = UUID()
        toastToken = token
        withAnimation(.easeOut(duration: 0.16)) { toastMessage = message }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
            guard toastToken == token else { return }
            withAnimation(.easeIn(duration: 0.18)) { toastMessage = nil }
        }
    }
}

// MARK: - Save Data Manager

private final class SaveImporter: ObservableObject {
    @Published var busy = false
    @Published var error: String?
    @Published var importedProfile: String?
    @Published var completionID = UUID()

    func run(_ url: URL, profile: String) {
        let hint = profile.trimmingCharacters(in: .whitespacesAndNewlines)
        DispatchQueue.main.async {
            self.busy = true
            self.error = nil
            self.importedProfile = nil
        }
        DispatchQueue.global(qos: .userInitiated).async {
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }

            var coordinationError: NSError?
            var ok = false
            NSFileCoordinator(filePresenter: nil).coordinate(readingItemAt: url, options: [], error: &coordinationError) { localURL in
                ok = localURL.path.withCString { savePath in
                    hint.withCString { profileHint in
                        muguet_import_save(savePath, profileHint)
                    }
                }
            }
            let imported = ok ? muguet_imported_profile().map { String(cString: $0) } : nil
            let rustMessage = ok ? nil : muguet_import_error().map { String(cString: $0) }
            let message: String?
            if ok {
                message = nil
            } else if let coordinationError {
                message = coordinationError.localizedDescription
            } else if let rustMessage, !rustMessage.isEmpty {
                message = rustMessage
            } else {
                message = "The selected file could not be imported. Choose a GTA V SGTA* save file or a complete save backup .zip."
            }
            DispatchQueue.main.async {
                self.busy = false
                self.error = message
                self.importedProfile = imported
                self.completionID = UUID()
            }
        }
    }
}

private struct SaveProfileInfo: Identifiable {
    let id: String
    let saveCount: Int
}

struct SaveDataView: View {
    @StateObject private var importer = SaveImporter()
    @State private var profileID = ""
    @State private var profiles: [SaveProfileInfo] = []
    @State private var picking = false
    @State private var errorMessage: String?
    @State private var successMessage: String?
    @State private var toastMessage: String?
    @State private var toastToken = UUID()

    private var displayFolderPath: String {
        "\(saveProfilesDisplayPath)/<profile-id>/"
    }

    var body: some View {
        ZStack {
            ConsoleBackground()
            ScrollView {
                VStack(spacing: 16) {
                    ScreenIntro(
                        icon: "externaldrive.fill",
                        title: "Save Data Manager",
                        subtitle: "Import GTA V SGTA* saves or .zip save backups into your game profile. Game data is never changed here.",
                        tint: ObsidianPalette.green
                    )

                    if let errorMessage {
                        ErrorBanner(message: errorMessage)
                    }
                    if let successMessage {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(ObsidianPalette.green)
                            Text(successMessage)
                                .font(.callout)
                                .foregroundStyle(.white)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                        .padding(12)
                        .background(ObsidianPalette.green.opacity(0.13), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(ObsidianPalette.green.opacity(0.32), lineWidth: 1))
                    }

                    folderPathCard
                    importCard
                    profilesCard
                    backupAndHelpCard
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
                .frame(maxWidth: 900)
                .frame(maxWidth: .infinity)
            }
        }
        .navigationTitle("Save Data")
        .navigationBarTitleDisplayMode(.inline)
        .modifier(PersistedToastHost(message: toastMessage))
        .onAppear(perform: refreshProfiles)
        .fileImporter(isPresented: $picking, allowedContentTypes: [.zip, .data, .item]) { result in
            switch result {
            case .success(let url):
                errorMessage = nil
                successMessage = nil
                importer.run(url, profile: profileID)
            case .failure(let err):
                if (err as NSError).code != NSUserCancelledError {
                    errorMessage = "Could not open the file picker: \(err.localizedDescription)"
                }
            }
        }
        .onChange(of: importer.completionID) { _ in
            if let err = importer.error {
                errorMessage = err
                successMessage = nil
                return
            }
            refreshProfiles()
            if let value = importer.importedProfile, !value.isEmpty {
                successMessage = "Save data imported into profile \(value). Existing saves with the same names were backed up to SaveBackups first."
            } else {
                successMessage = "Save data imported into \(displayFolderPath). Existing saves with the same names were backed up to SaveBackups first."
            }
        }
        .preferredColorScheme(.dark)
    }

    private var folderPathCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            ConsoleCardHeader(
                icon: "folder.fill",
                title: "Save Folder",
                subtitle: "Saves are stored inside the app's Documents folder. Each profile gets its own subfolder.",
                tint: ObsidianPalette.green
            )
            VStack(alignment: .leading, spacing: 6) {
                Text("PROFILE SAVE PATH")
                    .font(.system(size: 9, weight: .heavy, design: .monospaced))
                    .tracking(1.0)
                    .foregroundStyle(ObsidianPalette.green)
                Text(displayFolderPath)
                    .font(.system(.caption, design: .monospaced).weight(.semibold))
                    .foregroundStyle(.white)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(ObsidianPalette.surfaceRaised, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(ObsidianPalette.border, lineWidth: 1))

            HStack(spacing: 10) {
                Button(action: copyDisplayPath) {
                    Label("Copy Path", systemImage: "doc.on.doc")
                        .font(.caption.weight(.bold))
                }
                .buttonStyle(.bordered)
                .tint(ObsidianPalette.green)

                Button(action: shareSaves) {
                    Label("Share / Backup Save Folder", systemImage: "square.and.arrow.up")
                        .font(.caption.weight(.bold))
                }
                .buttonStyle(.bordered)
                .tint(ObsidianPalette.cyan)
            }
        }
        .obsidianCard()
    }

    private var importCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            ConsoleCardHeader(
                icon: "square.and.arrow.down.fill",
                title: "Import Save Data",
                subtitle: "Choose SGTA* save files or a .zip save backup exported from GTA V.",
                tint: ObsidianPalette.cyan
            )

            VStack(alignment: .leading, spacing: 6) {
                Text("PROFILE ID (OPTIONAL FOR .ZIP WITH A PROFILE FOLDER)")
                    .font(.system(size: 9, weight: .heavy, design: .monospaced))
                    .tracking(0.8)
                    .foregroundStyle(ObsidianPalette.cyan)
                TextField("e.g. 0A1B2C3D", text: $profileID)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .font(.system(.callout, design: .monospaced).weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(ObsidianPalette.surfaceRaised, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(ObsidianPalette.border, lineWidth: 1))
                    .foregroundStyle(.white)
                    .disabled(importer.busy)
                Text("Raw SGTA* files need a destination Profile ID. If a backup contains Profiles/<id>/SGTA*, that profile is detected automatically and this field is ignored. Letters, numbers, hyphens, and underscores only.")
                    .font(.caption)
                    .foregroundStyle(ObsidianPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Button(action: {
                errorMessage = nil
                successMessage = nil
                picking = true
            }) {
                HStack(spacing: 8) {
                    if importer.busy {
                        ProgressView()
                            .tint(.black)
                    } else {
                        Image(systemName: "folder.badge.plus")
                    }
                    Text(importer.busy ? "Importing save data…" : "Choose SGTA* Save or .zip Backup")
                        .font(.headline.weight(.bold))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4)
            }
            .buttonStyle(.borderedProminent)
            .tint(ObsidianPalette.cyan)
            .controlSize(.large)
            .disabled(importer.busy)

            VStack(alignment: .leading, spacing: 6) {
                Label("Only SGTA* save files are written to the profile folder.", systemImage: "checkmark.shield.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(ObsidianPalette.green)
                Label("game/data, game/b, shaders, and other game files are never touched by save import.", systemImage: "lock.shield.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(ObsidianPalette.green)
                Label("If a save with the same name already exists, it is copied to SaveBackups before being replaced.", systemImage: "clock.arrow.circlepath")
                    .font(.caption)
                    .foregroundStyle(ObsidianPalette.textSecondary)
            }
            .fixedSize(horizontal: false, vertical: true)

            if let hint = importer.importedProfile {
                Text("Last import used Profile ID: \(hint)")
                    .font(.caption.monospaced().weight(.semibold))
                    .foregroundStyle(ObsidianPalette.green)
            }
        }
        .obsidianCard()
    }

    private var profilesCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                ConsoleCardHeader(
                    icon: "person.crop.rectangle.stack.fill",
                    title: "Existing Profiles",
                    subtitle: "Profile folders found under the save path.",
                    tint: ObsidianPalette.violet
                )
                Button(action: refreshProfiles) {
                    Image(systemName: "arrow.clockwise")
                        .font(.caption.weight(.bold))
                        .padding(8)
                }
                .buttonStyle(.bordered)
                .tint(ObsidianPalette.violet)
                .accessibilityLabel("Refresh profiles")
            }

            if profiles.isEmpty {
                Text("No profile folders yet. Import a .zip backup that contains Profiles/<id>/SGTA* or enter a Profile ID above before importing a raw SGTA* file.")
                    .font(.caption)
                    .foregroundStyle(ObsidianPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                VStack(spacing: 8) {
                    ForEach(profiles) { info in
                        Button(action: {
                            profileID = info.id
                            showToast("Profile ID set to \(info.id)")
                        }) {
                            HStack(spacing: 10) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .fill(ObsidianPalette.violet.opacity(0.15))
                                    Image(systemName: "person.fill")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(ObsidianPalette.violet)
                                }
                                .frame(width: 30, height: 30)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(info.id)
                                        .font(.system(.callout, design: .monospaced).weight(.bold))
                                        .foregroundStyle(.white)
                                    Text("\(info.saveCount) SGTA save file\(info.saveCount == 1 ? "" : "s")")
                                        .font(.caption)
                                        .foregroundStyle(ObsidianPalette.textSecondary)
                                }
                                Spacer(minLength: 4)
                                Text("USE ID")
                                    .font(.system(size: 9, weight: .heavy, design: .monospaced))
                                    .foregroundStyle(ObsidianPalette.violet)
                            }
                            .padding(10)
                            .background(ObsidianPalette.surfaceRaised, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(ObsidianPalette.border, lineWidth: 1))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .obsidianCard()
    }

    private var backupAndHelpCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            ConsoleCardHeader(
                icon: "questionmark.circle.fill",
                title: "Saving in Game & Diagnostics",
                subtitle: "How saves work and where logs live.",
                tint: ObsidianPalette.amber
            )
            Text("In game: open Phone > Quick Save, or Pause > Game > Save Game. GTA V writes saves inside the profile folder shown above.")
                .font(.caption)
                .foregroundStyle(ObsidianPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                Button(action: shareSaves) {
                    Label("Share Saves", systemImage: "square.and.arrow.up")
                        .font(.caption.weight(.bold))
                }
                .buttonStyle(.bordered)
                .tint(ObsidianPalette.cyan)

                Button(action: shareDiagnostics) {
                    Label("Share Logs", systemImage: "doc.text.magnifyingglass")
                        .font(.caption.weight(.bold))
                }
                .buttonStyle(.bordered)
                .tint(ObsidianPalette.amber)
            }
            Text("Startup and crash logs contain connection addresses and runtime errors, not game files.")
                .font(.caption2)
                .foregroundStyle(ObsidianPalette.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .obsidianCard()
    }

    private func refreshProfiles() {
        let fm = FileManager.default
        let keys: [URLResourceKey] = [.isDirectoryKey]
        let children = (try? fm.contentsOfDirectory(at: saveProfilesURL, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles])) ?? []
        var found: [SaveProfileInfo] = []
        for child in children {
            let isDirectory = (try? child.resourceValues(forKeys: Set(keys)).isDirectory) ?? false
            guard isDirectory else { continue }
            let name = child.lastPathComponent
            let bytes = Array(name.utf8)
            let valid = !bytes.isEmpty && bytes.count <= 64 && bytes.allSatisfy { byte in
                (byte >= 48 && byte <= 57) || (byte >= 65 && byte <= 90) || (byte >= 97 && byte <= 122) || byte == 95 || byte == 45
            }
            guard valid else { continue }
            let saves = (try? fm.contentsOfDirectory(atPath: child.path))?.filter { $0.hasPrefix("SGTA") }.count ?? 0
            found.append(SaveProfileInfo(id: name, saveCount: saves))
        }
        profiles = found.sorted { $0.id.localizedCaseInsensitiveCompare($1.id) == .orderedAscending }
    }

    private func copyDisplayPath() {
        UIPasteboard.general.string = displayFolderPath
        showToast("Save folder path copied")
    }

    private func showToast(_ message: String) {
        let token = UUID()
        toastToken = token
        withAnimation(.easeOut(duration: 0.16)) { toastMessage = message }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.7) {
            guard toastToken == token else { return }
            withAnimation(.easeIn(duration: 0.18)) { toastMessage = nil }
        }
    }
}

private struct SaveDataManagerSheet: View {
    let onClose: () -> Void

    var body: some View {
        NavigationView {
            SaveDataView()
                .toolbar {
                    ToolbarItem(placement: .navigationBarLeading) {
                        Button("Close", action: onClose)
                    }
                }
        }
        .navigationViewStyle(.stack)
        .preferredColorScheme(.dark)
    }
}

// MARK: - Multiplayer Settings

struct MultiplayerSettingsView: View {
    @ObservedObject var settings: Settings
    @State private var serverExpanded = false
    @State private var errorMessage: String?
    @State private var toastMessage: String?
    @State private var toastToken = UUID()

    var body: some View {
        ZStack {
            ConsoleBackground()
            ScrollView {
                VStack(spacing: 16) {
                    ScreenIntro(
                        icon: "person.2.fill",
                        title: "Multiplayer",
                        subtitle: "Host a private room, join with a room code, connect to the public lobby, or host over local Wi-Fi.",
                        tint: ObsidianPalette.violet
                    )

                    if let errorMessage {
                        ErrorBanner(message: errorMessage)
                    }

                    multiplayerToggleCard

                    if settings.multiplayer {
                        roomModeCard
                        if settings.roomMode == "create" {
                            createRoomCard
                        } else if settings.roomMode == "join" {
                            joinRoomCard
                        } else if settings.roomMode == "public" {
                            publicLobbyCard
                        } else {
                            lanHostCard
                        }
                        serverCard
                    }

                    audioCard

                    Text("Multiplayer settings are saved when you press Play or Resume. Room codes are not saved as your active server connection.")
                        .font(.caption)
                        .foregroundStyle(ObsidianPalette.textSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 12)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
                .frame(maxWidth: 900)
                .frame(maxWidth: .infinity)
            }
        }
        .navigationTitle("Multiplayer")
        .navigationBarTitleDisplayMode(.inline)
        .modifier(PersistedToastHost(message: toastMessage))
        .preferredColorScheme(.dark)
    }

    private var multiplayerToggleCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            ConsoleToggleRow(
                title: "Enable Multiplayer",
                caption: "Turn on to host, join, or connect to multiplayer rooms. Leave off for offline single-player and cheat codes.",
                isOn: $settings.multiplayer
            )
            if settings.multiplayer {
                HStack(spacing: 8) {
                    StatusPill(icon: "person.3.fill", text: "\(roomModeLabel) • up to \(settings.maxPlayers) players", tint: ObsidianPalette.violet)
                    if settings.roomMode != "lan" {
                        StatusPill(icon: "lock.shield.fill", text: "Cheats disabled online", tint: ObsidianPalette.amber)
                    }
                }
            }
        }
        .obsidianCard()
    }

    private var roomModeCard: some View {
        VStack(alignment: .leading, spacing: 11) {
            ConsoleCardHeader(
                icon: "rectangle.3.group.fill",
                title: "Room Type",
                subtitle: "Choose how you want to play with others.",
                tint: ObsidianPalette.violet
            )
            Picker("Room Mode", selection: $settings.roomMode) {
                Text("Create").tag("create")
                Text("Join").tag("join")
                Text("Public").tag("public")
                Text("LAN").tag("lan")
            }
            .pickerStyle(.segmented)
        }
        .obsidianCard()
    }

    private var createRoomCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            ConsoleCardHeader(
                icon: "plus.circle.fill",
                title: "Create Private Room",
                subtitle: "Share the room code and optional password with friends.",
                tint: ObsidianPalette.green
            )

            ChoiceRow(
                title: "Game Mode",
                options: [("Story Mode", 1), ("Sandbox (Free Roam)", 2)],
                selection: $settings.mode
            )
            Divider().overlay(ObsidianPalette.border)
            ChoiceRow(
                title: "Damage Rules",
                caption: settings.pvp ? "PvP On: players can damage each other." : "Peaceful Co-op: no friendly fire between players.",
                options: [("Peaceful (Co-op)", false), ("PvP Enabled", true)],
                selection: $settings.pvp
            )
            Divider().overlay(ObsidianPalette.border)
            ChoiceRow(
                title: "Max Players",
                caption: "Supports up to \(settings.maxPlayers) players in this room.",
                options: [("16 Players", 16), ("32 Players", 32), ("64 Players", 64)],
                selection: $settings.maxPlayers
            )
            Divider().overlay(ObsidianPalette.border)

            VStack(alignment: .leading, spacing: 7) {
                Text("ROOM CODE")
                    .font(.system(size: 9, weight: .heavy, design: .monospaced))
                    .tracking(1.0)
                    .foregroundStyle(ObsidianPalette.green)
                HStack(spacing: 8) {
                    Text(settings.formattedCreateCode)
                        .font(.system(.title2, design: .monospaced).weight(.heavy))
                        .foregroundStyle(ObsidianPalette.green)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(ObsidianPalette.green.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(ObsidianPalette.green.opacity(0.3), lineWidth: 1))
                        .fixedSize(horizontal: true, vertical: false)
                    Spacer(minLength: 4)
                    Button(action: {
                        settings.roomDigits = String(Int.random(in: 1000...9999))
                    }) {
                        Image(systemName: "arrow.clockwise")
                            .font(.caption.weight(.bold))
                            .padding(8)
                    }
                    .buttonStyle(.bordered)
                    .tint(ObsidianPalette.cyan)
                    .accessibilityLabel("Regenerate room code")
                    Button(action: {
                        UIPasteboard.general.string = settings.formattedCreateCode
                        showToast("Room code copied")
                    }) {
                        Label("Copy", systemImage: "doc.on.doc")
                            .font(.caption.weight(.bold))
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(ObsidianPalette.green)
                }
            }

            HStack(spacing: 9) {
                Image(systemName: settings.roomPass.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "lock.open.fill" : "lock.fill")
                    .foregroundStyle(ObsidianPalette.textSecondary)
                TextField("Room password (optional)", text: $settings.roomPass)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .foregroundStyle(.white)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(ObsidianPalette.surfaceRaised, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(ObsidianPalette.border, lineWidth: 1))

            HStack(spacing: 8) {
                Label(settings.mode == 1 ? "Story Mode" : "Sandbox", systemImage: "gamecontroller.fill")
                    .foregroundStyle(settings.mode == 1 ? ObsidianPalette.amber : ObsidianPalette.cyan)
                Text("•").foregroundStyle(ObsidianPalette.textTertiary)
                Label(settings.pvp ? "PvP On" : "Peaceful Co-op", systemImage: settings.pvp ? "burst.fill" : "shield.fill")
                    .foregroundStyle(settings.pvp ? ObsidianPalette.red : ObsidianPalette.green)
                Text("•").foregroundStyle(ObsidianPalette.textTertiary)
                Label(settings.roomPass.isEmpty ? "Open Room" : "Password", systemImage: settings.roomPass.isEmpty ? "lock.open" : "lock")
                    .foregroundStyle(ObsidianPalette.textSecondary)
            }
            .font(.caption.weight(.bold))
        }
        .obsidianCard()
    }

    private var joinRoomCard: some View {
        let clean = settings.normalizedJoinCode
        return VStack(alignment: .leading, spacing: 13) {
            ConsoleCardHeader(
                icon: "arrow.right.circle.fill",
                title: "Join Room",
                subtitle: "Enter the host's room code, for example SP-8621 or BX-5520.",
                tint: ObsidianPalette.cyan
            )
            VStack(alignment: .leading, spacing: 6) {
                TextField("Room code", text: $settings.joinCode)
                    .font(.system(.title3, design: .monospaced).weight(.bold))
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(ObsidianPalette.surfaceRaised, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(
                        clean.isEmpty ? ObsidianPalette.border : (settings.isValidJoinCode ? ObsidianPalette.green.opacity(0.65) : ObsidianPalette.red.opacity(0.65)),
                        lineWidth: 1
                    ))
                    .foregroundStyle(.white)
                if !clean.isEmpty && !settings.isValidJoinCode {
                    Text("Invalid room code. Use one starting with S or B, then P or X, a hyphen, and 4 digits (for example SP-8621).")
                        .font(.caption)
                        .foregroundStyle(ObsidianPalette.red)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if settings.isValidJoinCode {
                HStack(spacing: 8) {
                    Label(settings.mode == 1 ? "Story Mode" : "Sandbox", systemImage: "gamecontroller.fill")
                        .foregroundStyle(settings.mode == 1 ? ObsidianPalette.amber : ObsidianPalette.cyan)
                    Text("•").foregroundStyle(ObsidianPalette.textTertiary)
                    Label(settings.pvp ? "PvP On" : "Peaceful Co-op", systemImage: settings.pvp ? "burst.fill" : "shield.fill")
                        .foregroundStyle(settings.pvp ? ObsidianPalette.red : ObsidianPalette.green)
                    Spacer(minLength: 4)
                    Text("Auto-synced")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(ObsidianPalette.textSecondary)
                }
                .font(.caption.weight(.bold))
                .padding(10)
                .background(ObsidianPalette.green.opacity(0.10), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            } else {
                Text("Game mode (Story / Sandbox) and PvP rules sync automatically from the host's room code.")
                    .font(.caption)
                    .foregroundStyle(ObsidianPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 9) {
                Image(systemName: "lock.fill").foregroundStyle(ObsidianPalette.textSecondary)
                TextField("Room password (if required)", text: $settings.roomPass)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .foregroundStyle(.white)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(ObsidianPalette.surfaceRaised, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(ObsidianPalette.border, lineWidth: 1))

            Text("PvP rules and game mode are controlled by the room host.")
                .font(.caption)
                .foregroundStyle(ObsidianPalette.amber)
        }
        .obsidianCard()
        .onChange(of: settings.joinCode) { value in
            settings.parseJoinCode(value)
        }
    }

    private var publicLobbyCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            ConsoleCardHeader(
                icon: "globe.americas.fill",
                title: "Public Lobby",
                subtitle: "Connect to the public lobby. Peaceful mode is enabled by default.",
                tint: ObsidianPalette.green
            )
            ChoiceRow(
                title: "Public Game Mode",
                options: [("Story Mode Public", 1), ("Sandbox Public", 2)],
                selection: $settings.mode
            )
            Label("Public Server • Singapore • 32 / 64 players per room", systemImage: "server.rack")
                .font(.caption.weight(.semibold))
                .foregroundStyle(ObsidianPalette.green)
        }
        .obsidianCard()
    }

    private var lanHostCard: some View {
        let addresses = localIPs()
        return VStack(alignment: .leading, spacing: 12) {
            ConsoleCardHeader(
                icon: "wifi.router.fill",
                title: "LAN Host",
                subtitle: "Host a room over local Wi-Fi for up to \(settings.maxPlayers) players.",
                tint: ObsidianPalette.amber
            )
            ChoiceRow(
                title: "LAN Game Mode",
                options: [("Story Mode", 1), ("Sandbox", 2)],
                selection: $settings.mode
            )
            VStack(alignment: .leading, spacing: 6) {
                Text("CONNECT VIA")
                    .font(.system(size: 9, weight: .heavy, design: .monospaced))
                    .tracking(1.0)
                    .foregroundStyle(ObsidianPalette.amber)
                Text(addresses.joined(separator: " or "))
                    .font(.system(.callout, design: .monospaced).weight(.bold))
                    .foregroundStyle(.white)
                    .textSelection(.enabled)
                Text(addresses == ["?"] ? "Connect this device to Wi-Fi, then reopen this screen to see its local address." : "Friends on the same Wi-Fi network can connect using this address.")
                    .font(.caption)
                    .foregroundStyle(ObsidianPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                if addresses != ["?"] {
                    Button(action: {
                        UIPasteboard.general.string = addresses.joined(separator: ",")
                        showToast("Local address copied")
                    }) {
                        Label("Copy Address", systemImage: "doc.on.doc")
                            .font(.caption.weight(.bold))
                    }
                    .buttonStyle(.bordered)
                    .tint(ObsidianPalette.amber)
                }
            }
        }
        .obsidianCard()
    }

    private var serverCard: some View {
        CollapsibleCard(
            icon: "server.rack",
            title: "Server (Advanced)",
            subtitle: "Multiplayer server address used for online rooms.",
            tint: ObsidianPalette.textSecondary,
            expanded: $serverExpanded
        ) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 9) {
                    Image(systemName: "network").foregroundStyle(ObsidianPalette.textSecondary)
                    TextField("18.143.103.253", text: $settings.server)
                        .keyboardType(.numbersAndPunctuation)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .foregroundStyle(.white)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(ObsidianPalette.surfaceRaised, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(ObsidianPalette.border, lineWidth: 1))
                Label("Public Singapore Server (32 / 64 players)", systemImage: "circle.fill")
                    .font(.caption)
                    .foregroundStyle(ObsidianPalette.textSecondary)
            }
        }
    }

    private var audioCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            ConsoleCardHeader(
                icon: "speaker.wave.2.fill",
                title: "Audio & Offline",
                subtitle: "Sound and single-player behavior.",
                tint: ObsidianPalette.cyan
            )
            ConsoleToggleRow(
                title: "Mute Game Audio",
                caption: "Silences music, radio, and sound effects.",
                isOn: $settings.mute
            )
            Text(settings.multiplayer ? "Cheat codes are disabled while Multiplayer is enabled because they only work in offline single-player." : "Cheat codes are available offline. Open the Cheat Menu from the Home screen.")
                .font(.caption)
                .foregroundStyle(ObsidianPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .obsidianCard()
    }

    private var roomModeLabel: String {
        switch settings.roomMode {
        case "join": return "Join Room"
        case "public": return "Public Lobby"
        case "lan": return "LAN Host"
        default: return "Create Room"
        }
    }

    private func showToast(_ message: String) {
        let token = UUID()
        toastToken = token
        withAnimation(.easeOut(duration: 0.16)) { toastMessage = message }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
            guard toastToken == token else { return }
            withAnimation(.easeIn(duration: 0.18)) { toastMessage = nil }
        }
    }
}

// MARK: - Display Link & Native Hooks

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
        let top = presenter
        func presentWhenReady(_ controller: UIViewController) {
            if let current = top.presentedViewController {
                current.dismiss(animated: true) {
                    top.present(controller, animated: true)
                }
            } else {
                DispatchQueue.main.async {
                    top.present(controller, animated: true)
                }
            }
        }

        let alert = UIAlertController(title: "APEX OS Menu", message: nil, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Resume", style: .cancel))

        alert.addAction(UIAlertAction(title: "Edit HUD Layout", style: .default, handler: { _ in
            weak var editorHost: UIViewController?
            let rootView = HUDEditorView(settings: Settings(), onClose: {
                editorHost?.dismiss(animated: true)
            })
            let host = UIHostingController(rootView: rootView)
            editorHost = host
            host.modalPresentationStyle = .fullScreen
            presentWhenReady(host)
        }))

        let isMp = muguet_is_multiplayer()
        if !isMp {
            alert.addAction(UIAlertAction(title: "Cheat Menu", style: .default, handler: { _ in
                weak var cheatHost: UIViewController?
                let rootView = CheatMenuView(onApply: { code in
                    code.withCString { muguet_apply_cheat($0) }
                }, onClose: {
                    cheatHost?.dismiss(animated: true)
                })
                let host = UIHostingController(rootView: rootView)
                cheatHost = host
                host.modalPresentationStyle = .formSheet
                presentWhenReady(host)
            }))
        }

        alert.addAction(UIAlertAction(title: "Save Data Manager", style: .default, handler: { _ in
            weak var saveHost: UIViewController?
            let host = UIHostingController(rootView: SaveDataManagerSheet(onClose: {
                saveHost?.dismiss(animated: true)
            }))
            saveHost = host
            host.modalPresentationStyle = .fullScreen
            presentWhenReady(host)
        }))

        alert.addAction(UIAlertAction(title: "Settings", style: .default, handler: { _ in
            weak var sheet: UIViewController?
            let host = UIHostingController(rootView: LauncherView(isOverlay: true, play: {
                sheet?.dismiss(animated: true)
                muguet_reload_settings()
            }))
            sheet = host
            host.modalPresentationStyle = .fullScreen
            host.isModalInPresentation = true
            presentWhenReady(host)
        }))

        alert.addAction(UIAlertAction(title: "Reset Safe Graphics (Fix Black Screen)", style: .destructive, handler: { _ in
            let settings = Settings()
            do {
                try settings.applySafeGraphicsReset()
            } catch {
                resetGraphicsSettings()
            }
        }))

        alert.addAction(UIAlertAction(title: "Exit App", style: .destructive, handler: { _ in
            exit(0)
        }))

        top.present(alert, animated: true)
    }
}

func resetGraphicsSettings() {
    let folder = documentsURL.appendingPathComponent("saves", isDirectory: true)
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
    let folder = documentsURL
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
    let folder = documentsURL.appendingPathComponent("saves", isDirectory: true)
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
