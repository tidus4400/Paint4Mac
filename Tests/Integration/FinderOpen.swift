// Run only on a disposable Mac with a WindowServer session. Exercise the
// packaged executable through Launch Services without Accessibility access,
// screenshot capture, or a debug command channel inside the shipping app.
import AppKit

struct Failure: Error, CustomStringConvertible {
    let description: String
    init(_ message: String) { description = message }
}

let bundleID = "com.tidus4400.Paint4Mac"
let bundle = URL(fileURLWithPath: CommandLine.arguments[1]).resolvingSymlinksInPath()
let scratch = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)

func running() -> [NSRunningApplication] {
    NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
}

func poll(_ message: String, _ test: () throws -> Bool) throws {
    let limit = ProcessInfo.processInfo.systemUptime + 20
    repeat {
        if try test() { return }
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
    } while ProcessInfo.processInfo.systemUptime < limit
    throw Failure("Timed out waiting for \(message)")
}

func sendOpen(_ file: URL?, launch: Bool = false) throws {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/open")
    process.arguments = (launch ? ["-n"] : []) + ["-a", bundle.path] + (file.map { [$0.path] } ?? [])
    try process.run()
    process.waitUntilExit()
    guard process.terminationStatus == 0 else { throw Failure("Launch Services rejected the request") }
}

struct Window {
    let id: Int
    let name: String?
    let editor: Bool
}

func windows(of app: NSRunningApplication) throws -> [Window] {
    guard !app.isTerminated, running().map(\.processIdentifier) == [app.processIdentifier] else {
        throw Failure("Paint4Mac exited or another instance appeared")
    }
    guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements],
                                                 kCGNullWindowID) as? [[String: Any]] else {
        throw Failure("WindowServer is unavailable")
    }
    return list.compactMap { info in
        guard info[kCGWindowOwnerPID as String] as? Int32 == app.processIdentifier,
              let id = info[kCGWindowNumber as String] as? Int,
              let bounds = info[kCGWindowBounds as String] as? [String: CGFloat],
              let w = bounds["Width"], let h = bounds["Height"], w > 180, h > 75,
              let layer = info[kCGWindowLayer as String] as? Int, (0...10).contains(layer) else { return nil }
        return Window(id: id, name: info[kCGWindowName as String] as? String,
                      editor: layer == 0 && w >= 700 && h >= 480)
    }
}

func exercise(cold: URL?, files: [URL], corrupt: URL?) throws {
    guard running().isEmpty else { throw Failure("Refusing to interfere with an existing Paint4Mac process") }
    try sendOpen(cold, launch: true)
    try poll("the dedicated test process") { running().count == 1 }
    guard let app = running().first, app.bundleURL?.resolvingSymlinksInPath().path == bundle.path else {
        throw Failure("Launched the wrong app")
    }
    defer { if !app.isTerminated { app.forceTerminate() } }
    var number: Int?
    func check(_ name: String) throws {
        var stableSince: TimeInterval?
        try poll("one editor for \(name)") {
            let visible = try windows(of: app)
            let editors = visible.filter(\.editor)
            guard editors.count <= 1 else { throw Failure("Duplicate editor windows for \(name): \(editors.map(\.id))") }
            guard let editor = editors.first, visible.count == 1 else { stableSince = nil; return false }
            if let number, number != editor.id { throw Failure("Replaced the original window for \(name)") }
            number = editor.id
            // macOS may redact window names. An invalid document below also
            // verifies that file events reach the editor when names are hidden.
            if let title = editor.name, !title.isEmpty, !title.contains(name) {
                stableSince = nil
                return false
            }
            let now = ProcessInfo.processInfo.systemUptime
            if stableSince == nil { stableSince = now }
            return now - (stableSince ?? now) >= 1.2
        }
        print("PASS  \(name) in the original window \(number ?? -1)")
    }
    try check(cold?.lastPathComponent ?? "Untitled")
    for file in files {
        try sendOpen(file)
        try check(file.lastPathComponent)
    }
    if let corrupt {
        try sendOpen(corrupt)
        try poll("the unreadable-file alert alongside the same editor") {
            let visible = try windows(of: app)
            return visible.filter(\.editor).map(\.id) == [number] && visible.contains { !$0.editor }
        }
        print("PASS  malformed bitmap reached the app and opened an alert")
        app.forceTerminate() // Only the disposable test instance, while modal.
    } else {
        app.terminate()
    }
    try poll("the test process to quit") { app.isTerminated && running().isEmpty }
}

func run() throws {
    try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: false)
    defer { try? FileManager.default.removeItem(at: scratch) }
    let bmp = scratch.appendingPathComponent("First drawing.bmp")
    let png = scratch.appendingPathComponent("Drawing ż.png")
    let corrupt = scratch.appendingPathComponent("Unreadable.bmp")
    // A one-pixel red 24-bit bitmap with one byte of row padding.
    var bytes = Data(repeating: 0, count: 58)
    bytes[0] = 66; bytes[1] = 77; bytes[2] = 58; bytes[10] = 54; bytes[14] = 40
    bytes[18] = 1; bytes[22] = 1; bytes[26] = 1; bytes[28] = 24; bytes[34] = 4; bytes[56] = 255
    try bytes.write(to: bmp)
    guard let image = NSBitmapImageRep(data: bytes), let data = image.representation(using: .png, properties: [:]) else {
        throw Failure("Could not encode the fixture")
    }
    try data.write(to: png)
    try bytes.prefix(4).write(to: corrupt)
    try exercise(cold: nil, files: [bmp, bmp, png], corrupt: nil)
    try exercise(cold: png, files: [bmp, png], corrupt: corrupt)
}

do { try run() }
catch {
    fputs("Finder integration failure: \(error)\n", stderr)
    exit(1)
}
