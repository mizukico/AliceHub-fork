import Foundation
import UIKit

/// Logs on disk, for a phone with no Mac attached (2026-12-08). `NSLog` and the engine's stderr writes both go to
/// `STDERR_FILENO`, so that descriptor is pointed at a pipe: a background reader copies every line into
/// `Documents/Logs/zcontrol-<stamp>.log` and echoes it to the original stderr, so a console still sees it.
/// A file is capped at 2 MB and only the newest five are kept.
final class ZLogFiles {
    static let shared = ZLogFiles()

    private let queue = DispatchQueue(label: "zcontrol.logfile", qos: .utility)
    private var alive: DispatchSourceTimer?
    private var stats: DispatchSourceTimer?
    /// Wall-clock stamp for the lines engine stderr does not stamp itself.
    private static let clock: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss.SSS"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        return formatter
    }()
    private var handle: FileHandle?
    private var reader: FileHandle?
    private var originalStderr: Int32 = -1
    private var written = 0
    private let maxBytes = 2 * 1024 * 1024
    private let maxFiles = 5

    private(set) var current: URL?

    private init() {}

    /// Directory the logs live in, created on first use.
    static var directory: URL {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        return documents.appendingPathComponent("Logs", isDirectory: true)
    }

    func start() {
        guard handle == nil else { return }
        let folder = ZLogFiles.directory
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        prune(folder)
        guard openNewFile(in: folder) else { return }

        var descriptors: [Int32] = [0, 0]
        guard pipe(&descriptors) == 0 else { return }
        originalStderr = dup(STDERR_FILENO)
        dup2(descriptors[1], STDERR_FILENO)
        close(descriptors[1])
        let reader = FileHandle(fileDescriptor: descriptors[0], closeOnDealloc: false)
        self.reader = reader
        reader.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard !data.isEmpty, let self else { return }
            if self.originalStderr >= 0 {
                data.withUnsafeBytes { buffer in
                    _ = write(self.originalStderr, buffer.baseAddress, data.count)
                }
            }
            self.queue.async { self.append(data) }
        }
        // A heartbeat on the log queue: even with no events at all, the file proves the app kept running.
        let alive = DispatchSource.makeTimerSource(queue: queue)
        alive.schedule(deadline: .now() + 2, repeating: 2)
        alive.setEventHandler { [weak self] in
            guard let self, let handle = self.handle else { return }
            let line = "[t=\(Self.clock.string(from: Date()))] [ZControl] alive \(ZDiagState.shared.snapshot)\n"
            handle.write(Data(line.utf8))
            try? handle.synchronize()
        }
        alive.resume()
        self.alive = alive
        // Ten-second cost report and a forced flush whenever the app leaves the foreground.
        let stats = DispatchSource.makeTimerSource(queue: queue)
        stats.schedule(deadline: .now() + 10, repeating: 10)
        stats.setEventHandler { [weak self] in self?.reportStats() }
        stats.resume()
        self.stats = stats
        NotificationCenter.default.addObserver(forName: UIApplication.willResignActiveNotification,
                                               object: nil, queue: nil) { [weak self] _ in
            guard let self else { return }
            self.queue.async { self.flushPending() }
        }
        archiveIncidentIfNeeded(in: folder)
        NSLog("[ZControl] log file %@", current?.path ?? "none")
    }

    /// The newest log, for the export sheet.
    func newest() -> URL? {
        current ?? (try? FileManager.default.contentsOfDirectory(at: ZLogFiles.directory,
                                                                  includingPropertiesForKeys: nil))?
            .filter { $0.pathExtension == "log" }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
            .first
    }

    // MARK: - private

    /// Lines that must reach the disk immediately: the ones that prove a freeze happened or a page opened.
    private static let criticalTags = ["alive", "freeze dump", "freeze summary", "main stall", "frame gap big",
                                       "card open", "card closed", "failed", "error", "incident"]
    private var pending = Data()
    private var lastFlush = CFAbsoluteTimeGetCurrent()
    private var perSecond: [String: Int] = [:]
    private var suppressed: [String: Int] = [:]
    private var second = 0
    private var linesWritten = 0
    private var flushes = 0
    private var ioMs = 0.0
    private let ratePerSecond = 20
    private let flushInterval = 0.25

    private func append(_ data: Data) {
        guard let handle else { return }
        let now = CFAbsoluteTimeGetCurrent()
        let currentSecond = Int(now)
        if currentSecond != second {
            second = currentSecond
            perSecond.removeAll()
            if !suppressed.isEmpty {
                for (label, count) in suppressed {
                    pending.append(Data("[t=\(Self.clock.string(from: Date()))] [ZControl] suppressed label=\(label) count=\(count)\n".utf8))
                }
                suppressed.removeAll()
            }
        }
        let text = String(decoding: data, as: UTF8.self)
        for raw in text.split(separator: "\n", omittingEmptySubsequences: false) {
            let trimmed = raw.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty else { continue }
            let isCritical = Self.criticalTags.contains { trimmed.contains($0) }
            var label = "other"
            if let range = trimmed.range(of: "\\[ZControl\\] ([a-z]+)", options: .regularExpression) {
                label = String(trimmed[range]).replacingOccurrences(of: "[ZControl] ", with: "")
            }
            // Ordinary lines are capped per label per second; the overflow is counted and merged into one line.
            if !isCritical {
                let seen = perSecond[label, default: 0] + 1
                perSecond[label] = seen
                if seen > ratePerSecond {
                    suppressed[label, default: 0] += 1
                    continue
                }
            }
            // NSLog already stamps its own lines; engine stderr does not, and a blank stretch is what shows the freeze.
            let stamped: String
            if trimmed.range(of: #"^\d{4}-\d{2}-\d{2} "#, options: .regularExpression) != nil {
                stamped = String(raw) + "\n"
            } else {
                stamped = "[t=\(Self.clock.string(from: Date()))] " + raw + "\n"
            }
            if isCritical {
                writeNow(Data(stamped.utf8), handle: handle)
            } else {
                pending.append(Data(stamped.utf8))
            }
        }
        // Ordinary lines reach the disk at most four times a second, not once per line.
        if !pending.isEmpty, now - lastFlush >= flushInterval {
            writeNow(pending, handle: handle)
            pending.removeAll()
            lastFlush = now
        }
    }

    private func writeNow(_ data: Data, handle: FileHandle) {
        let started = CFAbsoluteTimeGetCurrent()
        handle.write(data)
        try? handle.synchronize()
        ioMs += (CFAbsoluteTimeGetCurrent() - started) * 1000
        flushes += 1
        linesWritten += data.reduce(0) { $0 + ($1 == 10 ? 1 : 0) }
        written += data.count
        if written > maxBytes {
            let folder = ZLogFiles.directory
            handle.closeFile()
            self.handle = nil
            _ = openNewFile(in: folder)
            prune(folder)
        }
    }

    private func flushPending() {
        guard let handle, !pending.isEmpty else { return }
        writeNow(pending, handle: handle)
        pending.removeAll()
        lastFlush = CFAbsoluteTimeGetCurrent()
    }

    /// Ten-second cost report: the criterion is under 1 % of the wall clock.
    private func reportStats() {
        guard let handle else { return }
        let line = "[t=\(Self.clock.string(from: Date()))] [ZControl] log stats lines=\(linesWritten) flushed=\(flushes) ms=\(Int(ioMs))\n"
        writeNow(Data(line.utf8), handle: handle)
        linesWritten = 0
        flushes = 0
        ioMs = 0
    }

    @discardableResult
    private func openNewFile(in folder: URL) -> Bool {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        var url = folder.appendingPathComponent("zcontrol-\(formatter.string(from: Date())).log")
        var index = 1
        while FileManager.default.fileExists(atPath: url.path) {
            url = folder.appendingPathComponent("zcontrol-\(formatter.string(from: Date()))-\(index).log")
            index += 1
        }
        // UTF-8 with a BOM: the file is UTF-8 throughout, and the BOM stops Windows/handheld viewers from opening it as
        // GBK (which turned 手柄与触控 into 鎵嬫焺涓庤Е鎺? in the device log).
        FileManager.default.createFile(atPath: url.path, contents: Data([0xEF, 0xBB, 0xBF]))
        guard let file = try? FileHandle(forWritingAtPath: url.path) else { return false }
        // A fresh file handle starts at offset 0: without this seek the first written line overwrites the BOM. The device
        // log started with 5B 74 3D (`[t=`), not EF BB BF, which is exactly that (2026-12-08).
        try? file.seekToEnd()
        handle = file
        current = url
        written = 0
        return true
    }

    /// A log from the previous run that contains a stall is copied into `Logs/incidents` before it can rotate away, so the
    /// user only has to reopen the app and fetch that folder (2026-12-08).
    private func archiveIncidentIfNeeded(in folder: URL) {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil))?
            .filter { $0.pathExtension == "log" }
            .sorted { $0.lastPathComponent > $1.lastPathComponent } ?? []
        guard let previous = files.first(where: { $0 != current }) else { return }
        guard let text = try? String(contentsOf: previous, encoding: .utf8) else { return }
        var reasons: [String] = []
        if text.contains("main stall") { reasons.append("main-stall") }
        if text.contains("frame gap big") { reasons.append("frame-gap-big") }
        if text.contains("frame gap ms=") { reasons.append("frame-gap") }
        guard !reasons.isEmpty else { return }
        let incidents = folder.appendingPathComponent("incidents", isDirectory: true)
        try? FileManager.default.createDirectory(at: incidents, withIntermediateDirectories: true)
        let destination = incidents.appendingPathComponent(previous.lastPathComponent)
        try? FileManager.default.removeItem(at: destination)
        guard (try? FileManager.default.copyItem(at: previous, to: destination)) != nil else { return }
        let kept = (try? FileManager.default.contentsOfDirectory(at: incidents, includingPropertiesForKeys: nil))?
            .sorted { $0.lastPathComponent > $1.lastPathComponent } ?? []
        for old in kept.dropFirst(3) { try? FileManager.default.removeItem(at: old) }
        NSLog("[ZControl] incident log archived %@ reasons=%@", destination.lastPathComponent,
              reasons.joined(separator: ","))
    }

    private func prune(_ folder: URL) {
        guard let files = try? FileManager.default.contentsOfDirectory(at: folder,
                                                                       includingPropertiesForKeys: nil) else { return }
        let logs = files.filter { $0.pathExtension == "log" }.sorted { $0.lastPathComponent > $1.lastPathComponent }
        for old in logs.dropFirst(maxFiles) {
            try? FileManager.default.removeItem(at: old)
        }
    }
}
