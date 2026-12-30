import Foundation
import OSLog

@MainActor
enum Trace {
    private static let log = Logger(subsystem: "dev.taeyoung.sori", category: "dictation")
    private static var origin = ContinuousClock.now

    static func begin(_ event: String) {
        origin = .now
        mark(event)
    }

    static func mark(_ event: String) {
        #if DEBUG
        let elapsed = (ContinuousClock.now - origin) / .milliseconds(1)
        let memory = os_proc_available_memory() / 1_048_576
        let line = "\(Date.now.ISO8601Format()) +\(Int(elapsed))ms free=\(memory)MB \(event)\n"
        log.info("\(line, privacy: .public)")
        write(line)
        #endif
    }

    private static func write(_ line: String) {
        guard let folder = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: SharedStore.group) else { return }
        let url = folder.appending(path: "Library/Caches/trace.log")
        guard let handle = try? FileHandle(forWritingTo: url) else {
            try? Data(line.utf8).write(to: url)
            return
        }
        defer { try? handle.close() }
        _ = try? handle.seekToEnd()
        try? handle.write(contentsOf: Data(line.utf8))
    }
}
