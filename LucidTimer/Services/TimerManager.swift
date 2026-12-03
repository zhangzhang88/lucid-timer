import Foundation
import Combine
import Darwin

@MainActor
public final class TimerManager: ObservableObject {
    @Published public private(set) var timers: [TimerItem] = []
    @Published public private(set) var now: TimeInterval

    public var onTimerCreated: ((TimerItem) -> Void)?
    public var onTimerRemoved: ((UUID) -> Void)?
    public var onTimerCompleted: ((UUID) -> Void)?
    public var onPreparationTick: ((Int) -> Void)?
    public var onTimerStarted: (() -> Void)?

    private let clock: @Sendable () -> TimeInterval
    private var ticker: Timer?
    private var tickerInterval: TimeInterval?
    private let autoStartTicker: Bool
    private var lastPreparationSecond: [UUID: Int] = [:]

    public nonisolated static func continuousNow() -> TimeInterval {
        TimeInterval(clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)) / 1_000_000_000.0
    }

    public init(
        clock: @escaping @Sendable () -> TimeInterval = { TimerManager.continuousNow() },
        autoStartTicker: Bool = true
    ) {
        self.clock = clock
        self.autoStartTicker = autoStartTicker
        self.now = clock()
    }

    isolated deinit { ticker?.invalidate() }

    @discardableResult
    public func createTimer(from input: String, preparationSeconds: Int = 5) -> TimerItem? {
        guard let duration = DurationParser.parse(input) else { return nil }
        return createTimer(duration: duration, preparationSeconds: preparationSeconds)
    }

    @discardableResult
    public func createTimer(
        duration: TimeInterval,
        label: String? = nil,
        preparationSeconds: Int = 5
    ) -> TimerItem {
        let current = clock()
        now = current
        let safeDuration = max(0.001, duration)
        let safePrep = max(0, preparationSeconds)
        let item = TimerItem(
            totalDuration: safeDuration,
            durationLabel: label,
            state: safePrep > 0
                ? .preparing(deadline: current + Double(safePrep), duration: safeDuration)
                : .running(deadline: current + safeDuration),
            preparationSeconds: safePrep
        )
        timers.insert(item, at: 0)
        if safePrep > 0 {
            lastPreparationSecond[item.id] = safePrep
            onPreparationTick?(safePrep)
        } else {
            onTimerStarted?()
        }
        updateTickerIfNeeded()
        onTimerCreated?(item)
        return item
    }

    @discardableResult
    public func createStopwatch(
        label: String? = nil,
        preparationSeconds: Int = 5
    ) -> TimerItem {
        let current = clock()
        now = current
        let trimmedLabel = label?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let resolvedLabel = trimmedLabel.isEmpty ? "Stopwatch" : trimmedLabel
        let safePrep = max(0, preparationSeconds)
        let item = TimerItem(
            totalDuration: 60,
            durationLabel: resolvedLabel,
            state: safePrep > 0
                ? .preparing(deadline: current + Double(safePrep), duration: 0)
                : .stopwatchRunning(startedAt: current),
            preparationSeconds: safePrep,
            mode: .stopwatch
        )
        timers.insert(item, at: 0)
        if safePrep > 0 {
            lastPreparationSecond[item.id] = safePrep
            onPreparationTick?(safePrep)
        } else {
            onTimerStarted?()
        }
        updateTickerIfNeeded()
        onTimerCreated?(item)
        return item
    }

    public func pause(id: UUID) {
        guard let index = timers.firstIndex(where: { $0.id == id }) else { return }
        let current = clock()
        now = current
        switch timers[index].state {
        case .running:
            let rem = timers[index].remaining(at: current)
            if rem <= 0 {
                timers[index].completedCount += 1
                timers[index].state = .completed(since: current)
                onTimerCompleted?(id)
            } else {
                timers[index].state = .paused(remaining: rem)
            }
        case .stopwatchRunning(let startedAt):
            timers[index].state = .stopwatchPaused(elapsed: max(0, current - startedAt))
        case .preparing:
            if timers[index].isStopwatch {
                timers[index].state = .stopwatchPaused(elapsed: 0)
            } else {
                // Cancelling the preparation leaves the timer paused at its full duration.
                timers[index].state = .paused(remaining: timers[index].totalDuration)
            }
            lastPreparationSecond.removeValue(forKey: id)
        case .paused, .completed, .stopwatchPaused:
            return
        }
        updateTickerIfNeeded()
    }

    public func resume(id: UUID) {
        guard let index = timers.firstIndex(where: { $0.id == id }) else { return }
        let current = clock()
        now = current
        switch timers[index].state {
        case .paused(let rem):
            timers[index].state = .running(deadline: current + rem)
        case .stopwatchPaused(let elapsed):
            timers[index].state = .stopwatchRunning(startedAt: current - elapsed)
        case .preparing, .running, .completed, .stopwatchRunning:
            return
        }
        onTimerStarted?()
        updateTickerIfNeeded()
    }

    public func resetStopwatch(id: UUID) {
        guard let index = timers.firstIndex(where: { $0.id == id }),
              timers[index].isStopwatch else { return }
        now = clock()
        lastPreparationSecond.removeValue(forKey: id)
        timers[index].state = .stopwatchPaused(elapsed: 0)
        updateTickerIfNeeded()
    }

    public func restart(id: UUID) {
        guard let index = timers.firstIndex(where: { $0.id == id }) else { return }
        let current = clock()
        now = current
        let prep = timers[index].preparationSeconds
        if prep > 0 {
            timers[index].state = .preparing(
                deadline: current + Double(prep),
                duration: timers[index].totalDuration
            )
            lastPreparationSecond[id] = prep
            onPreparationTick?(prep)
        } else {
            lastPreparationSecond.removeValue(forKey: id)
            timers[index].state = .running(deadline: current + timers[index].totalDuration)
            onTimerStarted?()
        }
        updateTickerIfNeeded()
    }

    public func togglePauseResume(id: UUID) {
        guard let item = timers.first(where: { $0.id == id }) else { return }
        switch item.state {
        case .running, .stopwatchRunning, .preparing: pause(id: id)
        case .paused, .stopwatchPaused: resume(id: id)
        case .completed: restart(id: id)
        }
    }

    public func deleteTimer(id: UUID) {
        guard let index = timers.firstIndex(where: { $0.id == id }) else { return }
        timers.remove(at: index)
        lastPreparationSecond.removeValue(forKey: id)
        updateTickerIfNeeded()
        onTimerRemoved?(id)
    }

    public func timer(for id: UUID) -> TimerItem? { timers.first { $0.id == id } }

    public func tick() {
        let current = clock()
        now = current
        var completedIDs: [UUID] = []
        var preparationTicks: [Int] = []
        var didStart = false

        for idx in timers.indices {
            switch timers[idx].state {
            case .preparing(let deadline, let duration):
                let remaining = max(0, deadline - current)
                if remaining <= 0 {
                    if timers[idx].isStopwatch {
                        timers[idx].state = .stopwatchRunning(startedAt: current)
                    } else {
                        timers[idx].state = .running(deadline: current + duration)
                    }
                    lastPreparationSecond.removeValue(forKey: timers[idx].id)
                    didStart = true
                } else {
                    let second = Int(ceil(remaining))
                    if lastPreparationSecond[timers[idx].id] != second {
                        lastPreparationSecond[timers[idx].id] = second
                        preparationTicks.append(second)
                    }
                }
            case .running(let deadline):
                if deadline <= current {
                    timers[idx].completedCount += 1
                    timers[idx].state = .completed(since: current)
                    completedIDs.append(timers[idx].id)
                }
            case .paused, .completed, .stopwatchRunning, .stopwatchPaused:
                break
            }
        }

        preparationTicks.forEach { onPreparationTick?($0) }
        if didStart { onTimerStarted?() }
        completedIDs.forEach { onTimerCompleted?($0) }
        updateTickerIfNeeded()
    }

    private func updateTickerIfNeeded() {
        guard autoStartTicker else { return }
        let desiredInterval: TimeInterval?
        if timers.contains(where: { $0.isRunning || $0.isPreparing }) {
            desiredInterval = 0.1
        } else if timers.contains(where: { $0.isCompleted }) {
            desiredInterval = 1.0
        } else {
            desiredInterval = nil
        }

        guard desiredInterval != tickerInterval else { return }
        ticker?.invalidate()
        ticker = nil
        tickerInterval = desiredInterval

        guard let interval = desiredInterval else { return }
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in self?.tick() }
        }
        RunLoop.main.add(timer, forMode: .common)
        ticker = timer
    }
}