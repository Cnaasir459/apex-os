// APEX OS - OnlineClient.swift
// Account authentication and authenticated multiplayer control-plane client
// for the APEX-OS Online backend.
//
// Player identity is never supplied by this client: every session create/join
// request uses the Bearer token and the backend derives the player ID from
// the authenticated account. The kill/kick notification WebSocket sends the
// same Bearer token in the Authorization header.

import Foundation
import Security
import UIKit

struct OnlineUser: Equatable {
    let id: String
    let username: String
    let email: String
    let createdAt: String?
}

struct OnlineSession: Equatable {
    let sessionId: String
    let sessionName: String
    let players: [String]
    let host: String
    let createdAt: String
    let maxPlayers: Int
    let hasPassword: Bool

    var playerCount: Int { players.count }
    var isFull: Bool { players.count >= maxPlayers }
    var hostLabel: String { host.isEmpty ? "Unknown host" : "Host \(host.prefix(8))" }
}

enum OnlineError: LocalizedError {
    case invalidURL
    case invalidResponse
    case http(Int, String)
    case message(String)
    case decoding(String)
    case transport(String)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Enter a valid http(s) server URL."
        case .invalidResponse:
            return "The online server returned an invalid response."
        case .http(let status, let message):
            if !message.isEmpty { return message }
            return status == 401 ? "Session expired. Sign in again." : "Server error (HTTP \(status))."
        case .message(let message):
            return message
        case .decoding(let message):
            return message
        case .transport(let message):
            return message
        }
    }
}

/// Stores the Bearer token as a generic password in the iOS Keychain.
enum OnlineTokenStore {
    private static let service = "com.apex.ios.online"
    private static let account = "bearer-token"

    private static var baseQuery: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
    }

    static func load() -> String? {
        var query = baseQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess, let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    @discardableResult
    static func save(_ token: String) -> Bool {
        let data = Data(token.utf8)
        let query = baseQuery
        let updateStatus = SecItemUpdate(
            query as CFDictionary,
            [kSecValueData as String: data] as CFDictionary
        )
        if updateStatus == errSecSuccess { return true }
        if updateStatus != errSecItemNotFound { return false }
        var addQuery = query
        addQuery[kSecValueData as String] = data
        addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        return SecItemAdd(addQuery as CFDictionary, nil) == errSecSuccess
    }

    static func clear() {
        SecItemDelete(baseQuery as CFDictionary)
    }
}

final class OnlineClient {
    static let shared = OnlineClient()
    static let defaultBaseURLString = "https://apex-online-server.onrender.com"
    private static let baseURLDefaultsKey = "apex_online_base_url"

    private init() {}

    static func normalizeBaseURLString(_ raw: String) -> String? {
        var value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        while value.hasSuffix("/") { value.removeLast() }
        guard !value.isEmpty,
              let url = URL(string: value),
              let scheme = url.scheme?.lowercased(),
              scheme == "https" || scheme == "http",
              let host = url.host, !host.isEmpty else {
            return nil
        }
        return value
    }

    var baseURLString: String {
        guard let stored = UserDefaults.standard.string(forKey: Self.baseURLDefaultsKey),
              let normalized = Self.normalizeBaseURLString(stored) else {
            return Self.defaultBaseURLString
        }
        return normalized
    }

    @discardableResult
    func setBaseURLString(_ raw: String) -> String? {
        guard let normalized = Self.normalizeBaseURLString(raw) else { return nil }
        UserDefaults.standard.set(normalized, forKey: Self.baseURLDefaultsKey)
        return normalized
    }

