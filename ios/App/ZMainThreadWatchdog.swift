import Foundation
import QuartzCore
import UIKit

/// Main-thread stall watchdog (2026-12-07). The user reports the gamepad, modifier and guide pages sometimes freeze for
/// seconds; that can only be the main thread blocked, so this records it: a background timer heartbeats every 50 ms, a
/// main-run-loop timer refreshes "last activity", and a gap over 300 ms is logged with the label of the operation that
/// was running. Observation only: it changes no behaviour.
final class ZMainThreadWatchdog {
    static let shared = ZMainThreadWatchdog()

    private let queue = DispatchQueue(label: "zcontrol.main-thread-watchdog", qos: .utility)
    private let lock = NSLock()
    private var source: DispatchSourceTimer?
    private var mainTimer: Timer?
    private var lastMain: CFAbsoluteTime = CFAbsoluteTimeGetCurrent()
    private var label = "idle"
    /// The operation that finished last. `label` is "idle" whenever nothing is running, so a frame gap that starts
    /// after an operation ended could never be attributed; this keeps the name (#W1465 3).
    private var lastAction = "none"
    private var started = false
    private var pingSerial = 0
    private var pending: [Int: CFAbsoluteTime] = [:]
    private var reported = false

    private init() {}

    func start() {
        lock.lock()
        if started {
            lock.unlock()
            return
        }
        started = true
        lock.unlock()

        // A round-trip probe: the background side stamps a ping, hops to the main queue and stamps it again. If the main
        // thread is blocked, the second half never runs and the gap is the stall. This does not depend on any UI pass,
        // which is why it catches a frozen main thread the old timer-based version missed (2026-12-08: 12 s with 0 lines).
        let source = DispatchSource.makeTimerSource(queue: queue)
        source.schedule(deadline: .now() + 0.2, repeating: 0.2)
        source.setEventHandler { [weak self] in self?.ping() }
        source.resume()
        self.source = source
        NSLog("[ZControl] main thread watchdog started ping=200ms threshold=300ms")
    }

    private func ping() {
        lock.lock()
        pingSerial += 1
        let serial = pingSerial
        let during = label
        pending[serial] = CFAbsoluteTimeGetCurrent()
        let now = CFAbsoluteTimeGetCurrent()
        let stale = pending.min { $0.value < $1.value }
        let backlog = pending.count
        lock.unlock()
        // An earlier ping that never came back is the proof: the main queue is not draining.
        if let oldest = stale, now - oldest.value > 0.3 {
            NSLog("[ZControl] main stall ms=%d during=%@ pendingPings=%d",
                  Int((now - oldest.value) * 1000), during, backlog)
        }
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.lock.lock()
            self.pending.removeValue(forKey: serial)
            self.lock.unlock()
        }
    }
    /// The operation now running on the main thread; the stall line reports it.
    func begin(_ label: String) {
        ZDiagState.shared.set(label: label)
        lock.lock()
        self.label = label
        lastMain = CFAbsoluteTimeGetCurrent()
        lock.unlock()
    }

    /// The operation currently running, for the frame-gap lines.
    var currentLabel: String {
        lock.lock()
        defer { lock.unlock() }
        return label
    }

    /// The operation that ended most recently, for a gap that starts after it: "idle" alone explains nothing.
    var lastActionLabel: String {
        lock.lock()
        defer { lock.unlock() }
        return lastAction
    }

    func end() {
        lock.lock()
        // Only a real operation becomes the remembered one: an overlapping scroll that already reset the label must not
        // erase the card/panel name the next frame gap needs.
        if label != "idle" { lastAction = label }
        label = "idle"
        lastMain = CFAbsoluteTimeGetCurrent()
        lock.unlock()
    }

    private func touchMain() {
        lock.lock()
        lastMain = CFAbsoluteTimeGetCurrent()
        lock.unlock()
    }

    private func check() {
        lock.lock()
        let last = lastMain
        let during = label
        lock.unlock()
        let gap = (CFAbsoluteTimeGetCurrent() - last) * 1000
        guard gap > 300 else { return }
        NSLog("[ZControl] main stall ms=%d during=%@", Int(gap), during)
    }
}

/// The last thing the main thread did, readable from the log queue: the `alive` heartbeat prints it, so a frozen run still
/// shows what it was doing just before it stopped (2026-12-08).
final class ZDiagState {
    static let shared = ZDiagState()
    private let lock = NSLock()
    private var label = "idle"
    private var touch = "none"
    private var engine = "none"
    private var card = "none"

