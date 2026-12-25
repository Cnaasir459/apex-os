// APEX OS - GameFiles.swift
// GET / SETUP / READY game-file workflow support:
// - DropDrive recommended source opened in an integrated WKWebView that
//   receives the archive download (the landing URL is a page, not a file;
//   proof-of-work verification, cookies, token redirect and the signed R2 URL
//   are handled by the real page and WebKit, never hardcoded here).
// - Download state, progress, cancellation with resume data, recovery of a
//   partial/finished archive after relaunch, and clear storage errors.
// - Archive inspection: ZIP can be unpacked on-device by the Rust importer;
//   RAR5 (what DropDrive currently serves as mirror.zip) cannot, so SETUP
//   reports that plainly instead of pretending to unpack it.

import Foundation
import SwiftUI
import UIKit
import WebKit

enum GameFileSource {
    /// Public DropDrive share page supplied for APEX-OS.
    static let dropDrivePageURL = "https://dropdrive.rip/d/zGXipg51"
    static let dropDriveFileCode = "zGXipg51"
    static let expectedFileName = "mirror.zip"
    /// Published metadata size of the current DropDrive object (decimal bytes).
    static let publishedExpectedBytes: Int64 = 19_908_380_705
    static let publishedDisplaySize = "19.91 GB"
}

enum GameFileStage: Int {
    case get = 1
    case setup = 2
    case ready = 3

    var title: String {
        switch self {
        case .get: return "GET"
        case .setup: return "SETUP"
        case .ready: return "READY"
        }
    }

    var caption: String {
        switch self {
        case .get: return "Choose a source"
        case .setup: return "Download & unpack"
        case .ready: return "Validated"
        }
    }
}

enum GameArchiveKind: Equatable {
    case zip
    case rar5
    case unknown

    var label: String {
        switch self {
        case .zip: return "ZIP archive"
        case .rar5: return "RAR5 archive"
        case .unknown: return "Unrecognized archive"
        }
    }

    var explanation: String {
        switch self {
        case .zip:
            return "APEX-OS can unpack ZIP archives on-device."
        case .rar5:
            return "This file is a RAR5 archive named mirror.zip. APEX-OS can only unpack ZIP archives on-device, so SETUP cannot finish from this download. Extract it on a computer with a RAR5-capable tool, then copy the extracted data folder and b folder into Files › On My iPhone › APEX OS › game and tap Rescan Files Folder. A ZIP archive of the same validated game files takes the normal on-device path."
        case .unknown:
            return "The downloaded file does not start with a ZIP or RAR5 signature. It cannot be unpacked on-device. Verify the source and choose a complete ZIP archive instead."
        }
    }
}

enum GameArchiveInspector {
    static let rar5Magic: [UInt8] = [0x52, 0x61, 0x72, 0x21, 0x1a, 0x07, 0x01, 0x00]

    static func kind(of url: URL) -> GameArchiveKind {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return .unknown }
        defer { try? handle.close() }
        let data = (try? handle.read(upToCount: 8)) ?? Data()
        let header = [UInt8](data.prefix(8))
        if header.count >= 8, header == rar5Magic { return .rar5 }
        if header.count >= 4, header[0] == 0x50, header[1] == 0x4b,
           (header[2] == 0x03 || header[2] == 0x05 || header[2] == 0x07) {
            return .zip
        }
        return .unknown
    }
}

/// Owns the integrated DropDrive browser session, the in-flight download and
/// persisted recovery metadata inside Documents/Downloads.
final class DropDriveDownloadStore: NSObject, ObservableObject, WKDownloadDelegate {
    static let shared = DropDriveDownloadStore()

    enum Phase: Equatable {
        case idle
        case downloading
        case paused
        case downloaded
        case failed(String)
    }