    private func makeRequest(
        method: String,
        path: String,
        token: String? = nil,
        body: [String: Any]? = nil
    ) throws -> URLRequest {
        guard let base = URL(string: baseURLString) else { throw OnlineError.invalidURL }
        var request = URLRequest(url: base.appendingPathComponent(path))
        request.httpMethod = method
        request.timeoutInterval = 20
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let token = token, !token.isEmpty {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        if let body = body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject: body, options: [])
        }
        return request
    }

    private func send(_ request: URLRequest) async throws -> Any {
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw OnlineError.transport(error.localizedDescription)
        }
        guard let http = response as? HTTPURLResponse else { throw OnlineError.invalidResponse }
        let object = (try? JSONSerialization.jsonObject(with: data, options: [])) ?? [:]
        guard (200..<300).contains(http.statusCode) else {
            let message = (object as? [String: Any])?["detail"] as? String
                ?? String(data: data, encoding: .utf8)
                ?? ""
            throw OnlineError.http(http.statusCode, message)
        }
        return object
    }

    private func parseUser(_ raw: Any?) throws -> OnlineUser {
        guard let dict = raw as? [String: Any],
              let id = dict["id"] as? String,
              let username = dict["username"] as? String,
              let email = dict["email"] as? String else {
            throw OnlineError.decoding("The server returned an unexpected account response.")
        }
        return OnlineUser(
            id: id,
            username: username,
            email: email,
            createdAt: dict["createdAt"] as? String
        )
    }

    private func parseSession(_ raw: Any?) throws -> OnlineSession {
        guard let dict = raw as? [String: Any],
              let sessionId = dict["sessionId"] as? String,
              let sessionName = dict["sessionName"] as? String else {
            throw OnlineError.decoding("The server returned an unexpected session response.")
        }
        let host = dict["host"] as? String ?? ""
        let players = (dict["players"] as? [Any])?.compactMap { $0 as? String } ?? []
        let maxPlayers = (dict["maxPlayers"] as? NSNumber)?.intValue ?? 16
        let createdAt = dict["createdAt"] as? String ?? ""
        let hasPassword = dict["hasPassword"] as? Bool ?? false
        return OnlineSession(
            sessionId: sessionId,
            sessionName: sessionName,
            players: players,
            host: host,
            createdAt: createdAt,
            maxPlayers: maxPlayers,
            hasPassword: hasPassword
        )
    }

    private func parseAuth(_ object: Any) throws -> (OnlineUser, String) {
        guard let dict = object as? [String: Any],
              let token = dict["accessToken"] as? String,
              !token.isEmpty else {
            throw OnlineError.decoding("The server did not return an access token.")
        }
        return (try parseUser(dict["user"]), token)
    }

    func register(username: String, email: String, password: String) async throws -> (OnlineUser, String) {
        let request = try makeRequest(
            method: "POST",
            path: "auth/register",
            body: ["username": username, "email": email, "password": password]
        )
        return try parseAuth(try await send(request))
    }

    func login(email: String, password: String) async throws -> (OnlineUser, String) {
        let request = try makeRequest(
            method: "POST",
            path: "auth/login",
            body: ["email": email, "password": password]
        )
        return try parseAuth(try await send(request))
    }

    func me(token: String) async throws -> OnlineUser {
        let request = try makeRequest(method: "GET", path: "auth/me", token: token)
        let object = try await send(request)
        guard let dict = object as? [String: Any] else {
            throw OnlineError.decoding("The server returned an unexpected account response.")
        }
        return try parseUser(dict["user"])
    }

    func logout(token: String) async throws {
        let request = try makeRequest(method: "POST", path: "auth/logout", token: token)
        _ = try await send(request)
    }

    func registerDevice(token: String, deviceId: String, deviceName: String) async throws {
        let request = try makeRequest(
            method: "POST",
            path: "auth/device",
            token: token,
            body: ["deviceId": deviceId, "deviceName": deviceName]
        )
        _ = try await send(request)
    }

    /// Creates a session bound to the authenticated account. No client-side
    /// player ID is sent; the backend uses the account ID behind the token.
    func createSession(token: String, sessionName: String, password: String?, maxPlayers: Int) async throws -> OnlineSession {
        var body: [String: Any] = ["sessionName": sessionName, "maxPlayers": maxPlayers]
        if let password = password, !password.isEmpty { body["password"] = password }
        let request = try makeRequest(
            method: "POST",
            path: "online/session/create",
            token: token,
            body: body
        )
        return try parseSession(try await send(request))
    }

    /// Joins a session as the authenticated account.
    func joinSession(token: String, sessionId: String, password: String?) async throws -> OnlineSession {
        var body: [String: Any] = ["sessionId": sessionId]
        if let password = password, !password.isEmpty { body["password"] = password }
        let request = try makeRequest(
            method: "POST",
            path: "online/session/join",
            token: token,
            body: body
        )
        let object = try await send(request)
        guard let dict = object as? [String: Any] else {
            throw OnlineError.decoding("The server returned an unexpected session response.")
        }
        return try parseSession(dict["session"])
    }

    /// Lists public room metadata (no passwords). The endpoint is public, but
    /// the current Bearer token is sent when available so authenticated
    /// clients hit the same policy path as create/join.
    func listSessions(token: String? = nil) async throws -> [OnlineSession] {
        let request = try makeRequest(method: "GET", path: "online/sessions", token: token)
        let object = try await send(request)
        guard let dict = object as? [String: Any], let rows = dict["sessions"] as? [Any] else {
            throw OnlineError.decoding("The server returned an unexpected session list.")
        }
        return try rows.map { try parseSession($0) }
    }

    /// Resolves a room code (stored as sessionName) or session ID to the
    /// newest matching session, then joins it with the Bearer token.
    func joinSessionByCode(token: String, code: String, password: String?) async throws -> OnlineSession {
        let wanted = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !wanted.isEmpty else { throw OnlineError.message("Enter a room code first.") }
        let sessions = try await listSessions(token: token)
        let matches = sessions.filter {
            $0.sessionName.uppercased() == wanted || $0.sessionId.uppercased() == wanted
        }
        guard let target = matches.sorted(by: { $0.createdAt > $1.createdAt }).first else {
            throw OnlineError.message("No online room found for \(wanted).")
        }
        return try await joinSession(token: token, sessionId: target.sessionId, password: password)
    }

    func webSocketURL(path: String) -> URL? {
        guard let base = URL(string: baseURLString),
              var components = URLComponents(url: base, resolvingAgainstBaseURL: false) else {
            return nil
        }
        switch components.scheme?.lowercased() {
        case "https": components.scheme = "wss"
        case "http": components.scheme = "ws"
        default: return nil
        }
        let slash = CharacterSet(charactersIn: "/")
        let prefix = components.path.trimmingCharacters(in: slash)
        let suffix = path.trimmingCharacters(in: slash)
        let joined = [prefix, suffix].filter { !$0.isEmpty }.joined(separator: "/")
        components.path = "/" + joined
        return components.url
    }

    /// Auth WebSocket request for kick/ban notifications. The token travels in
    /// the Authorization header, never in a client-supplied playerId.
    func makeKickWebSocketRequest(token: String) -> URLRequest? {
        guard let url = webSocketURL(path: "ws") else { return nil }
        var request = URLRequest(url: url)
        request.timeoutInterval = 30
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        return request
    }
}