    func set(label value: String) { lock.lock(); label = value; lock.unlock() }
    func set(touch value: String) { lock.lock(); touch = value; lock.unlock() }
    func set(engine value: String) { lock.lock(); engine = value; lock.unlock() }
    func set(card value: String) { lock.lock(); card = value; lock.unlock() }

    var snapshot: String {
        lock.lock()
        defer { lock.unlock() }
        return "label=\(label) card=\(card) lastTouch=\(touch) engine=\(engine)"
    }
}

/// The frame timeline, in memory only: the last 600 display-link timestamps. Every two seconds it looks for a frame gap
/// and writes the surrounding frames plus the operation label, so a freeze is recorded even though the main thread could
/// not write anything while it was stuck (2026-12-08).
final class ZFreezeRecorder {
    static let shared = ZFreezeRecorder()
    private let lock = NSLock()
    private var stamps: [CFTimeInterval] = []
    private let capacity = 600
    private var reported = 0.0

    func frame(at time: CFTimeInterval) {
        lock.lock()
        stamps.append(time)
        if stamps.count > capacity { stamps.removeFirst(stamps.count - capacity) }
        lock.unlock()
    }

    func check(now: CFTimeInterval, label: String) {
        lock.lock()
        let snapshot = stamps
        lock.unlock()
        let window = snapshot.filter { $0 >= now - 2 }
        guard window.count > 1 else { return }
        var worst: CFTimeInterval = 0
        var worstIndex = 0
        for index in 1..<window.count {
            let gap = window[index] - window[index - 1]
            if gap > worst {
                worst = gap
                worstIndex = index
            }
        }
        let gapMs = worst * 1000
        guard gapMs > 100 else { return }
        if abs(gapMs - reported) < 1 { return }
        reported = gapMs
        let base = snapshot.count - window.count
        let start = max(0, base + worstIndex - 60)
        let end = min(snapshot.count - 1, base + worstIndex + 60)
        let from = snapshot[start]
        let to = snapshot[end]
        NSLog("[ZControl] freeze dump gapMs=%.0f from=%.3f to=%.3f frames=%d",
              gapMs, from, to, end - start + 1)
        let frozen = Double(to - from) * 1000
        NSLog("[ZControl] freeze summary gapMs=%.0f totalFrozenMs=%.0f lastLabel=%@ %@",
              gapMs, frozen, label, ZDiagState.shared.snapshot)
    }
}

/// Times the pages' layout passes: one line per pass over 4 ms, and a two-second summary, so "a scroll runs dozens of
/// layouts per second" can be told apart from "the blur re-composites" with numbers (2026-12-08).
final class ZLayoutStats {
    static let shared = ZLayoutStats()

    private let lock = NSLock()
    private var count = 0
    private var total = 0.0
    private var maxMs = 0.0
    private var timer: Timer?

    private init() {}

    func record(_ ms: Double, page: String) {
        lock.lock()
        count += 1
        total += ms
        maxMs = max(maxMs, ms)
        lock.unlock()
        if ms > 4 {
            NSLog("[ZControl] layout cost ms=%.1f page=%@", ms, page)
        }
        guard timer == nil else { return }
        let created = Timer(timeInterval: 2, repeats: true) { [weak self] _ in self?.flush() }
        RunLoop.main.add(created, forMode: .common)
        timer = created
    }

    private func flush() {
        lock.lock()
        let passes = count
        let sum = total
        let worst = maxMs
        count = 0
        total = 0
        maxMs = 0
        lock.unlock()
        guard passes > 0 else { return }
        NSLog("[ZControl] layout stats count=%d totalMs=%.1f maxMs=%.1f", passes, sum, worst)
    }
}

func ZMeasure<T>(_ label: String, _ body: () -> T) -> T {
    let started = CFAbsoluteTimeGetCurrent()
    ZMainThreadWatchdog.shared.begin(label)
    defer {
        ZMainThreadWatchdog.shared.end()
        let ms = (CFAbsoluteTimeGetCurrent() - started) * 1000
        if ms >= 50 {
            NSLog("[ZControl] op %@ ms=%.1f", label, ms)
        }
    }
    return body()
}

/// Times one phase and always logs it: the staged measurements that decide what the multi-second stall really is
/// (user, 2026-12-07). No threshold: a phase that costs 3 ms is information too.
@discardableResult
func ZTimed<T>(_ label: String, _ body: () -> T) -> T {
    let started = CFAbsoluteTimeGetCurrent()
    let value = body()
    let ms = (CFAbsoluteTimeGetCurrent() - started) * 1000
    NSLog("[ZControl] timing %@ ms=%.1f", label, ms)
    return value
}