    @Published private(set) var phase: Phase = .idle
    @Published private(set) var progress: Double = 0
    @Published private(set) var receivedBytes: Int64 = 0
    @Published private(set) var expectedBytes: Int64 = GameFileSource.publishedExpectedBytes
    @Published private(set) var archiveKind: GameArchiveKind = .unknown
    @Published private(set) var destinationName: String?
    @Published private(set) var stateMessage = ""
    @Published private(set) var browserError: String?
    @Published private(set) var pageLoading = false
    @Published private(set) var hasResumeData = false
    @Published private(set) var isDownloading = false

    private weak var webView: WKWebView?
    private var activeDownload: WKDownload?
    private var progressTimer: Timer?
    private var autoImportStarted = false

    private struct SavedState: Codable {
        let filename: String
        let expectedBytes: Int64
    }

    static var downloadsDirectory: URL {
        documentsURL.appendingPathComponent("Downloads", isDirectory: true)
    }

    private static var stateURL: URL {
        downloadsDirectory.appendingPathComponent("dropdrive-download.json")
    }

    private static var resumeDataURL: URL {
        downloadsDirectory.appendingPathComponent("dropdrive-resume.data")
    }

    var destinationURL: URL? {
        guard let name = destinationName, !name.isEmpty else { return nil }
        return Self.downloadsDirectory.appendingPathComponent(name)
    }

    var isActive: Bool {
        switch phase {
        case .downloading, .paused: return true
        case .downloaded: return true
        case .idle, .failed(_): return false
        }
    }

    var failureMessage: String? {
        if case .failed(let message) = phase { return message }
        return nil
    }

    override init() {
        super.init()
        hasResumeData = FileManager.default.fileExists(atPath: Self.resumeDataURL.path)
        recoverPersistedState()
    }

    // MARK: - Persistence / recovery

    private func recoverPersistedState() {
        guard let data = try? Data(contentsOf: Self.stateURL),
              let saved = try? JSONDecoder().decode(SavedState.self, from: data),
              let attrs = try? FileManager.default.attributesOfItem(
                atPath: Self.downloadsDirectory.appendingPathComponent(saved.filename).path
              ),
              let size = (attrs[.size] as? NSNumber)?.int64Value else {
            return
        }
        let expected = max(saved.expectedBytes > 0 ? saved.expectedBytes : GameFileSource.publishedExpectedBytes, size)
        destinationName = saved.filename
        expectedBytes = expected
        receivedBytes = size
        let url = Self.downloadsDirectory.appendingPathComponent(saved.filename)
        archiveKind = GameArchiveInspector.kind(of: url)
        if size >= expected && size > 0 {
            phase = .downloaded
            progress = 1
            stateMessage = "A completed download was found in APEX-OS › Downloads."
            beginSetupIfNeeded()
        } else if size > 0 {
            phase = .paused
            progress = Double(size) / Double(max(expected, 1))
            stateMessage = "A partial download was found (\(Self.bytesText(size)) of \(Self.bytesText(expected))). Resume to continue without starting over."
        }
    }

    private func saveState() {
        guard let name = destinationName, !name.isEmpty else { return }
        let state = SavedState(filename: name, expectedBytes: expectedBytes)
        if let data = try? JSONEncoder().encode(state) {
            try? data.write(to: Self.stateURL, options: .atomic)
        }
    }

    private func loadResumeData() -> Data? {
        try? Data(contentsOf: Self.resumeDataURL)
    }

    private func storeResumeData(_ data: Data?) {
        if let data = data, !data.isEmpty {
            try? data.write(to: Self.resumeDataURL, options: .atomic)
            hasResumeData = true
        } else {
            try? FileManager.default.removeItem(at: Self.resumeDataURL)
            hasResumeData = false
        }
    }

    // MARK: - Browser attachment and page loading

    func attach(_ webView: WKWebView) {
        self.webView = webView
        guard activeDownload == nil, phase != .downloading else { return }
        if let data = loadResumeData(), let partial = destinationURL,
           FileManager.default.fileExists(atPath: partial.path) {
            browserError = nil
            let download = webView.resumeDownload(fromResumeData: data, delegate: self)
            beginTracking(download, resumed: true)
            return
        }
        loadPage()
    }