/// Observable account and online-room state for the launcher UI.
final class OnlineAccountStore: ObservableObject {
    static let shared = OnlineAccountStore()

    @Published private(set) var user: OnlineUser?
    @Published private(set) var currentSession: OnlineSession?
    @Published private(set) var rooms: [OnlineSession] = []
    @Published private(set) var isLoadingRooms = false
    @Published private(set) var roomsError: String?
    @Published private(set) var realtimeStatus = "Offline"
    @Published private(set) var isWorking = false
    @Published var statusMessage: String?
    @Published var lastModerationNotice: String?
    @Published var baseURLField: String

    var isSignedIn: Bool { user != nil }

    private var token: String?
    private var didAttemptRestore = false
    private var kickTask: URLSessionWebSocketTask?
    private var kickSession: URLSession?
    private var kickPingTimer: Timer?
    private var kickReconnectWorkItem: DispatchWorkItem?
    private var kickReconnectAttempt = 0

    private init() {
        baseURLField = OnlineClient.shared.baseURLString
    }

    @MainActor
    func restoreIfNeeded() async {
        guard !didAttemptRestore else { return }
        didAttemptRestore = true
        guard token == nil else { return }
        guard let saved = OnlineTokenStore.load(), !saved.isEmpty else { return }
        token = saved
        realtimeStatus = "Restoring session…"
        do {
            let account = try await OnlineClient.shared.me(token: saved)
            guard token == saved else { return }
            user = account
            statusMessage = "Restored session as \(account.username)."
            connectKickSocket(token: saved)
            registerDeviceIfPossible(token: saved)
        } catch {
            handle(error)
        }
    }

