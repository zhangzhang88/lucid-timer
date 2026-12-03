import Foundation

public struct TimerItem: Identifiable, Sendable, Equatable {
    public enum Mode: Sendable, Equatable {
        case countdown
        case stopwatch
    }

    public enum State: Sendable, Equatable {
        case preparing(deadline: TimeInterval, duration: TimeInterval)
        case running(deadline: TimeInterval)
        case paused(remaining: TimeInterval)
        case completed(since: TimeInterval)
        case stopwatchRunning(startedAt: TimeInterval)
        case stopwatchPaused(elapsed: TimeInterval)
    }

    public let id: UUID
    public let totalDuration: TimeInterval
    public let durationLabel: String
    public var state: State
    public var completedCount: Int
    public let preparationSeconds: Int
    public let mode: Mode

    public init(
        id: UUID = UUID(),
        totalDuration: TimeInterval,
        durationLabel: String? = nil,
        state: State,
        completedCount: Int = 0,
        preparationSeconds: Int = 0,
        mode: Mode = .countdown
    ) {
        self.id = id
        self.totalDuration = max(0.001, totalDuration)
        self.durationLabel = durationLabel ?? DurationParser.formatDurationLabel(totalDuration)
        self.state = state
        self.completedCount = max(0, completedCount)
        self.preparationSeconds = max(0, preparationSeconds)
        self.mode = mode
    }

    public var isStopwatch: Bool {
        mode == .stopwatch
    }

    public var isPreparing: Bool {
        if case .preparing = state { return true }
        return false
    }

    public var isRunning: Bool {
        switch state {
        case .running, .stopwatchRunning: return true
        default: return false
        }
    }

    public var isPaused: Bool {
        switch state {
        case .paused, .stopwatchPaused: return true
        default: return false
        }
    }

    public var isCompleted: Bool {
        if case .completed = state { return true }
        return false
    }

    public func remaining(at now: TimeInterval) -> TimeInterval {
        switch state {
        case .preparing(let deadline, _):
            return max(0, deadline - now)
        case .running(let deadline):
            return max(0, deadline - now)
        case .paused(let remaining):
            return max(0, remaining)
        case .completed, .stopwatchRunning, .stopwatchPaused:
            return 0
        }
    }

    public func elapsed(at now: TimeInterval) -> TimeInterval {
        switch state {
        case .stopwatchRunning(let startedAt):
            return max(0, now - startedAt)
        case .stopwatchPaused(let elapsed):
            return max(0, elapsed)
        case .preparing, .running, .paused, .completed:
            return 0
        }
    }

    public func progress(at now: TimeInterval) -> Double {
        switch state {
        case .preparing:
            return 1
        case .stopwatchRunning, .stopwatchPaused:
            let e = elapsed(at: now)
            let cycle = e.truncatingRemainder(dividingBy: 60.0)
            if e > 0 && cycle == 0 { return 1 }
            return min(1, max(0, cycle / 60.0))
        case .running, .paused, .completed:
            let rem = remaining(at: now)
            guard totalDuration > 0 else { return 0 }
            return min(1, max(0, rem / totalDuration))
        }
    }

    public func restElapsed(at now: TimeInterval) -> TimeInterval? {
        guard case .completed(let since) = state else { return nil }
        return max(0, now - since)
    }
}