    private func loadPage() {
        guard let webView else {
            browserError = "The integrated browser is not ready. Close and reopen this sheet."
            return
        }
        guard let url = URL(string: GameFileSource.dropDrivePageURL) else {
            browserError = "The DropDrive source address is invalid."
            return
        }
        browserError = nil
        pageLoading = true
        var request = URLRequest(url: url)
        request.timeoutInterval = 60
        request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148", forHTTPHeaderField: "User-Agent")
        webView.load(request)
    }

    /// Called by the browser sheet before attaching; resumes a verified
    /// partial download when WebKit still has usable resume data.
    func resumeDownloadIfPossible() {
        guard let webView else {
            browserError = "The integrated browser is not ready. Close and reopen this sheet."
            return
        }
        if let data = loadResumeData(), let partial = destinationURL,
           FileManager.default.fileExists(atPath: partial.path) {
            browserError = nil
            let download = webView.resumeDownload(fromResumeData: data, delegate: self)
            beginTracking(download, resumed: true)
        } else {
            storeResumeData(nil)
            loadPage()
        }
    }

    /// Drops stale resume data and reloads the DropDrive page from scratch.
    /// Existing partial files stay on disk and are never overwritten.
    func reloadDropDrivePage() {
        guard activeDownload == nil else { return }
        storeResumeData(nil)
        browserError = nil
        if let webView = webView {
            loadPage()
        } else {
            browserError = "The integrated browser is not ready. Close and reopen this sheet."
        }
    }

    func pageDidStartLoading() {
        pageLoading = true
    }

    func pageDidFinishLoading() {
        pageLoading = false
    }

    func pageDidFail(_ error: Error) {
        let nsError = error as NSError
        if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled { return }
        if activeDownload != nil { return }
        pageLoading = false
        browserError = "DropDrive page failed to load: \(error.localizedDescription)"
    }

    // MARK: - Download lifecycle