    @MainActor
    func signIn(email: String, password: String) async -> OnlineUser? {
        let cleanEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        return await authenticate {
            try await OnlineClient.shared.login(email: cleanEmail, password: password)
        }
    }

    @MainActor
    func register(username: String, email: String, password: String) async -> OnlineUser? {
        let cleanUsername = username.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        return await authenticate {
            try await OnlineClient.shared.register(
                username: cleanUsername,
                email: cleanEmail,
                password: password
            )
        }
    }

    @MainActor
    private func authenticate(
        _ operation: () async throws -> (OnlineUser, String)
    ) async -> OnlineUser? {
        guard !isWorking else { return nil }
        isWorking = true
        statusMessage = nil
        lastModerationNotice = nil
        defer { isWorking = false }
        do {
            let (account, newToken) = try await operation()
            token = newToken
            user = account
            if OnlineTokenStore.save(newToken) {
                statusMessage = "Signed in as \(account.username)."
            } else {
                statusMessage = "Signed in, but the token could not be saved to Keychain."
            }
            connectKickSocket(token: newToken)
            registerDeviceIfPossible(token: newToken)
            return account
        } catch {
            handle(error)
            return nil
        }
    }

    @MainActor
    func logout() async {
        guard !isWorking else { return }
        isWorking = true
        let existing = token
        disconnectKickSocket()
        if let existing = existing {
            _ = try? await OnlineClient.shared.logout(token: existing)
        }
        clearLocalSession()
        statusMessage = "Signed out."
        isWorking = false
    }

    @MainActor
    func applyBaseURL() async {
        let raw = baseURLField.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let normalized = OnlineClient.normalizeBaseURLString(raw) else {
            statusMessage = "Enter a valid http(s) server URL."
            return
        }
        if normalized == OnlineClient.shared.baseURLString {
            baseURLField = normalized
            statusMessage = "Online server unchanged."
            return
        }
        let existing = token
        clearLocalSession()
        if let existing = existing {
            _ = try? await OnlineClient.shared.logout(token: existing)
        }
        OnlineClient.shared.setBaseURLString(normalized)
        baseURLField = normalized
        statusMessage = "Online server set to \(normalized). Sign in again."
    }

    /// Refreshes the room browser. The list endpoint is not account-gated, so
    /// this works signed out too; an expired token is cleared as usual.
    @MainActor
    func refreshRooms() async {
        guard !isLoadingRooms else { return }
        isLoadingRooms = true
        roomsError = nil
        let requestToken = token
        defer { isLoadingRooms = false }
        do {
            let rows = try await OnlineClient.shared.listSessions(token: requestToken)
            // A sign-out or server switch while the request was in flight must
            // not repopulate the previous server's room list.
            guard token == requestToken else { return }
            rooms = rows.sorted { $0.createdAt > $1.createdAt }
            if let current = currentSession, let updated = rooms.first(where: { $0.sessionId == current.sessionId }) {
                currentSession = updated
            } else if let current = currentSession, !rooms.contains(where: { $0.sessionId == current.sessionId }) {
                // The room is no longer listed by the server (closed or expired).
                currentSession = nil
                statusMessage = "Online room \(current.sessionName) is no longer available."
            }
        } catch {
            if let onlineError = error as? OnlineError, case .http(401, _) = onlineError, token != nil {
                handle(error)
            } else {
                roomsError = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            }
        }
    }

