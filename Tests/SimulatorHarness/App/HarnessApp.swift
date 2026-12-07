import AVKit
import Combine
import SQLite3
import SwiftUI

@main
struct HarnessApp: App {
    var body: some Scene {
        WindowGroup { DownloadsScreen() }
    }
}

private struct FixtureRow {
    let path: String
    let video: Bool
}

private enum FixtureError: Error { case setup, fileInvalid }

private struct FixtureStore {
    let folder: URL
    let dbURL: URL
    let mode: String

    init(mode: String) throws {
        self.mode = mode
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        folder = root.appendingPathComponent("Documents/uYou/Downloaded")
        dbURL = folder.deletingLastPathComponent().appendingPathComponent("uyoudb.sqlite")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appendingPathComponent("fixture.mp4")
        if mode == "corrupt" {
            try Data("invalid MP4".utf8).write(to: file)
        } else if mode != "missing" {
            guard let source = Bundle.main.url(forResource: "fixture", withExtension: "mp4") else { throw FixtureError.setup }
            try FileManager.default.copyItem(at: source, to: file)
        }
        let isLegacy = ["legacy", "legacy-unrepaired"].contains(mode)
        let path = isLegacy ? "/previous/Documents/uYou/Downloaded/fixture.mp4" : "fixture.mp4"
        let type = isLegacy ? "0" : "1"
        var db: OpaquePointer?
        let rc = sqlite3_open(dbURL.path, &db)
        defer { sqlite3_close(db) }
        guard rc == SQLITE_OK else { throw FixtureError.setup }
        guard sqlite3_exec(db, "CREATE TABLE downloads (id TEXT PRIMARY KEY, videoID TEXT, path TEXT, type TEXT)", nil, nil, nil) == SQLITE_OK,
              sqlite3_exec(db, "INSERT INTO downloads VALUES ('muxed:v:fixture.mp4','v','\(path)','\(type)')", nil, nil, nil) == SQLITE_OK else {
            throw FixtureError.setup
        }
    }

    func load() throws -> FixtureRow {
        if mode != "legacy-unrepaired" {
            _ = UYTDownloadsDBRepairLegacyMuxedPathsAt(dbURL.path, folder.path)
        }
        var db: OpaquePointer?
        let rc = sqlite3_open(dbURL.path, &db)
        defer { sqlite3_close(db) }
        guard rc == SQLITE_OK else { throw FixtureError.setup }
        var stmt: OpaquePointer?
        defer { sqlite3_finalize(stmt) }
        guard sqlite3_prepare_v2(db, "SELECT path,type FROM downloads", -1, &stmt, nil) == SQLITE_OK,
              sqlite3_step(stmt) == SQLITE_ROW,
              let pathBytes = sqlite3_column_text(stmt, 0) else { throw FixtureError.setup }
        return FixtureRow(path: String(cString: pathBytes), video: sqlite3_column_int(stmt, 1) == 1)
    }

    func mediaURL(for row: FixtureRow) throws -> URL {
        // Mirrors the observed uYou contract: append the stored basename to the downloads folder.
        guard row.video, row.path == (row.path as NSString).lastPathComponent else { throw FixtureError.fileInvalid }
        let url = folder.appendingPathComponent(row.path)
        guard UYTValidateLocalMedia(url.path, .video, true, nil) else { throw FixtureError.fileInvalid }
        return url
    }

    func export(_ input: URL) throws -> URL {
        let target = folder.deletingLastPathComponent().appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
        let output = target.appendingPathComponent(input.lastPathComponent)
        try FileManager.default.copyItem(at: input, to: output)
        guard try Data(contentsOf: input) == Data(contentsOf: output),
              UYTValidateLocalMedia(output.path, .video, true, nil) else { throw FixtureError.fileInvalid }
        return output
    }
}

private struct DownloadsScreen: View {
    @State private var store: FixtureStore?
    @State private var row: FixtureRow?
    @State private var selectedURL: URL?
    @State private var exported: URL?
    @State private var player: AVPlayer?
    @State private var status = "Ready"
    @State private var shareShown = false
    private let ticker = Timer.publish(every: 0.1, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 16) {
            Button("All", action: openDownloads).accessibilityIdentifier("open-all")
            if let row {
                Button("Fixture MP4") { open(row) }.accessibilityIdentifier("download-entry")
            }
            if let player {
                VideoPlayer(player: player).frame(height: 180).accessibilityIdentifier("native-player")
            }
            Text(status).accessibilityIdentifier("test-status")
            if player != nil, let selectedURL {
                Button("Export file") { export(selectedURL) }.accessibilityIdentifier("export-file")
            }
            if exported != nil {
                Button("Share exported file") { shareShown = true }.accessibilityIdentifier("share-export")
            }
        }
        .padding()
        .sheet(isPresented: $shareShown) {
            if let exported { ShareSheet(file: exported) }
        }
        .onReceive(ticker) { _ in
            guard status == "Opening", let player else { return }
            if player.currentItem?.status == .failed {
                status = "Cannot play file"
            } else if let item = player.currentItem, item.status == .readyToPlay,
                      item.currentTime().seconds > 0.2, item.presentationSize.width > 0 {
                status = "Playback advancing"
            }
        }
    }

    private func openDownloads() {
        do {
            if store == nil {
                let mode = ProcessInfo.processInfo.arguments.dropFirst().first(where: { $0.hasPrefix("fixture=") })?.dropFirst(8) ?? "legacy"
                store = try FixtureStore(mode: String(mode))
            }
            row = try store?.load()
            status = "Downloads loaded"
        } catch { status = "Fixture setup failed" }
    }

    private func open(_ item: FixtureRow) {
        do {
            guard let url = try store?.mediaURL(for: item) else { throw FixtureError.fileInvalid }
            if let mode = store?.mode, ["no-artwork", "has-artwork"].contains(mode),
               !UYTTestLegacyArtwork(mode == "has-artwork") {
                status = "Artwork initialization failed"
                return
            }
            selectedURL = url
            let engine = AVPlayer(url: url)
            player = engine
            status = "Opening"
            engine.play()
        } catch { status = "Cannot play file" }
    }

    private func export(_ file: URL) {
        do {
            guard let output = try store?.export(file) else { throw FixtureError.fileInvalid }
            exported = output
            status = "Export verified"
        } catch { status = "Export failed" }
    }
}

private struct ShareSheet: UIViewControllerRepresentable {
    let file: URL
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [file], applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