    private func beginTracking(_ download: WKDownload, resumed: Bool) {
        activeDownload = download
        download.delegate = self
        phase = .downloading
        isDownloading = true
        browserError = nil
        pageLoading = false
        stateMessage = resumed
            ? "Resuming download of \(GameFileSource.expectedFileName)…"
            : "Downloading \(GameFileSource.expectedFileName)…"
        progressTimer?.invalidate()
        progressTimer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            self?.updateProgress()
        }
        updateProgress()
    }

    private func updateProgress() {
        guard let download = activeDownload else { return }
        let current = download.progress
        let total = current.totalUnitCount > 0 ? current.totalUnitCount : expectedBytes
        let completed = max(0, min(current.completedUnitCount, total > 0 ? total : current.completedUnitCount))
        if total > 0 {
            expectedBytes = max(total, 1)
            progress = max(0, min(1, Double(completed) / Double(total)))
            if completed > 0 { receivedBytes = completed }
        } else if current.fractionCompleted > 0 {
            progress = max(0, min(1, current.fractionCompleted))
            receivedBytes = Int64(Double(expectedBytes) * progress)
        }
    }

    private func stopTimer() {
        progressTimer?.invalidate()
        progressTimer = nil
    }

    private func beginSetupIfNeeded() {
        guard phase == .downloaded, let url = destinationURL,
              FileManager.default.fileExists(atPath: url.path) else { return }
        archiveKind = GameArchiveInspector.kind(of: url)
        switch archiveKind {
        case .zip:
            if Importer.shared.progress == nil && !autoImportStarted {
                autoImportStarted = true
                stateMessage = "Downloaded ZIP archive found. Unpacking and validating game files…"
                Importer.shared.run(url)
            }
        case .rar5:
            stateMessage = "Download complete, but SETUP is blocked: the archive is RAR5, not ZIP."
        case .unknown:
            stateMessage = "Download complete, but SETUP cannot unpack an unrecognized archive."
        }
    }

    /// Explicit retry of on-device ZIP unpacking for the completed download.
    func retryUnpackDownload() {
        guard phase == .downloaded, let url = destinationURL,
              FileManager.default.fileExists(atPath: url.path) else { return }
        archiveKind = GameArchiveInspector.kind(of: url)
        guard archiveKind == .zip else {
            stateMessage = archiveKind.explanation
            return
        }
        autoImportStarted = true
        stateMessage = "Unpacking and validating game files…"
        Importer.shared.run(url)
    }

    func downloadBecame(_ download: WKDownload) {
        // Start tracking synchronously when already on the main thread so
        // decideDestinationUsing always sees the active download.
        if Thread.isMainThread {
            beginTracking(download, resumed: false)
        } else {
            DispatchQueue.main.async {
                self.beginTracking(download, resumed: false)
            }
        }
    }

    func cancelActiveDownload() {
        guard let download = activeDownload else { return }
        download.cancel { [weak self] resumeData in
            DispatchQueue.main.async {
                guard let self else { return }
                self.stopTimer()
                self.activeDownload = nil
                self.isDownloading = false
                self.storeResumeData(resumeData)
                self.phase = .paused
                self.stateMessage = resumeData == nil
                    ? "Download cancelled. Partial data was kept; resume data was not available for this download."
                    : "Download cancelled. Resume data saved; resume to continue."
            }
        }
    }

    func discardPartialDownload() {
        guard Importer.shared.progress == nil else { return }
        if let download = activeDownload {
            download.cancel { _ in }
            stopTimer()
            activeDownload = nil
            isDownloading = false
        }
        if let url = destinationURL {
            try? FileManager.default.removeItem(at: url)
        }
        try? FileManager.default.removeItem(at: Self.stateURL)
        storeResumeData(nil)
        autoImportStarted = false
        destinationName = nil
        phase = .idle
        progress = 0
        receivedBytes = 0
        expectedBytes = GameFileSource.publishedExpectedBytes
        archiveKind = .unknown
        stateMessage = "Partial download removed."
        browserError = nil
    }

    private func failDownload(_ message: String) {
        stopTimer()
        activeDownload?.delegate = nil
        activeDownload = nil
        isDownloading = false
        browserError = message
        stateMessage = message
        phase = .failed(message)
    }

    // MARK: - WKDownloadDelegate

    func download(
        _ download: WKDownload,
        decideDestinationUsing response: URLResponse,
        suggestedFilename: String,
        completionHandler: @escaping (URL?) -> Void
    ) {
        DispatchQueue.main.async {
            guard download === self.activeDownload else {
                completionHandler(nil)
                return
            }
            let fm = FileManager.default
            let directory = Self.downloadsDirectory
            do {
                try fm.createDirectory(at: directory, withIntermediateDirectories: true)
            } catch {
                self.failDownload("Could not create the Downloads folder: \(error.localizedDescription)")
                completionHandler(nil)
                return
            }
            let remaining = max(self.expectedBytes - self.receivedBytes, 1)
            let margin: Int64 = 512 * 1_000_000
            if let available = Self.availableCapacity(), available < remaining + margin {
                self.failDownload("Not enough free storage for \(GameFileSource.expectedFileName). Need about \(Self.bytesText(remaining + margin)) free, but only \(Self.bytesText(available)) is available. Free space and resume or restart.")
                completionHandler(nil)
                return
            }
            let baseName = Self.safeFileName(suggestedFilename)
            var candidate = directory.appendingPathComponent(baseName)
            var suffix = 2
            // Never overwrite an existing archive or an earlier partial file.
            while fm.fileExists(atPath: candidate.path) {
                candidate = directory.appendingPathComponent(Self.numberedName(baseName, suffix: suffix))
                suffix += 1
            }
            self.destinationName = candidate.lastPathComponent
            self.saveState()
            completionHandler(candidate)
        }
    }

    func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
        DispatchQueue.main.async {
            guard download === self.activeDownload else { return }
            self.stopTimer()
            self.activeDownload = nil
            self.isDownloading = false
            self.storeResumeData(resumeData)
            let nsError = error as NSError
            let detail: String
            if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorNotConnectedToInternet {
                detail = "No internet connection. Resume to continue the download."
            } else if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorNetworkConnectionLost {
                detail = "Connection lost. Resume to continue the download."
            } else {
                detail = error.localizedDescription
            }
            self.phase = .failed(detail)
            self.browserError = "Download failed: \(detail)"
            self.stateMessage = resumeData == nil
                ? "Download failed: \(detail). Partial data was kept; reload the DropDrive page to try again."
                : "Download failed: \(detail). Resume data saved."
        }
    }

    func downloadDidFinish(_ download: WKDownload) {
        DispatchQueue.main.async {
            guard download === self.activeDownload else { return }
            self.stopTimer()
            self.activeDownload = nil
            self.isDownloading = false
            if let url = self.destinationURL {
                let attrs = try? FileManager.default.attributesOfItem(atPath: url.path)
                let size = (attrs?[.size] as? NSNumber)?.int64Value ?? self.receivedBytes
                self.receivedBytes = max(size, 0)
                self.expectedBytes = max(self.expectedBytes, self.receivedBytes)
                self.progress = 1
                self.archiveKind = GameArchiveInspector.kind(of: url)
            }
            self.storeResumeData(nil)
            self.phase = .downloaded
            self.browserError = nil
            self.saveState()
            self.beginSetupIfNeeded()
        }
    }

    /// Called from the launcher when Game Data appears or a scene becomes active.
    func resumeSetupIfReady() {
        guard phase == .downloaded, Importer.shared.progress == nil else { return }
        beginSetupIfNeeded()
    }

    // MARK: - Helpers

    static func availableCapacity() -> Int64? {
        guard let values = try? documentsURL.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]),
              let bytes = values.volumeAvailableCapacityForImportantUsage else { return nil }
        return Int64(bytes)
    }

    static func bytesText(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useGB, .useMB, .useKB]
        formatter.countStyle = .file
        formatter.includesUnit = true
        formatter.isAdaptive = true
        return formatter.string(fromByteCount: max(0, bytes))
    }

    private static func safeFileName(_ suggested: String) -> String {
        let cleaned = suggested
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "\\", with: "_")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.isEmpty { return GameFileSource.expectedFileName }
        let lower = cleaned.lowercased()
        if lower.hasSuffix(".zip") || lower.hasSuffix(".rar") || lower.hasSuffix(".part") { return cleaned }
        return cleaned + ".bin"
    }

    private static func numberedName(_ name: String, suffix: Int) -> String {
        let url = URL(fileURLWithPath: name)
        let ext = url.pathExtension
        let stem = url.deletingPathExtension().lastPathComponent
        if ext.isEmpty { return "\(stem)-\(suffix)" }
        return "\(stem)-\(suffix).\(ext)"
    }
}