    @MainActor
    func createRoom(code: String, password: String, maxPlayers: Int) async -> OnlineSession? {
        guard let token = token else {
            statusMessage = "Sign in to create an online room."
            return nil
        }
        let cleanCode = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanCode.isEmpty else {
            statusMessage = "Enter a room name or code first."
            return nil
        }
        guard !isWorking else { return nil }
        isWorking = true
        statusMessage = "Creating online room..."
        defer { isWorking = false }
        do {
            let room = try await OnlineClient.shared.createSession(
                token: token,
                sessionName: cleanCode,
                password: password.isEmpty ? nil : password,
                maxPlayers: maxPlayers
            )
            currentSession = room
            rooms.removeAll { $0.sessionId == room.sessionId }
            rooms.insert(room, at: 0)
            statusMessage = "Online room \(room.sessionName) created (\(room.playerCount)/\(room.maxPlayers) players)."
            return room
        } catch {
            handle(error)
            return nil
        }
    }

    @MainActor
    func joinRoom(code: String, password: String) async -> OnlineSession? {
        guard let token = token else {
            statusMessage = "Sign in to join an online room."
            return nil
        }
        guard !isWorking else { return nil }
        let wanted = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !wanted.isEmpty else {
            statusMessage = "Enter a room code or choose a room from the browser."
            return nil
        }
        if let listed = rooms.first(where: {
            $0.sessionName.uppercased() == wanted || $0.sessionId.uppercased() == wanted
        }), listed.isFull {
            statusMessage = "Room \(listed.sessionName) is full (\(listed.playerCount)/\(listed.maxPlayers) players)."
            return nil
        }
        isWorking = true
        statusMessage = "Joining online room..."
        defer { isWorking = false }
        do {
            let room = try await OnlineClient.shared.joinSessionByCode(
                token: token,
                code: code,
                password: password.isEmpty ? nil : password
            )
            applyJoinedRoom(room)
            return room
        } catch {
            handle(error)
            return nil
        }
    }

    /// Joins a specific room selected from the room browser by its server ID.
    @MainActor
    func joinRoom(session: OnlineSession, password: String) async -> OnlineSession? {
        guard let token = token else {
            statusMessage = "Sign in to join \(session.sessionName)."
            return nil
        }
        guard !isWorking else { return nil }
        guard !session.isFull else {
            statusMessage = "Room \(session.sessionName) is full (\(session.playerCount)/\(session.maxPlayers) players)."
            return nil
        }
        if session.hasPassword && password.isEmpty {
            statusMessage = "Enter the room password for \(session.sessionName)."
            return nil
        }
        isWorking = true
        statusMessage = "Joining online room \(session.sessionName)..."
        defer { isWorking = false }
        do {
            let room = try await OnlineClient.shared.joinSession(
                token: token,
                sessionId: session.sessionId,
                password: session.hasPassword ? password : nil
            )
            applyJoinedRoom(room)
            return room
        } catch {
            handle(error)
            return nil
        }
    }

    @MainActor
    private func applyJoinedRoom(_ room: OnlineSession) {
        currentSession = room
        if let index = rooms.firstIndex(where: { $0.sessionId == room.sessionId }) {
            rooms[index] = room
        } else {
            rooms.insert(room, at: 0)
        }
        statusMessage = "Joined online room \(room.sessionName) (\(room.playerCount)/\(room.maxPlayers) players)."
    }

    func dismissModerationNotice() {
        lastModerationNotice = nil
    }

    @MainActor
    private func handle(_ error: Error) {
        if let onlineError = error as? OnlineError {
            if case .http(401, _) = onlineError, token != nil {
                clearLocalSession()
                statusMessage = "Session expired. Sign in again."
                return
            }
            statusMessage = onlineError.errorDescription
        } else {
            statusMessage = error.localizedDescription
        }
    }

