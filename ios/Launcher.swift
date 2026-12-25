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
    @Published var fps = 30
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
    @Published var deepOptimization = true
    @Published var maxPlayers = 32

    // Granular in-game graphics options.
    @Published var shadowQuality = 1
    @Published var shadowDistance = 0.5
    @Published var reflectionQuality = 1
    @Published var grassQuality = 0
    @Published var waterQuality = 0
    @Published var particleQuality = 0
    @Published var postFx = 0
    @Published var anisotropicFiltering = 0
    @Published var fxaa = true
    @Published var cityDensity = 0.0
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

    /// Conservative low profile for A13 / iPhone 11 Pro-class devices.
    func applyLowPreset() throws {
        fps = 30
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
        promotionSync = false
        try save()
        muguet_reload_settings()
    }

    /// High profile is demanding and may thermal-throttle on A13 devices.
    func applyHighPreset() throws {
        fps = 60
        scale = 0.75
        textures = 1
        shadowQuality = 3
        shadowDistance = 1.0
        reflectionQuality = 3
        grassQuality = 2
        waterQuality = 2
        particleQuality = 2
        postFx = 2
        anisotropicFiltering = 8
        fxaa = true
        cityDensity = 0.5
        pedDensity = 0.5
        distanceScaling = 0.0
        deepOptimization = false
        promotionSync = false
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
@_silgen_name("muguet_scan_game_folder")
func muguet_scan_game_folder(_ progress: @convention(c) (UInt64, UInt64, UnsafePointer<CChar>?) -> Void) -> Bool
@_silgen_name("muguet_cancel_game_scan")
func muguet_cancel_game_scan()
@_silgen_name("muguet_game_scan_result")
func muguet_game_scan_result() -> UnsafePointer<CChar>?
@_silgen_name("muguet_check_mods")
func muguet_check_mods() -> UnsafePointer<CChar>?

// MARK: - Game data folder scan models

struct FolderIssue: Codable, Equatable {
    let kind: String
    let path: String
    let expectedLocation: String
    let reason: String
    let action: String
    let expectedBytes: UInt64?
    let actualBytes: UInt64?
}

struct FolderReport: Codable, Equatable {
    let state: String
    let path: String
    let displayPath: String
    let relativePath: String
    let layout: String
    let manifestOk: Bool
    let shadersOk: Bool
    let filesVerified: Int
    let totalBytes: UInt64
    let build: String?
    let verifiedResources: [String]
    let issue: FolderIssue?
    let candidates: Int
    let message: String

    var isReady: Bool { state == "ready" }
    var isIncomplete: Bool { state == "incomplete" }
    var isMissing: Bool { state == "missing" }

    var statusLabel: String {
        switch state {
        case "ready": return "DATA READY"
        case "incomplete": return "DATA INCOMPLETE"
        case "missing": return "DATA MISSING"
        default: return "SCANNING"
        }
    }
}

private final class ScanProgressSink {
    static let shared = ScanProgressSink()
    var handler: ((UInt64, UInt64, String) -> Void)?
}

private func apexScanProgressCallback(_ done: UInt64, _ total: UInt64, _ label: UnsafePointer<CChar>?) {
    let text = label.map { String(cString: $0) } ?? ""
    ScanProgressSink.shared.handler?(done, total, text)
}

final class FolderScanner: ObservableObject {
    static let shared = FolderScanner()
    @Published var report: FolderReport?
    @Published var scanning = false
    @Published var progress: Double?
    @Published var progressLabel = ""
    @Published var lastScan: Date?
    @Published var error: String?
    private var cancelRequested = false
    private var lastProgressPaint = 0.0

    /// Scans On My iPhone › APEX OS asynchronously. Rust inspects directory and
    /// manifest metadata only; progress and cancellation arrive through callbacks.
    func scan() {
        DispatchQueue.main.async {
            guard !self.scanning else { return }
            self.scanning = true
            self.cancelRequested = false
            self.error = nil
            self.progress = 0
            self.progressLabel = "Looking for game folders"
            ScanProgressSink.shared.handler = { [weak self] done, total, label in
                let fraction = total > 0 ? Double(done) / Double(total) : 0
                DispatchQueue.main.async {
                    guard let self, self.scanning else { return }
                    let now = ProcessInfo.processInfo.systemUptime
                    guard label != self.progressLabel || now - self.lastProgressPaint >= 0.08 || done >= total else { return }
                    self.lastProgressPaint = now
                    self.progressLabel = label
                    self.progress = max(0, min(1, fraction))
                }
            }
            DispatchQueue.global(qos: .userInitiated).async {
                let started = muguet_scan_game_folder(apexScanProgressCallback)
                let jsonText = muguet_game_scan_result().map { String(cString: $0) }
                DispatchQueue.main.async {
                    ScanProgressSink.shared.handler = nil
                    let wasCancelled = self.cancelRequested
                    self.scanning = false
                    self.progress = nil
                    self.progressLabel = ""
                    if wasCancelled { return }
                    guard started else {
                        self.error = "A folder scan is already running."
                        return
                    }
                    guard let jsonText, let data = jsonText.data(using: .utf8) else {
                        self.error = "The folder scan did not return a result."
                        return
                    }
                    do {
                        let parsed = try JSONDecoder().decode(FolderReport.self, from: data)
                        if parsed.state == "cancelled" { return }
                        self.report = parsed
                        self.lastScan = Date()
                        self.error = nil
                        Importer.shared.ready = parsed.isReady && muguet_game_ready()
                    } catch {
                        self.error = "Could not read the folder scan result: \(error.localizedDescription)"
                    }
                }
            }
        }
    }

    func cancel() {
        DispatchQueue.main.async {
            guard self.scanning else { return }
            self.cancelRequested = true
            muguet_cancel_game_scan()
            self.progressLabel = "Cancelling scan…"
        }
    }
}

// MARK: - Mods inspection models (read-only)

struct ModItem: Codable, Identifiable, Equatable {
    let name: String
    let relativePath: String
    let kind: String
    let status: String
    let sizeBytes: UInt64
    let message: String
    var id: String { relativePath }
}

struct ModsReport: Codable, Equatable {
    let folder: String
    let exists: Bool
    let totalFiles: Int
    let totalBytes: UInt64
    let items: [ModItem]
    let mountingAvailable: Bool
    let summary: String
}

final class ModsScanner: ObservableObject {
    static let shared = ModsScanner()
    @Published var report: ModsReport?
    @Published var busy = false
    @Published var error: String?

    /// Runs the Rust metadata-only inspection of Documents/Mods on a worker queue.
    func scan() {
        DispatchQueue.main.async {
            guard !self.busy else { return }
            self.busy = true
            self.error = nil
        }
        DispatchQueue.global(qos: .userInitiated).async {
            let jsonText = muguet_check_mods().map { String(cString: $0) }
            var parsed: ModsReport?
            var message: String?
            if let jsonText, let data = jsonText.data(using: .utf8) {
                do {
                    parsed = try JSONDecoder().decode(ModsReport.self, from: data)
                } catch {
                    message = "Could not read the mod inspection result: \(error.localizedDescription)"
                }
            } else {
                message = "Mod inspection did not return a result."
            }
            DispatchQueue.main.async {
                self.busy = false
                if let parsed {
                    self.report = parsed
                    self.error = nil
                } else {
                    self.error = message
                }
            }
        }
    }
}

// MARK: - Game data importer

final class Importer: ObservableObject {
    static let shared = Importer()
    // Only a completed folder scan marks data accepted; game_ready() alone
    // checks presence, not the full manifest and shader validation.
    @Published var ready = false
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
            var preflightMessage: String?
            NSFileCoordinator(filePresenter: nil).coordinate(readingItemAt: url, options: [], error: &coordinationError) { localURL in
                let kind = GameArchiveInspector.kind(of: localURL)
                if kind == .rar5 {
                    preflightMessage = "This file is a RAR5 archive named .zip, not a ZIP archive. APEX-OS cannot unpack RAR5 on-device. Extract it on a computer with a RAR5-capable tool, copy the extracted data and b folders into APEX OS › game, then tap Rescan Files Folder."
                    return
                }
                if kind == .unknown {
                    preflightMessage = "This file does not start with a ZIP archive signature. Choose the complete game data .zip archive."
                    return
                }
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
            } else if let preflightMessage {
                message = preflightMessage
            } else if let rustMessage, !rustMessage.isEmpty {
                message = rustMessage
            } else {
                message = "The archive could not be read. Make sure it is a complete game data .zip and try again."
            }
            DispatchQueue.main.async {
                self.progress = nil
                if let message {
                    self.ready = false
                    self.error = "Import failed: \(message)"
                } else {
                    self.ready = false
                    self.error = nil
                    FolderScanner.shared.scan()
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

private enum ControlIcon {
    static func asset(for id: Int, inVehicle: Bool = false) -> String? {
        switch id {
        case 0: return inVehicle ? "icon_gas" : "icon_fire"
        case 1: return inVehicle ? "icon_brake" : "icon_aim"
        case 2: return inVehicle ? "icon_handbrake" : "icon_jump"
        case 3: return "icon_enter_exit"
        case 4: return inVehicle ? "icon_horn" : "icon_reload"
        case 5: return "icon_weapons"
        case 6: return inVehicle ? "icon_radio" : "icon_cover"
        case 7: return inVehicle ? "icon_look_back" : "icon_crouch"
        case 8: return "icon_camera"
        case 9: return "icon_settings"
        case 10: return "icon_pause"
        case 11: return "icon_phone"
        case 12: return "icon_prompt_option"
        case 13: return "icon_switch_character"
        case 14: return "icon_look"
        case 15: return "icon_fire"
        case 17: return "icon_tab_left"
        case 18: return "icon_left"
        case 19: return "icon_up"
        case 20: return "icon_down"
        case 21: return "icon_right"
        case 22: return "icon_accept"
        case 23: return "icon_back"
        case 24: return "icon_tab_right"
        default: return nil
        }
    }
}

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

                if let asset = ControlIcon.asset(for: def.id) {
                    Image(asset)
                        .resizable()
                        .scaledToFit()
                        .frame(width: diameter * 0.58, height: diameter * 0.58)
                        .opacity(0.95)
                } else {
                    Text(def.label)
                        .font(.system(size: max(8, min(16, radius * 0.42)), weight: .bold))
                        .foregroundColor(Color.white.opacity(0.95))
                        .multilineTextAlignment(.center)
                }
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
    @ObservedObject private var scanner = FolderScanner.shared
    @ObservedObject private var dropDrive = DropDriveDownloadStore.shared
    @Environment(\.scenePhase) private var scenePhase
    @State private var error: String?
    @State private var picking = false
    @State private var showingCheatSheet = false
    @State private var showingDropDrive = false
    @State private var storageText = "Checking storage…"
    @State private var storageIcon = "internaldrive"
    @State private var storageTint = ObsidianPalette.textSecondary
    var isOverlay: Bool = false
    let play: () -> Void

    private var hasGameCode: Bool { muguet_has_game_code() }
    private var dataReady: Bool { scanner.report?.isReady == true }
    private var canPlay: Bool { dataReady && hasGameCode && importer.progress == nil && !scanner.scanning }
    private var onlineCheatsBlocked: Bool { s.multiplayer }

    /// GET → SETUP → READY: READY is only reached when a completed folder
    /// scan accepted the extracted files and the loader also accepts them.
    /// SETUP is active while downloading, unpacking, scanning or when a
    /// download/partial archive exists but has not yet been validated.
    private var gameStage: GameFileStage {
        if dataReady && importer.ready && !scanner.scanning { return .ready }
        if dropDrive.isActive || dropDrive.phase == .downloading || importer.progress != nil || scanner.scanning {
            return .setup
        }
        return .get
    }

    private var dataStatusText: String {
        if scanner.scanning { return "SCANNING FILES FOLDER" }
        guard let report = scanner.report else { return "DATA NOT CHECKED" }
        switch report.state {
        case "ready": return "DATA READY"
        case "incomplete": return "DATA INCOMPLETE"
        case "missing": return "DATA MISSING"
        default: return "DATA NOT CHECKED"
        }
    }

    private var dataStatusIcon: String {
        if scanner.scanning { return "arrow.triangle.2.circlepath" }
        guard let report = scanner.report else { return "questionmark.circle.fill" }
        switch report.state {
        case "ready": return "checkmark.circle.fill"
        case "incomplete": return "exclamationmark.triangle.fill"
        case "missing": return "xmark.circle.fill"
        default: return "questionmark.circle.fill"
        }
    }

    private var dataStatusTint: Color {
        if scanner.scanning { return ObsidianPalette.cyan }
        guard let report = scanner.report else { return ObsidianPalette.textSecondary }
        switch report.state {
        case "ready": return ObsidianPalette.green
        case "incomplete": return ObsidianPalette.amber
        case "missing": return ObsidianPalette.red
        default: return ObsidianPalette.textSecondary
        }
    }

    private var playDisabledReason: String? {
        if scanner.scanning { return "Scanning On My iPhone › APEX OS for game data…" }
        if let report = scanner.report {
            if report.state == "missing" {
                return "DATA MISSING. Copy the extracted data and b folders into On My iPhone › APEX OS › game (or another supported layout), then tap Rescan Files Folder."
            }
            if report.state == "incomplete" {
                if let issue = report.issue {
                    return "DATA INCOMPLETE: \(issue.reason) Expected at \(issue.expectedLocation). \(issue.action)"
                }
                return "DATA INCOMPLETE. \(report.message)"
            }
            if report.state != "ready" {
                return "Game data has not passed validation yet. Tap Rescan Files Folder."
            }
        } else if let scanError = scanner.error {
            return "Folder scan failed: \(scanError)"
        } else {
            return "Waiting for the Files folder scan. Tap Rescan Files Folder."
        }
        if !hasGameCode {
            return "This build has no embedded game code. Build it with ./make-ios.sh <game.zip> using game code you are authorized to use."
        }
        if importer.progress != nil {
            return "A ZIP import is in progress."
        }
        return nil
    }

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
                        if let error {
                            ErrorBanner(message: error)
                        }
                        modeAndPlayCard
                        gameDataCard
                        gameFileSharingCard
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
        .onAppear {
            refreshStorage()
            dropDrive.resumeSetupIfReady()
            if !scanner.scanning { scanner.scan() }
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active {
                refreshStorage()
                dropDrive.resumeSetupIfReady()
                if !scanner.scanning { scanner.scan() }
            }
        }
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
        .sheet(isPresented: $showingDropDrive) {
            DropDriveBrowserSheet(store: dropDrive)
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
                    icon: dataStatusIcon,
                    text: dataStatusText,
                    tint: dataStatusTint
                )
                StatusPill(
                    icon: importer.ready ? "checkmark.circle.fill" : (scanner.scanning ? "hourglass" : "exclamationmark.triangle.fill"),
                    text: importer.ready ? "DATA ACCEPTED BY LOADER" : (scanner.scanning ? "LOADER CHECK PENDING" : "LOADER DATA MISSING"),
                    tint: importer.ready ? ObsidianPalette.green : ObsidianPalette.amber
                )
                StatusPill(
                    icon: hasGameCode ? "cpu.fill" : "cpu",
                    text: hasGameCode ? "GAME CODE EMBEDDED" : "GAME CODE MISSING",
                    tint: hasGameCode ? ObsidianPalette.green : ObsidianPalette.amber
                )
                StatusPill(
                    icon: s.multiplayer ? "wifi" : "wifi.slash",
                    text: s.multiplayer ? "ONLINE" : "OFFLINE",
                    tint: s.multiplayer ? ObsidianPalette.violet : ObsidianPalette.textSecondary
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

    private func byteLabel(_ bytes: UInt64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useGB, .useMB, .useKB]
        formatter.countStyle = .file
        formatter.includesUnit = true
        return formatter.string(fromByteCount: Int64(clamping: bytes))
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

    private func infoRow(_ label: String, _ value: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(label)
                .font(.caption.weight(.semibold))
                .foregroundStyle(ObsidianPalette.textSecondary)
                .frame(width: 118, alignment: .leading)
            Text(value)
                .font(.caption.monospaced())
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }

    private func detailLine(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label.uppercased())
                .font(.system(size: 9, weight: .heavy, design: .monospaced))
                .tracking(0.8)
                .foregroundStyle(ObsidianPalette.textSecondary)
            Text(value)
                .font(.caption)
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func validationSummary(_ report: FolderReport) -> String {
        switch report.state {
        case "ready":
            return "Passed: manifest, every listed game file, and shader pack"
        case "incomplete":
            return report.manifestOk
                ? "Manifest verified; shader pack or required check failed"
                : "Manifest or game file verification failed"
        case "missing":
            return "No extracted game folder with a valid manifest and shader pack was found"
        default:
            return "Not validated"
        }
    }

    private var gameDataCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            ConsoleCardHeader(
                icon: "externaldrive.fill",
                title: "Game Data",
                subtitle: "GET, SETUP and READY. Use the recommended DropDrive source or bring your own archive or extracted folder; Play unlocks only after manifest, file and shader validation passes.",
                tint: ObsidianPalette.cyan
            )

            gameStageIndicator
            stageGetSection
            stageSetupSection
            stageReadySection

            if scanner.scanning {
                VStack(alignment: .leading, spacing: 8) {
                    if let progress = scanner.progress {
                        ProgressView(value: progress)
                            .tint(ObsidianPalette.cyan)
                    } else {
                        ProgressView()
                            .tint(ObsidianPalette.cyan)
                    }
                    HStack(spacing: 10) {
                        Text(scanner.progressLabel.isEmpty ? "Scanning Files folder…" : scanner.progressLabel)
                            .font(.caption.monospacedDigit().weight(.semibold))
                            .foregroundStyle(.white)
                            .lineLimit(2)
                        Spacer(minLength: 0)
                        Button(action: { scanner.cancel() }) {
                            Label("Cancel", systemImage: "xmark.circle")
                                .font(.caption.weight(.bold))
                        }
                        .buttonStyle(.bordered)
                        .tint(ObsidianPalette.red)
                    }
                }
                .padding(12)
                .background(ObsidianPalette.surfaceRaised, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            if let scanError = scanner.error {
                ErrorBanner(message: scanError)
            }

            if let report = scanner.report {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        StatusPill(icon: dataStatusIcon, text: report.statusLabel, tint: dataStatusTint)
                        if let build = report.build {
                            StatusPill(icon: "hammer.fill", text: "BUILD \(build)", tint: ObsidianPalette.cyan)
                        }
                        Spacer(minLength: 0)
                    }
                    infoRow("Status", report.statusLabel)
                    if report.path.isEmpty {
                        infoRow("Folder", "Not found in On My iPhone › APEX OS")
                    } else {
                        infoRow("Folder", report.displayPath)
                        infoRow("Layout", report.layout == "root" ? "manifest.json at extracted folder root" : "data/ folder inside extracted game folder")
                    }
                    infoRow("Validation", validationSummary(report))
                    infoRow("Files verified", "\(report.filesVerified)")
                    infoRow("Total size", byteLabel(report.totalBytes))
                    infoRow("Free storage", storageText)
                    infoRow("Checksums", "No trustworthy whole-file checksum is published by DropDrive; readiness uses the manifest, file sizes and required shader pack checks in the scanner.")

                    if !report.verifiedResources.isEmpty {
                        VStack(alignment: .leading, spacing: 5) {
                            Text("VERIFIED RESOURCES")
                                .font(.system(size: 9, weight: .heavy, design: .monospaced))
                                .tracking(1.0)
                                .foregroundStyle(ObsidianPalette.textSecondary)
                            ForEach(report.verifiedResources, id: \.self) { item in
                                Label(item, systemImage: "checkmark.seal.fill")
                                    .font(.caption.monospaced())
                                    .foregroundStyle(ObsidianPalette.green)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }

                    if let issue = report.issue {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(report.isMissing ? "FILES FOLDER INSTRUCTIONS" : "FIRST ISSUE FOUND")
                                .font(.system(size: 10, weight: .heavy, design: .monospaced))
                                .tracking(1.0)
                                .foregroundStyle(report.isMissing ? ObsidianPalette.red : ObsidianPalette.amber)
                            detailLine("Problem", issue.reason)
                            detailLine("Resource", issue.path)
                            detailLine("Expected location", issue.expectedLocation)
                            if let expected = issue.expectedBytes {
                                detailLine("Expected size", "\(expected) bytes")
                            }
                            if let actual = issue.actualBytes {
                                detailLine("Found size", "\(actual) bytes")
                            }
                            detailLine("Corrective action", issue.action)
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background((report.isMissing ? ObsidianPalette.red : ObsidianPalette.amber).opacity(0.10), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke((report.isMissing ? ObsidianPalette.red : ObsidianPalette.amber).opacity(0.35), lineWidth: 1))
                    }

                    Text(report.message)
                        .font(.caption)
                        .foregroundStyle(ObsidianPalette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(12)
                .background(ObsidianPalette.surfaceRaised, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            VStack(spacing: 9) {
                Button(action: { scanner.scan() }) {
                    HStack(spacing: 8) {
                        Image(systemName: "arrow.clockwise")
                        Text(scanner.scanning ? "Scanning Files Folder…" : "Rescan Files Folder")
                            .font(.headline.weight(.bold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
                }
                .buttonStyle(.borderedProminent)
                .tint(ObsidianPalette.cyan)
                .controlSize(.large)
                .disabled(scanner.scanning)

                Button(action: { picking = true }) {
                    HStack(spacing: 8) {
                        Image(systemName: "square.and.arrow.down.fill")
                        Text("Import game data .zip")
                            .font(.subheadline.weight(.bold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
                }
                .buttonStyle(.bordered)
                .tint(ObsidianPalette.cyan)
                .controlSize(.large)
                .disabled(scanner.scanning || importer.progress != nil)
            }

            if let p = importer.progress {
                VStack(alignment: .leading, spacing: 6) {
                    ProgressView(value: p)
                        .tint(ObsidianPalette.cyan)
                    Text("Importing… \(Int((p * 100).rounded())) %")
                        .font(.callout.monospacedDigit().weight(.semibold))
                        .foregroundStyle(.white)
                }
            }
            if let e = importer.error {
                ErrorBanner(message: e)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("EXACT FILES INSTRUCTIONS")
                    .font(.system(size: 10, weight: .heavy, design: .monospaced))
                    .tracking(1.0)
                    .foregroundStyle(ObsidianPalette.amber)
                Text("1. On a computer, extract your complete compatible game archive.\n2. Open Files › On My iPhone › APEX OS.\n3. Copy the extracted data folder and b folder into On My iPhone › APEX OS › game (recommended), or directly into On My iPhone › APEX OS. Both data/manifest.json and b/<build>/shaders/index.json are required.\n4. Return to APEX OS. The folder is rescanned automatically when the app becomes active, or tap Rescan Files Folder.")
                    .font(.caption)
                    .foregroundStyle(ObsidianPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Supported layouts: APEX OS/game/data/manifest.json; APEX OS/data/manifest.json; APEX OS/<any immediate child folder>/data/manifest.json; or manifest.json at the extracted folder root. The b/<build>/shaders folder must sit beside data. ZIP files are not auto-detected; use Import game data .zip instead.")
                    .font(.caption)
                    .foregroundStyle(ObsidianPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Divider().overlay(ObsidianPalette.border)
                Text("Storage: installed game data needs about 21 GB. Extracting on-device temporarily needs about 42 GB free (archive plus extracted files). Extracting on a computer first needs about 21 GB on-device. The DropDrive download is saved to APEX OS › Downloads and is never overwritten by a second download.")
                    .font(.caption)
                    .foregroundStyle(ObsidianPalette.amber.opacity(0.9))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
            .background(ObsidianPalette.surfaceRaised, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .obsidianCard()
    }

    private var gameStageIndicator: some View {
        HStack(spacing: 8) {
            ForEach([GameFileStage.get, GameFileStage.setup, GameFileStage.ready], id: \.rawValue) { stage in
                let state = stageState(stage)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 5) {
                        Image(systemName: state.icon)
                        Text("STAGE \(stage.rawValue) • \(stage.title)")
                            .font(.system(size: 10, weight: .heavy, design: .monospaced))
                            .tracking(0.5)
                    }
                    .foregroundStyle(state.tint)
                    Text(stage.caption)
                        .font(.caption2)
                        .foregroundStyle(ObsidianPalette.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                .padding(9)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(state.tint.opacity(0.10), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(state.tint.opacity(0.35), lineWidth: 1))
            }
        }
    }

    private func stageState(_ stage: GameFileStage) -> (icon: String, tint: Color) {
        if stage.rawValue < gameStage.rawValue {
            return ("checkmark.circle.fill", ObsidianPalette.green)
        }
        if stage.rawValue == gameStage.rawValue {
            switch stage {
            case .get: return ("circle.dashed", ObsidianPalette.cyan)
            case .setup: return ("arrow.down.circle.fill", ObsidianPalette.amber)
            case .ready: return ("checkmark.seal.fill", ObsidianPalette.green)
            }
        }
        return ("circle", ObsidianPalette.textTertiary)
    }

    private var stageGetSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 7) {
                Text("STAGE 1 • GET")
                    .font(.system(size: 10, weight: .heavy, design: .monospaced))
                    .tracking(1.0)
                    .foregroundStyle(ObsidianPalette.cyan)
                Spacer(minLength: 0)
                StatusPill(icon: "star.fill", text: "RECOMMENDED: DROPDRIVE", tint: ObsidianPalette.cyan)
            }
            Text("DropDrive • mirror.zip • 19.91 GB")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.white)
            Text("Opens the supplied DropDrive page in APEX-OS's integrated download browser. The link is a landing page protected by an in-page proof-of-work check, not a direct file; the verified archive is downloaded into APEX-OS › Downloads. DropDrive currently publishes a RAR5 archive named mirror.zip.")
                .font(.caption)
                .foregroundStyle(ObsidianPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: { showingDropDrive = true }) {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.down.circle.fill")
                    Text("DOWNLOAD FROM DROPDRIVE")
                        .font(.subheadline.weight(.bold))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4)
            }
            .buttonStyle(.borderedProminent)
            .tint(ObsidianPalette.cyan)
            .controlSize(.large)
            .disabled(importer.progress != nil)
            Label("Alternative sources: Import game data .zip from Files below, or copy an extracted data + b folder into APEX OS › game and tap Rescan Files Folder.", systemImage: "folder.fill")
                .font(.caption)
                .foregroundStyle(ObsidianPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Text("Storage: the DropDrive download needs about 19.91 GB free in APEX-OS storage. On-device extraction of a compatible ZIP needs additional free space. Incomplete or unvalidated data never unlocks Play.")
                .font(.caption2)
                .foregroundStyle(ObsidianPalette.amber.opacity(0.9))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .background(ObsidianPalette.surfaceRaised, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var stageSetupSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 7) {
                Text("STAGE 2 • SETUP")
                    .font(.system(size: 10, weight: .heavy, design: .monospaced))
                    .tracking(1.0)
                    .foregroundStyle(ObsidianPalette.amber)
                Spacer(minLength: 0)
                if dropDrive.isDownloading || importer.progress != nil || scanner.scanning {
                    StatusPill(icon: "gearshape.2.fill", text: "WORKING", tint: ObsidianPalette.amber)
                }
            }
            Text("Getting your game files... Downloading and unpacking.")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
            switch dropDrive.phase {
            case .downloading:
                ProgressView(value: dropDrive.progress)
                    .tint(ObsidianPalette.cyan)
                Text("Downloading \(DropDriveDownloadStore.bytesText(dropDrive.receivedBytes)) of \(DropDriveDownloadStore.bytesText(dropDrive.expectedBytes)) (\(Int((dropDrive.progress * 100).rounded())) %)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.white)
                HStack(spacing: 8) {
                    Button(action: { showingDropDrive = true }) {
                        Label("Show Download", systemImage: "safari.fill")
                    }
                    .buttonStyle(.bordered)
                    .tint(ObsidianPalette.cyan)
                    Button(role: .destructive, action: { dropDrive.cancelActiveDownload() }) {
                        Label("Cancel", systemImage: "xmark.circle")
                    }
                    .buttonStyle(.bordered)
                }
                .font(.caption.weight(.bold))
            case .paused:
                Text(dropDrive.stateMessage)
                    .font(.caption)
                    .foregroundStyle(ObsidianPalette.amber)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    Button(action: { showingDropDrive = true }) {
                        Label("Resume Download", systemImage: "play.circle.fill")
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(ObsidianPalette.cyan)
                    Button(role: .destructive, action: { dropDrive.discardPartialDownload() }) {
                        Label("Delete Partial", systemImage: "trash")
                    }
                    .buttonStyle(.bordered)
                    .disabled(importer.progress != nil)
                }
                .font(.caption.weight(.bold))
            case .downloaded:
                Label("Download complete • \(dropDrive.destinationName ?? GameFileSource.expectedFileName) • \(DropDriveDownloadStore.bytesText(dropDrive.receivedBytes)) • \(dropDrive.archiveKind.label)", systemImage: "checkmark.circle.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(ObsidianPalette.green)
                    .fixedSize(horizontal: false, vertical: true)
                if dropDrive.archiveKind == .zip {
                    if let p = importer.progress {
                        ProgressView(value: p)
                            .tint(ObsidianPalette.cyan)
                        Text("Unpacking and validating… \(Int((p * 100).rounded())) %")
                            .font(.caption.monospacedDigit().weight(.semibold))
                            .foregroundStyle(.white)
                    } else {
                        Text(dropDrive.stateMessage.isEmpty ? "ZIP archive ready to unpack." : dropDrive.stateMessage)
                            .font(.caption)
                            .foregroundStyle(ObsidianPalette.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Button(action: { dropDrive.retryUnpackDownload() }) {
                            Label("Unpack Download", systemImage: "shippingbox.fill")
                                .font(.caption.weight(.bold))
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(ObsidianPalette.cyan)
                        .disabled(scanner.scanning || importer.progress != nil || dataReady)
                    }
                } else {
                    Text(dropDrive.archiveKind.explanation)
                        .font(.caption)
                        .foregroundStyle(ObsidianPalette.amber)
                        .fixedSize(horizontal: false, vertical: true)
                    Button(role: .destructive, action: { dropDrive.discardPartialDownload() }) {
                        Label("Delete Downloaded Archive", systemImage: "trash")
                            .font(.caption.weight(.bold))
                    }
                    .buttonStyle(.bordered)
                    .disabled(importer.progress != nil)
                }
            case .failed(let message):
                Text("Download failed: \(message)")
                    .font(.caption)
                    .foregroundStyle(ObsidianPalette.red)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    Button(action: { showingDropDrive = true }) {
                        Label(dropDrive.hasResumeData ? "Resume Download" : "Retry Download", systemImage: "arrow.clockwise.circle.fill")
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(ObsidianPalette.cyan)
                    Button(role: .destructive, action: { dropDrive.discardPartialDownload() }) {
                        Label("Delete Partial", systemImage: "trash")
                    }
                    .buttonStyle(.bordered)
                    .disabled(importer.progress != nil)
                }
                .font(.caption.weight(.bold))
            default:
                Text("No DropDrive download is active. Pick a source in STAGE 1 or wait for the folder scan below.")
                    .font(.caption)
                    .foregroundStyle(ObsidianPalette.textSecondary)
            }
        }
        .padding(12)
        .background(ObsidianPalette.surfaceRaised, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var stageReadySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 7) {
                Text("STAGE 3 • READY")
                    .font(.system(size: 10, weight: .heavy, design: .monospaced))
                    .tracking(1.0)
                    .foregroundStyle(gameStage == .ready ? ObsidianPalette.green : ObsidianPalette.textSecondary)
                Spacer(minLength: 0)
                StatusPill(
                    icon: gameStage == .ready ? "checkmark.seal.fill" : "lock.fill",
                    text: gameStage == .ready ? "READY" : "LOCKED",
                    tint: gameStage == .ready ? ObsidianPalette.green : ObsidianPalette.textTertiary
                )
            }
            if gameStage == .ready {
                Text("READY. The game files are downloaded or imported, extracted into APEX-OS storage, and passed manifest, required-file and shader validation. Play is unlocked.")
                    .font(.caption)
                    .foregroundStyle(ObsidianPalette.green)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("READY is unlocked only after download/import, extraction, the required data + b/<build>/shaders structure check, and folder validation. DropDrive publishes no trustworthy whole-file checksum, so no checksum verification is claimed.")
                    .font(.caption)
                    .foregroundStyle(ObsidianPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(12)
        .background(ObsidianPalette.surfaceRaised, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var gameFileSharingCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: "antenna.radiowaves.left.and.right")
                    .foregroundStyle(ObsidianPalette.textTertiary)
                VStack(alignment: .leading, spacing: 2) {
                    Text("SHARE THE GAME FILES")
                        .font(.system(size: 11, weight: .heavy, design: .monospaced))
                        .tracking(1.0)
                        .foregroundStyle(ObsidianPalette.textSecondary)
                    Text("Sharing disabled")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(ObsidianPalette.amber)
                }
                Spacer(minLength: 0)
                Toggle("SHARE THE GAME FILES", isOn: .constant(false))
                    .labelsHidden()
                    .disabled(true)
            }
            Text("APEX-OS does not redistribute or peer-share game files because it has no redistribution rights for GTA V content. Downloaded game files stay on this device. Sharing would only be enabled for content that is legally authorized for redistribution.")
                .font(.caption)
                .foregroundStyle(ObsidianPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .obsidianCard()
    }

    private var modeAndPlayCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: "flag.checkered")
                    .foregroundStyle(ObsidianPalette.cyan)
                Text("Play / Game Mode")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.white)
                Spacer()
                StatusPill(
                    icon: s.multiplayer ? "wifi" : "wifi.slash",
                    text: s.multiplayer ? "ONLINE" : "OFFLINE",
                    tint: s.multiplayer ? ObsidianPalette.violet : ObsidianPalette.textSecondary
                )
            }

            Picker("Game Mode", selection: $s.mode) {
                Text("Story Mode").tag(1)
                Text("Free Roam").tag(2)
            }
            .pickerStyle(.segmented)
            .disabled(s.multiplayer)

            if s.multiplayer {
                Text("Multiplayer (ONLINE) sets the room's game mode and requires a real server connection. Configure it in Multiplayer below. Story and Free Roam single-player are unavailable while Multiplayer is enabled.")
                    .font(.caption)
                    .foregroundStyle(ObsidianPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text(s.mode == 1 ? "Story Mode: progress through missions and save via the in-game phone. Currently OFFLINE single-player." : "Free Roam (Sandbox): explore freely with the full map and offline cheats. Currently OFFLINE single-player.")
                    .font(.caption)
                    .foregroundStyle(ObsidianPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            playButton

            if let reason = playDisabledReason {
                VStack(alignment: .leading, spacing: 4) {
                    Text("PLAY IS DISABLED")
                        .font(.system(size: 9, weight: .heavy, design: .monospaced))
                        .tracking(1.0)
                        .foregroundStyle(ObsidianPalette.amber)
                    Text(reason)
                        .font(.caption)
                        .foregroundStyle(ObsidianPalette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(ObsidianPalette.amber.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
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
            Text("LAUNCHER SECTIONS")
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .tracking(1.2)
                .foregroundStyle(ObsidianPalette.textSecondary)
                .padding(.leading, 2)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 280), spacing: 12)], spacing: 12) {
                NavigationLink(destination: GraphicsPerformanceView(settings: s)) {
                    QuickAccessCard(
                        icon: "speedometer",
                        title: "Graphics & FPS",
                        subtitle: "\(s.fps) FPS • \(Int((s.scale * 100).rounded()))% scale • Ultra Low, Low, Balanced, High, Custom",
                        tint: ObsidianPalette.cyan
                    )
                }
                .buttonStyle(.plain)

                NavigationLink(destination: ControlsView(settings: s)) {
                    QuickAccessCard(
                        icon: "gamecontroller.fill",
                        title: "Controls Layout",
                        subtitle: "Touch, aiming, on-screen buttons and HUD layout editor",
                        tint: ObsidianPalette.amber
                    )
                }
                .buttonStyle(.plain)

                NavigationLink(destination: SaveDataView()) {
                    QuickAccessCard(
                        icon: "externaldrive.fill",
                        title: "Saves & Backup",
                        subtitle: "Import SGTA* saves or .zip backup archives into your profile",
                        tint: ObsidianPalette.green,
                        badge: "MANAGER"
                    )
                }
                .buttonStyle(.plain)

                NavigationLink(destination: ModsUtilitiesView(settings: s, openCheats: { showingCheatSheet = true })) {
                    QuickAccessCard(
                        icon: "puzzlepiece.extension.fill",
                        title: "Mods & Utilities",
                        subtitle: "Read-only Mods folder inspection • offline cheat menu",
                        tint: ObsidianPalette.amber,
                        badge: "INSPECT ONLY"
                    )
                }
                .buttonStyle(.plain)

                NavigationLink(destination: MultiplayerSettingsView(settings: s)) {
                    QuickAccessCard(
                        icon: "person.2.fill",
                        title: "Multiplayer (Online)",
                        subtitle: s.multiplayer ? "\(roomModeLabel) • up to \(s.maxPlayers) players" : "OFFLINE • configure host, LAN or public lobby",
                        tint: ObsidianPalette.violet,
                        badge: s.multiplayer ? "ONLINE" : "OFFLINE"
                    )
                }
                .buttonStyle(.plain)

                NavigationLink(destination: DiagnosticsLogsView()) {
                    QuickAccessCard(
                        icon: "doc.text.magnifyingglass",
                        title: "Diagnostics & Logs",
                        subtitle: "Device limits, data state, log sharing and safe graphics recovery",
                        tint: ObsidianPalette.red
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
        guard !scanner.scanning else {
            error = "Wait for the Files folder scan to finish before pressing Play."
            return
        }
        guard dataReady else {
            error = playDisabledReason ?? "Game data is not ready. Open Game Data and follow the Files instructions, then tap Rescan Files Folder."
            return
        }
        guard hasGameCode else {
            error = "This build has no game code. Build it with ./make-ios.sh <game.zip> using game code you are authorized to use."
            return
        }
        guard importer.ready else {
            error = "Game data has not been accepted by the loader yet. Rescan the Files folder or import the complete game.zip again."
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
    case ultraLow
    case low
    case balanced
    case high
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
                        title: "Graphics & FPS",
                        subtitle: "Choose Ultra Low, Low, Balanced, High, or tune Custom manually. Current target: \(settings.fps) FPS at \(Int((settings.scale * 100).rounded()))% resolution.",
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
        .navigationTitle("Graphics & FPS")
        .navigationBarTitleDisplayMode(.inline)
        .modifier(PersistedToastHost(message: toastMessage))
        .preferredColorScheme(.dark)
    }

    private var presetsCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            ConsoleCardHeader(icon: "slider.horizontal.3", title: "Graphics Presets", subtitle: "One tap configures the full graphics profile and reloads it immediately. Defaults are conservative for iPhone 11 Pro / A13; iOS decides usable RAM and thermal throttling can still lower FPS.", tint: ObsidianPalette.cyan)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 210), spacing: 12)], spacing: 12) {
                GraphicsPresetCard(
                    icon: "tortoise.fill",
                    title: "Ultra Low",
                    subtitle: "35% scale • 30 FPS • lowest effects, density and texture quality for memory-constrained or hot devices.",
                    tint: ObsidianPalette.red
                ) { applyPreset(.ultraLow) }

                GraphicsPresetCard(
                    icon: "leaf.fill",
                    title: "Low",
                    subtitle: "50% scale • 30 FPS • normal textures, low effects, no traffic or peds. Conservative for A13.",
                    tint: ObsidianPalette.amber
                ) { applyPreset(.low) }

                GraphicsPresetCard(
                    icon: "dial.medium.fill",
                    title: "Balanced",
                    subtitle: "65% scale • 60 FPS • normal textures, medium effects and moderate traffic. Recommended starting point.",
                    tint: ObsidianPalette.green
                ) { applyPreset(.balanced) }

                GraphicsPresetCard(
                    icon: "bolt.fill",
                    title: "High",
                    subtitle: "75% scale • 60 FPS • high textures, shadows and effects. Demanding; may throttle on A13.",
                    tint: ObsidianPalette.violet
                ) { applyPreset(.high) }

                customPresetCard
            }
        }
        .obsidianCard()
    }

    private var customPresetCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(ObsidianPalette.cyan.opacity(0.16))
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(ObsidianPalette.cyan)
                }
                .frame(width: 30, height: 30)
                Text("Custom")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                Spacer(minLength: 0)
            }
            Text("Fine-tune every option manually with the Display, Effects, Population and Recovery sections below. Changes are saved when you start or resume.")
                .font(.caption)
                .foregroundStyle(ObsidianPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Text("MANUAL CONTROLS BELOW")
                .font(.system(size: 9, weight: .heavy, design: .monospaced))
                .foregroundStyle(ObsidianPalette.cyan)
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 122, alignment: .topLeading)
        .background(ObsidianPalette.surfaceRaised, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(ObsidianPalette.cyan.opacity(0.28), lineWidth: 1))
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
            case .ultraLow:
                try settings.applyLowRamMode()
                showToast("Applied Ultra Low preset")
            case .low:
                try settings.applyLowPreset()
                showToast("Applied Low preset")
            case .balanced:
                try settings.applyBalancedPreset()
                showToast("Applied Balanced preset")
            case .high:
                try settings.applyHighPreset()
                showToast("Applied High preset")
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
    @ObservedObject private var account = OnlineAccountStore.shared
    @State private var authMode = "login"
    @State private var authUsername = ""
    @State private var authEmail = ""
    @State private var authPassword = ""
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

                    accountCard

                    if let notice = account.lastModerationNotice {
                        VStack(alignment: .leading, spacing: 8) {
                            ErrorBanner(message: notice)
                            Button("Dismiss") { account.dismissModerationNotice() }
                                .font(.caption.weight(.bold))
                                .buttonStyle(.bordered)
                                .tint(ObsidianPalette.red)
                        }
                    }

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
                            roomBrowserCard(
                                title: "Room Browser",
                                subtitle: "Rooms reported by the online server. Filter by code above or join a listed room directly."
                            )
                        } else if settings.roomMode == "public" {
                            publicLobbyCard
                            roomBrowserCard(
                                title: "Public Lobby Rooms",
                                subtitle: "Live rooms from the online server. Select a room to join as your signed-in account."
                            )
                        } else {
                            lanHostCard
                        }
                        serverCard
                    }

                    audioCard

                    Text("Multiplayer settings are saved when you press Play or Resume. Online account sessions use HTTPS with a Bearer token stored in Keychain; LAN gameplay still uses local Wi-Fi.")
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
        .task {
            await account.restoreIfNeeded()
            await account.refreshRooms()
        }
        .onChange(of: account.user?.username) { value in
            if let value = value, !value.isEmpty {
                settings.name = value
            }
            Task { @MainActor in await account.refreshRooms() }
        }
    }

    private var accountCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            ConsoleCardHeader(
                icon: "person.crop.circle.badge.checkmark",
                title: "Online Account",
                subtitle: "Sign in to bind online rooms and moderation to your account.",
                tint: ObsidianPalette.violet
            )

            if let user = account.user {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.shield.fill")
                        .foregroundStyle(ObsidianPalette.green)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(user.username)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.white)
                        Text(user.email)
                            .font(.caption)
                            .foregroundStyle(ObsidianPalette.textSecondary)
                    }
                    Spacer(minLength: 4)
                }
                HStack(spacing: 8) {
                    StatusPill(icon: "checkmark.shield.fill", text: "SIGNED IN", tint: ObsidianPalette.green)
                    StatusPill(
                        icon: realtimeStatusIcon,
                        text: "LIVE FEED: \(account.realtimeStatus.uppercased())",
                        tint: realtimeStatusTint
                    )
                }
                if let session = account.currentSession {
                    Label("Online room \(session.sessionName) (\(session.playerCount)/\(session.maxPlayers) players)", systemImage: "person.3.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(ObsidianPalette.cyan)
                }
                if account.isWorking {
                    HStack(spacing: 7) {
                        ProgressView()
                            .controlSize(.small)
                        Text("Updating online state…")
                            .font(.caption)
                            .foregroundStyle(ObsidianPalette.textSecondary)
                    }
                }
                Button {
                    Task { @MainActor in await account.logout() }
                } label: {
                    Label("Sign Out", systemImage: "rectangle.portrait.and.arrow.right")
                        .font(.caption.weight(.bold))
                }
                .buttonStyle(.bordered)
                .tint(ObsidianPalette.red)
                .disabled(account.isWorking)
            } else {
                Picker("Account Action", selection: $authMode) {
                    Text("Sign In").tag("login")
                    Text("Register").tag("register")
                }
                .pickerStyle(.segmented)
                if authMode == "register" {
                    accountField(icon: "person.fill", placeholder: "Username", text: $authUsername, secure: false)
                }
                accountField(icon: "envelope.fill", placeholder: "Email", text: $authEmail, secure: false)
                accountField(icon: "lock.fill", placeholder: "Password", text: $authPassword, secure: true)
                Button {
                    let mode = authMode
                    let username = authUsername
                    let email = authEmail
                    let password = authPassword
                    Task { @MainActor in
                        let signedIn: OnlineUser?
                        if mode == "register" {
                            signedIn = await account.register(username: username, email: email, password: password)
                        } else {
                            signedIn = await account.signIn(email: email, password: password)
                        }
                        if signedIn != nil { authPassword = "" }
                    }
                } label: {
                    Label(authMode == "register" ? "Create Account" : "Sign In", systemImage: "person.badge.key.fill")
                        .font(.caption.weight(.bold))
                }
                .buttonStyle(.borderedProminent)
                .tint(ObsidianPalette.violet)
                .disabled(account.isWorking)
            }

            if let status = account.statusMessage {
                Text(status)
                    .font(.caption)
                    .foregroundStyle(account.user == nil ? ObsidianPalette.amber : ObsidianPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .obsidianCard()
    }

    private func accountField(icon: String, placeholder: String, text: Binding<String>, secure: Bool) -> some View {
        HStack(spacing: 9) {
            Image(systemName: icon).foregroundStyle(ObsidianPalette.textSecondary)
            if secure {
                SecureField(placeholder, text: text)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .foregroundStyle(.white)
            } else {
                TextField(placeholder, text: text)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(placeholder == "Email" ? .emailAddress : .default)
                    .foregroundStyle(.white)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(ObsidianPalette.surfaceRaised, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(ObsidianPalette.border, lineWidth: 1))
    }

    private var realtimeStatusIcon: String {
        switch account.realtimeStatus {
        case "Connected": return "bolt.horizontal.circle.fill"
        case "Connecting…", "Reconnecting…", "Restoring session…": return "arrow.triangle.2.circlepath"
        default: return "bolt.slash"
        }
    }

    private var realtimeStatusTint: Color {
        switch account.realtimeStatus {
        case "Connected": return ObsidianPalette.green
        case "Connecting…", "Reconnecting…", "Restoring session…": return ObsidianPalette.amber
        default: return ObsidianPalette.textSecondary
        }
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

            Button {
                let code = settings.formattedCreateCode
                let password = settings.roomPass
                let maxPlayers = settings.maxPlayers
                Task { @MainActor in
                    if await account.createRoom(code: code, password: password, maxPlayers: maxPlayers) != nil {
                        showToast("Online room created")
                    }
                }
            } label: {
                Label(account.user == nil ? "Sign in above to create an online room" : "Create Online Room", systemImage: "network")
                    .font(.caption.weight(.bold))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(ObsidianPalette.violet)
            .disabled(account.user == nil || account.isWorking)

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

            Button {
                let code = settings.normalizedJoinCode
                let password = settings.roomPass
                Task { @MainActor in
                    if await account.joinRoom(code: code, password: password) != nil {
                        showToast("Joined online room")
                    }
                }
            } label: {
                Label(account.user == nil ? "Sign in above to join an online room" : "Join Online Room", systemImage: "network")
                    .font(.caption.weight(.bold))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(ObsidianPalette.cyan)
            .disabled(account.user == nil || account.isWorking || !settings.isValidJoinCode)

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
            Label("Online server: \(OnlineClient.shared.baseURLString) • \(account.rooms.count) open room(s)", systemImage: "server.rack")
                .font(.caption.weight(.semibold))
                .foregroundStyle(ObsidianPalette.green)
                .fixedSize(horizontal: false, vertical: true)
        }
        .obsidianCard()
    }

    private func roomBrowserCard(title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 10) {
                ConsoleCardHeader(
                    icon: "list.bullet.rectangle.portrait.fill",
                    title: title,
                    subtitle: subtitle,
                    tint: ObsidianPalette.violet
                )
                Button {
                    Task { @MainActor in await account.refreshRooms() }
                } label: {
                    if account.isLoadingRooms {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Label("Refresh", systemImage: "arrow.clockwise")
                            .font(.caption.weight(.bold))
                    }
                }
                .buttonStyle(.bordered)
                .tint(ObsidianPalette.cyan)
                .disabled(account.isLoadingRooms)
            }

            if account.isLoadingRooms && account.rooms.isEmpty {
                HStack(spacing: 8) {
                    ProgressView()
                        .controlSize(.small)
                    Text("Loading rooms…")
                        .font(.caption)
                        .foregroundStyle(ObsidianPalette.textSecondary)
                }
            } else if let roomsError = account.roomsError {
                VStack(alignment: .leading, spacing: 8) {
                    ErrorBanner(message: roomsError)
                    Button("Retry") {
                        Task { @MainActor in await account.refreshRooms() }
                    }
                    .font(.caption.weight(.bold))
                    .buttonStyle(.bordered)
                    .tint(ObsidianPalette.cyan)
                }
            } else if account.rooms.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Label("No online rooms are open right now.", systemImage: "person.3.sequence.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(ObsidianPalette.textSecondary)
                    Text("Create a room in the Create tab, or tap Refresh to check again.")
                        .font(.caption2)
                        .foregroundStyle(ObsidianPalette.textTertiary)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(ObsidianPalette.surfaceRaised, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            } else {
                VStack(spacing: 8) {
                    ForEach(account.rooms, id: \.sessionId) { room in
                        roomRow(room)
                    }
                }
            }

            Text("Room list comes from GET /online/sessions. Joining uses your Keychain-backed account token; the server enforces password, ban and full-room rules.")
                .font(.caption2)
                .foregroundStyle(ObsidianPalette.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .obsidianCard()
    }

    private func roomRow(_ room: OnlineSession) -> some View {
        let isHost = account.user?.id == room.host
        let full = room.isFull
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(room.sessionName)
                    .font(.subheadline.monospaced().weight(.bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                if isHost {
                    StatusPill(icon: "crown.fill", text: "YOUR ROOM", tint: ObsidianPalette.amber)
                }
                if room.hasPassword {
                    Image(systemName: "lock.fill")
                        .font(.caption)
                        .foregroundStyle(ObsidianPalette.amber)
                        .accessibilityLabel("Password protected")
                }
                Spacer(minLength: 0)
                StatusPill(
                    icon: full ? "person.3.fill" : "person.2.fill",
                    text: "\(room.playerCount)/\(room.maxPlayers) PLAYERS",
                    tint: full ? ObsidianPalette.red : ObsidianPalette.cyan
                )
            }
            HStack(spacing: 8) {
                Text(isHost ? "Hosted by you" : room.hostLabel)
                    .font(.caption2.monospaced())
                    .foregroundStyle(ObsidianPalette.textSecondary)
                    .lineLimit(1)
                if room.hasPassword {
                    Text("• Password required")
                        .font(.caption2)
                        .foregroundStyle(ObsidianPalette.amber)
                }
                if full {
                    Text("• FULL")
                        .font(.caption2.weight(.heavy))
                        .foregroundStyle(ObsidianPalette.red)
                }
                Spacer(minLength: 0)
            }
            Button {
                let password = room.hasPassword ? settings.roomPass : ""
                Task { @MainActor in
                    if await account.joinRoom(session: room, password: password) != nil {
                        showToast("Joined \(room.sessionName)")
                    }
                }
            } label: {
                Label(
                    account.user == nil ? "Sign in to join" : (full ? "Room Full" : "Join \(room.sessionName)"),
                    systemImage: full ? "xmark.circle.fill" : "arrow.right.circle.fill"
                )
                .font(.caption.weight(.bold))
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .tint(full ? ObsidianPalette.red : ObsidianPalette.cyan)
            .disabled(account.user == nil || account.isWorking || full)
            if room.hasPassword && account.user != nil && !full {
                Text("Joining uses the password from the Room password field (set it above or in Join Room).")
                    .font(.caption2)
                    .foregroundStyle(ObsidianPalette.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(11)
        .background(ObsidianPalette.surfaceRaised, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(ObsidianPalette.border, lineWidth: 1))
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

                Divider().overlay(ObsidianPalette.border)

                Text("ONLINE ACCOUNT SERVER")
                    .font(.system(size: 9, weight: .heavy, design: .monospaced))
                    .tracking(1.0)
                    .foregroundStyle(ObsidianPalette.textSecondary)
                HStack(spacing: 9) {
                    Image(systemName: "globe").foregroundStyle(ObsidianPalette.textSecondary)
                    TextField("https://apex-online-server.onrender.com", text: $account.baseURLField)
                        .keyboardType(.URL)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .foregroundStyle(.white)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(ObsidianPalette.surfaceRaised, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(ObsidianPalette.border, lineWidth: 1))
                Button {
                    Task { @MainActor in await account.applyBaseURL() }
                } label: {
                    Label("Save Online Server", systemImage: "checkmark.circle.fill")
                        .font(.caption.weight(.bold))
                }
                .buttonStyle(.bordered)
                .tint(ObsidianPalette.cyan)
                .disabled(account.isWorking)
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

// MARK: - Mods & Utilities

struct ModsUtilitiesView: View {
    @ObservedObject var settings: Settings
    @ObservedObject private var mods = ModsScanner.shared
    let openCheats: () -> Void

    var body: some View {
        ZStack {
            ConsoleBackground()
            ScrollView {
                VStack(spacing: 16) {
                    ScreenIntro(
                        icon: "puzzlepiece.extension.fill",
                        title: "Mods & Utilities",
                        subtitle: "Inspect Documents/Mods without loading or changing anything, and open offline cheat tools.",
                        tint: ObsidianPalette.violet
                    )
                    if let error = mods.error {
                        ErrorBanner(message: error)
                    }
                    modsCard
                    cheatCard
                    Text("This build contains no RPF or script mod loader. No file in Documents/Mods is mounted, patched, copied, moved, or deleted.")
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
        .navigationTitle("Mods & Utilities")
        .navigationBarTitleDisplayMode(.inline)
        .preferredColorScheme(.dark)
        .onAppear {
            if mods.report == nil && !mods.busy { mods.scan() }
        }
    }

    private func byteLabel(_ bytes: UInt64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useGB, .useMB, .useKB]
        formatter.countStyle = .file
        formatter.includesUnit = true
        return formatter.string(fromByteCount: Int64(clamping: bytes))
    }

    private var modsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            ConsoleCardHeader(
                icon: "folder.badge.gearshape",
                title: "Mods Folder Inspection (Read-only)",
                subtitle: "Lists files under Documents/Mods. Nothing is executed, mounted into the game, patched, copied, moved, or modified.",
                tint: ObsidianPalette.amber
            )
            if mods.busy {
                ProgressView("Inspecting Mods folder…")
                    .tint(ObsidianPalette.amber)
            }
            if let report = mods.report {
                HStack(spacing: 8) {
                    StatusPill(
                        icon: report.exists ? "folder.fill" : "folder",
                        text: report.exists ? "\(report.totalFiles) FILES" : "NO MODS FOLDER",
                        tint: report.exists ? ObsidianPalette.amber : ObsidianPalette.textSecondary
                    )
                    StatusPill(icon: "nosign", text: "MOUNTING UNAVAILABLE", tint: ObsidianPalette.red)
                    Spacer(minLength: 0)
                }
                Text(report.folder)
                    .font(.caption.monospaced())
                    .foregroundStyle(.white)
                Text("Total size: \(byteLabel(report.totalBytes)) • Mounting available: \(report.mountingAvailable ? "Yes" : "No")")
                    .font(.caption)
                    .foregroundStyle(ObsidianPalette.textSecondary)
                Text(report.summary)
                    .font(.caption)
                    .foregroundStyle(ObsidianPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                if !report.items.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(report.items) { item in
                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 6) {
                                    Text(item.name)
                                        .font(.caption.monospaced().weight(.bold))
                                        .foregroundStyle(.white)
                                        .lineLimit(1)
                                    Spacer(minLength: 0)
                                    Text(byteLabel(item.sizeBytes))
                                        .font(.caption2.monospacedDigit())
                                        .foregroundStyle(ObsidianPalette.textSecondary)
                                }
                                Text("\(item.kind) • \(item.status) • \(item.relativePath)")
                                    .font(.caption2.monospaced())
                                    .foregroundStyle(ObsidianPalette.amber)
                                    .fixedSize(horizontal: false, vertical: true)
                                Text(item.message)
                                    .font(.caption2)
                                    .foregroundStyle(ObsidianPalette.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(9)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(ObsidianPalette.surfaceRaised, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                        }
                    }
                }

                Text("Size alone is not proof of a bad mod. For example, a v_int_44.rpf much larger than the ~5.5 MB original is suspicious, but this build cannot validate RPF contents and does not claim to prevent a Fatal disc error (code -3).")
                    .font(.caption)
                    .foregroundStyle(ObsidianPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else if !mods.busy {
                Text("Tap Inspect Mods Folder to list Documents/Mods.")
                    .font(.caption)
                    .foregroundStyle(ObsidianPalette.textSecondary)
            }
            Button(action: { mods.scan() }) {
                Label(mods.busy ? "Inspecting…" : "Inspect Mods Folder", systemImage: "arrow.clockwise")
                    .font(.headline.weight(.bold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.borderedProminent)
            .tint(ObsidianPalette.amber)
            .controlSize(.large)
            .disabled(mods.busy)
        }
        .obsidianCard()
    }

    private var cheatCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            ConsoleCardHeader(
                icon: "wand.and.stars",
                title: "Cheat Menu (Offline)",
                subtitle: "Offline cheat codes are sent to the in-game console. They are unavailable while Multiplayer is enabled.",
                tint: ObsidianPalette.violet
            )
            Button(action: openCheats) {
                Label(settings.multiplayer ? "Turn off Multiplayer to use cheats" : "Open Cheat Menu", systemImage: "wand.and.stars")
                    .font(.headline.weight(.bold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.borderedProminent)
            .tint(ObsidianPalette.violet)
            .controlSize(.large)
            .disabled(settings.multiplayer)
            Text("\(CHEAT_LIST.count) offline codes with search, category filters and custom input.")
                .font(.caption)
                .foregroundStyle(ObsidianPalette.textSecondary)
        }
        .obsidianCard()
    }
}

// MARK: - Diagnostics & Logs

func existingDiagnosticLogURLs() -> [URL] {
    let folder = documentsURL
    return ["apex-os-previous.log", "apex-os-runtime.log", "apex-os-crash.log"]
        .map { folder.appendingPathComponent($0) }
        .filter { FileManager.default.fileExists(atPath: $0.path) }
}

struct DiagnosticsLogsView: View {
    @ObservedObject private var scanner = FolderScanner.shared
    @State private var logNames: [String] = []
    @State private var toastMessage: String?
    @State private var toastToken = UUID()
    @State private var errorMessage: String?

    var body: some View {
        ZStack {
            ConsoleBackground()
            ScrollView {
                VStack(spacing: 16) {
                    ScreenIntro(
                        icon: "doc.text.magnifyingglass",
                        title: "Diagnostics & Logs",
                        subtitle: "Check data state, device limits, local log files, and graphics recovery.",
                        tint: ObsidianPalette.red
                    )
                    if let errorMessage {
                        ErrorBanner(message: errorMessage)
                    }
                    deviceCard
                    logsCard
                    recoveryCard
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
                .frame(maxWidth: 900)
                .frame(maxWidth: .infinity)
            }
        }
        .navigationTitle("Diagnostics & Logs")
        .navigationBarTitleDisplayMode(.inline)
        .modifier(PersistedToastHost(message: toastMessage))
        .preferredColorScheme(.dark)
        .onAppear(perform: refreshLogs)
    }

    private func byteLabel(_ bytes: UInt64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useGB, .useMB]
        formatter.countStyle = .file
        formatter.includesUnit = true
        return formatter.string(fromByteCount: Int64(clamping: bytes))
    }

    private var versionLine: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "2.1"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "—"
        return "v\(version) (\(build))"
    }

    private var freeStorageLine: String {
        guard let values = try? documentsURL.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]),
              let bytes = values.volumeAvailableCapacityForImportantUsage else {
            return "Unavailable"
        }
        return byteLabel(UInt64(max(0, bytes)))
    }

    private var dataFolderLine: String {
        if let display = scanner.report?.displayPath, !display.isEmpty {
            return display
        }
        return scanner.scanning ? "Scanning…" : "Not detected"
    }

    private var deviceCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            ConsoleCardHeader(
                icon: "iphone",
                title: "Device & App State",
                subtitle: "Observed facts reported by iOS. No fixed usable RAM amount is assumed or promised.",
                tint: ObsidianPalette.cyan
            )
            HStack(spacing: 8) {
                StatusPill(
                    icon: scanner.report?.isReady == true ? "checkmark.circle.fill" : "exclamationmark.triangle.fill",
                    text: scanner.report?.isReady == true ? "DATA READY" : (scanner.report?.statusLabel ?? "DATA NOT CHECKED"),
                    tint: scanner.report?.isReady == true ? ObsidianPalette.green : ObsidianPalette.amber
                )
                StatusPill(
                    icon: muguet_has_game_code() ? "cpu.fill" : "cpu",
                    text: muguet_has_game_code() ? "GAME CODE EMBEDDED" : "GAME CODE MISSING",
                    tint: muguet_has_game_code() ? ObsidianPalette.green : ObsidianPalette.amber
                )
                Spacer(minLength: 0)
            }
            deviceRow("App version", versionLine)
            deviceRow("Data folder", dataFolderLine)
            deviceRow("Free storage", freeStorageLine)
            deviceRow("Physical memory", byteLabel(ProcessInfo.processInfo.physicalMemory))
            Text("iOS decides how much RAM is usable by the app. A 4 GB device such as iPhone 11 Pro (iPhone12,3, A13) does not have a guaranteed 3.7 GB of usable RAM, and memory entitlements do not increase RAM. Sustained FPS also depends on thermal state and memory pressure; choose a lower Graphics & FPS preset if the device throttles.")
                .font(.caption)
                .foregroundStyle(ObsidianPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .obsidianCard()
    }

    private func deviceRow(_ label: String, _ value: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(label)
                .font(.caption.weight(.semibold))
                .foregroundStyle(ObsidianPalette.textSecondary)
                .frame(width: 118, alignment: .leading)
            Text(value)
                .font(.caption.monospaced())
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }

    private var logsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            ConsoleCardHeader(
                icon: "doc.text.fill",
                title: "Logs & Sharing",
                subtitle: "Share local startup, runtime, and crash logs. Logs contain connection addresses and runtime errors, not game files.",
                tint: ObsidianPalette.amber
            )
            if logNames.isEmpty {
                Text("No local diagnostic log files exist yet.")
                    .font(.caption)
                    .foregroundStyle(ObsidianPalette.textSecondary)
            } else {
                ForEach(logNames, id: \.self) { name in
                    Label(name, systemImage: "doc.text")
                        .font(.caption.monospaced())
                        .foregroundStyle(.white)
                }
            }
            Button(action: shareDiagnostics) {
                Label("Share Logs", systemImage: "square.and.arrow.up")
                    .font(.headline.weight(.bold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.borderedProminent)
            .tint(ObsidianPalette.amber)
            .controlSize(.large)
            .disabled(logNames.isEmpty)
        }
        .obsidianCard()
    }

    private var recoveryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            ConsoleCardHeader(
                icon: "wrench.and.screwdriver.fill",
                title: "Recovery / Reset Safe Graphics",
                subtitle: "Use this if the game shows a black screen or fails to render after changing graphics.",
                tint: ObsidianPalette.red
            )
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
        .obsidianCard()
    }

    private func refreshLogs() {
        logNames = existingDiagnosticLogURLs().map { $0.lastPathComponent }
    }

    private func resetSafeGraphics() {
        errorMessage = nil
        do {
            let settings = Settings()
            try settings.applySafeGraphicsReset()
            refreshLogs()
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
    let logs = existingDiagnosticLogURLs()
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