// MARK: - Integrated DropDrive browser

struct DropDriveWebView: UIViewRepresentable {
    @ObservedObject var store: DropDriveDownloadStore

    func makeCoordinator() -> Coordinator {
        Coordinator(store: store)
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        configuration.allowsInlineMediaPlayback = true
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        context.coordinator.attach(webView)
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        private let store: DropDriveDownloadStore
        private weak var webView: WKWebView?

        init(store: DropDriveDownloadStore) {
            self.store = store
        }

        func attach(_ webView: WKWebView) {
            self.webView = webView
            store.attach(webView)
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationResponse: WKNavigationResponse,
            decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void
        ) {
            let response = navigationResponse.response
            let mime = (response.mimeType ?? "").lowercased()
            let path = (response.url?.path ?? "").lowercased()
            var attachment = false
            if let http = response as? HTTPURLResponse {
                let disposition = http.value(forHTTPHeaderField: "Content-Disposition")?.lowercased() ?? ""
                attachment = disposition.contains("attachment")
            }
            let archiveMIME = [
                "application/zip",
                "application/x-zip-compressed",
                "application/octet-stream",
                "application/x-rar-compressed",
                "application/vnd.rar",
            ].contains(mime)
            // HTML navigations stay in the browser (verification page, error
            // pages). Only the actual file response becomes a download.
            let looksLikeArchive = archiveMIME || path.hasSuffix("/content") || path.hasSuffix(".zip") || path.hasSuffix(".rar")
            if attachment || (looksLikeArchive && !mime.contains("html")) {
                decisionHandler(.download)
            } else {
                decisionHandler(.allow)
            }
        }

        func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
            store.downloadBecame(download)
        }