    @MainActor
    private func clearLocalSession() {
        disconnectKickSocket()
        token = nil
        user = nil
        currentSession = nil
        rooms = []
        roomsError = nil
        isLoadingRooms = false
        OnlineTokenStore.clear()
    }

    @MainActor
    private func registerDeviceIfPossible(token: String) {
        let deviceId = UIDevice.current.identifierForVendor?.uuidString ?? UUID().uuidString
        let deviceName = UIDevice.current.name
        Task {
            try? await OnlineClient.shared.registerDevice(
                token: token,
                deviceId: deviceId,
                deviceName: deviceName
            )
        }
    }

    // MARK: - Authenticated kick WebSocket

    @MainActor
    private func connectKickSocket(token: String) {
        disconnectKickSocket()
        guard let request = OnlineClient.shared.makeKickWebSocketRequest(token: token) else {
            realtimeStatus = "Offline"
            return
        }
        realtimeStatus = kickReconnectAttempt > 0 ? "Reconnecting…" : "Connecting…"
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 30
        let session = URLSession(configuration: configuration)
        let task = session.webSocketTask(with: request)
        kickSession = session
        kickTask = task
        task.resume()
        task.send(.string("ping")) { _ in }
        receiveKick(task: task)
        kickPingTimer?.invalidate()
        kickPingTimer = Timer.scheduledTimer(withTimeInterval: 25, repeats: true) { [weak self] _ in
            guard let self = self, let task = self.kickTask else { return }
            task.send(.string("ping")) { _ in }
        }
    }

    @MainActor
    private func disconnectKickSocket() {
        kickReconnectWorkItem?.cancel()
        kickReconnectWorkItem = nil
        kickPingTimer?.invalidate()
        kickPingTimer = nil
        kickTask?.cancel(with: .goingAway, reason: nil)
        kickTask = nil
        kickSession?.invalidateAndCancel()
        kickSession = nil
        realtimeStatus = "Offline"
    }

    private func receiveKick(task: URLSessionWebSocketTask) {
        task.receive { [weak self] result in
            Task { @MainActor in
                guard let self = self, self.kickTask === task else { return }
                switch result {
                case .success(let message):
                    switch message {
                    case .string(let text):
                        self.handleKickText(text)
                    case .data(let data):
                        if let text = String(data: data, encoding: .utf8) {
                            self.handleKickText(text)
                        }
                    @unknown default:
                        break
                    }
                    self.receiveKick(task: task)
                case .failure:
                    self.realtimeStatus = "Reconnecting…"
                    self.scheduleKickReconnect()
                }
            }
        }
    }

    private func handleKickText(_ text: String) {
        guard let data = text.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data, options: []),
              let dict = object as? [String: Any],
              let type = dict["type"] as? String else { return }
        if type == "pong" {
            kickReconnectAttempt = 0
            realtimeStatus = "Connected"
            return
        }
        if type == "kick" || type == "ban" {
            let action = (dict["action"] as? String) ?? type
            let reason = (dict["reason"] as? String) ?? "Moderation action"
            let label = action == "ban" ? "Banned" : "Kicked"
            lastModerationNotice = "\(label) by server moderation: \(reason)"
            currentSession = nil
            rooms = []
            statusMessage = "\(label) by server moderation: \(reason)"
        }
    }

    @MainActor
    private func scheduleKickReconnect() {
        guard token != nil, kickReconnectWorkItem == nil else { return }
        kickReconnectAttempt += 1
        let delay = min(60.0, Double(5 * kickReconnectAttempt))
        let work = DispatchWorkItem { [weak self] in
            Task { @MainActor in
                guard let self = self, let token = self.token else { return }
                self.kickReconnectWorkItem = nil
                self.connectKickSocket(token: token)
            }
        }
        kickReconnectWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }
}