        func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
            store.downloadBecame(download)
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            store.pageDidStartLoading()
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            store.pageDidFinishLoading()
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            store.pageDidFail(error)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            store.pageDidFail(error)
        }

        func webView(
            _ webView: WKWebView,
            createWebViewWith configuration: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction,
            windowFeatures: WKWindowFeatures
        ) -> WKWebView? {
            if navigationAction.targetFrame == nil, let url = navigationAction.request.url {
                webView.load(URLRequest(url: url))
            }
            return nil
        }
    }
}

struct DropDriveBrowserSheet: View {
    @ObservedObject var store: DropDriveDownloadStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                statusStrip
                if let error = store.browserError {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                        Text(error)
                            .font(.caption)
                            .foregroundStyle(.white)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.orange.opacity(0.16))
                }
                if store.pageLoading && !store.isDownloading {
                    ProgressView()
                        .padding(.vertical, 3)
                }
                DropDriveWebView(store: store)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .background(Color(red: 0.035, green: 0.043, blue: 0.059).ignoresSafeArea())
            .navigationTitle("DropDrive Download")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Close") { dismiss() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        store.reloadDropDrivePage()
                    } label: {
                        Label("Reload Page", systemImage: "arrow.clockwise")
                    }
                    .disabled(store.isDownloading)
                }
            }
        }
        .navigationViewStyle(.stack)
        .preferredColorScheme(.dark)
        .onAppear { store.resumeSetupIfReady() }
    }

    @ViewBuilder private var statusStrip: some View {
        VStack(alignment: .leading, spacing: 8) {
            if store.isDownloading || store.phase == .downloading {
                ProgressView(value: store.progress)
                    .tint(.cyan)
                HStack(spacing: 8) {
                    Text("Getting your game files… Downloading and unpacking.")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white)
                    Spacer(minLength: 0)
                    Text("\(Int((store.progress * 100).rounded()))%")
                        .font(.caption.monospacedDigit().weight(.bold))
                        .foregroundStyle(.cyan)
                }
                Text("\(DropDriveDownloadStore.bytesText(store.receivedBytes)) of \(DropDriveDownloadStore.bytesText(store.expectedBytes)) • \(GameFileSource.expectedFileName)")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
                Button(role: .destructive) {
                    store.cancelActiveDownload()
                } label: {
                    Label("Cancel Download", systemImage: "xmark.circle")
                        .font(.caption.weight(.bold))
                }
                .buttonStyle(.bordered)
            } else if store.phase == .paused || store.failureMessage != nil {
                Text(store.stateMessage.isEmpty ? "Download paused." : store.stateMessage)
                    .font(.caption)
                    .foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    Button {
                        store.resumeDownloadIfPossible()
                    } label: {
                        Label("Resume Download", systemImage: "play.circle.fill")
                            .font(.caption.weight(.bold))
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.cyan)
                    Button {
                        store.reloadDropDrivePage()
                    } label: {
                        Label("Reload Page", systemImage: "arrow.clockwise")
                            .font(.caption.weight(.bold))
                    }
                    .buttonStyle(.bordered)
                }
            } else if store.phase == .downloaded {
                Label("Download complete • \(store.destinationName ?? GameFileSource.expectedFileName) • \(store.archiveKind.label)", systemImage: "checkmark.circle.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.green)
                Text("Saved inside APEX-OS › Files › On My iPhone › APEX OS › Downloads. Close this browser to continue SETUP.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            } else {
                Text("Verify and start the download on the DropDrive page below. APEX-OS captures the archive into its own Downloads folder, not Safari.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.06))
    }
}
