import XCTest
@testable import LucidTimer

private final class FakeClock: @unchecked Sendable {
    var now: TimeInterval = 1000.0
}

@MainActor
final class TimerManagerTests: XCTestCase {
    func testDeadlineBasedCountdownAvoidsDrift() {
        let clock = FakeClock()
        let manager = TimerManager(clock: { clock.now }, autoStartTicker: false)

        let item = try! XCTUnwrap(manager.createTimer(from: "1 min", preparationSeconds: 0))
        XCTAssertEqual(item.remaining(at: clock.now), 60, accuracy: 0.001)

        // Simulate irregular tick intervals without per-second decrement drift
        clock.now += 17.35
        manager.tick()

        let updated = try! XCTUnwrap(manager.timer(for: item.id))
        XCTAssertEqual(updated.remaining(at: manager.now), 42.65, accuracy: 0.001)
        XCTAssertTrue(updated.isRunning)

        clock.now += 42.65
        manager.tick()

        let completed = try! XCTUnwrap(manager.timer(for: item.id))
        XCTAssertTrue(completed.isCompleted)
        XCTAssertEqual(completed.remaining(at: manager.now), 0, accuracy: 0.001)
    }

    func testPauseAndResumePreserveRemainingTime() throws {
        let clock = FakeClock()
        let manager = TimerManager(clock: { clock.now }, autoStartTicker: false)

        let item = try XCTUnwrap(manager.createTimer(from: "25 minutes", preparationSeconds: 0))
        XCTAssertEqual(item.completedCount, 0)
        clock.now += 300 // 5 minutes elapsed -> 20 minutes remaining
        manager.pause(id: item.id)

        // Advance clock by 1 hour while paused; remaining must not change
        clock.now += 3600
        manager.tick()

        let paused = try XCTUnwrap(manager.timer(for: item.id))
        XCTAssertTrue(paused.isPaused)
        XCTAssertEqual(paused.completedCount, 0)
        XCTAssertEqual(paused.remaining(at: manager.now), 1200, accuracy: 0.001)

        manager.resume(id: item.id)
        clock.now += 200
        manager.tick()

        let resumed = try XCTUnwrap(manager.timer(for: item.id))
        XCTAssertTrue(resumed.isRunning)
        XCTAssertEqual(resumed.completedCount, 0)
        XCTAssertEqual(resumed.remaining(at: manager.now), 1000, accuracy: 0.001)
    }

    func testIndependentTimersAndDeletion() throws {
        let clock = FakeClock()
        let manager = TimerManager(clock: { clock.now }, autoStartTicker: false)

        var removedIDs: [UUID] = []
        manager.onTimerRemoved = { removedIDs.append($0) }

        let shortTimer = try XCTUnwrap(manager.createTimer(from: "10 sec", preparationSeconds: 0))
        let longTimer = try XCTUnwrap(manager.createTimer(from: "1 hr, 20 min, 10 sec", preparationSeconds: 0))

        manager.pause(id: longTimer.id)
        clock.now += 15
        manager.tick()

        XCTAssertTrue(try XCTUnwrap(manager.timer(for: shortTimer.id)).isCompleted)
        XCTAssertTrue(try XCTUnwrap(manager.timer(for: longTimer.id)).isPaused)
        XCTAssertEqual(
            try XCTUnwrap(manager.timer(for: longTimer.id)).remaining(at: manager.now),
            4810,
            accuracy: 0.001
        )

        manager.deleteTimer(id: shortTimer.id)
        XCTAssertNil(manager.timer(for: shortTimer.id))
        XCTAssertEqual(removedIDs, [shortTimer.id])
    }

    func testFiveSecondPreparationCountdownAndStartTransition() throws {
        let clock = FakeClock()
        let manager = TimerManager(clock: { clock.now }, autoStartTicker: false)

        var prepTicks: [Int] = []
        var startCount = 0
        var completedIDs: [UUID] = []
        manager.onPreparationTick = { prepTicks.append($0) }
        manager.onTimerStarted = { startCount += 1 }
        manager.onTimerCompleted = { completedIDs.append($0) }

        let item = try XCTUnwrap(manager.createTimer(from: "10 sec"))
        XCTAssertTrue(item.isPreparing)
        XCTAssertEqual(item.preparationSeconds, 5)
        XCTAssertEqual(prepTicks, [5])
        XCTAssertEqual(startCount, 0)

        for _ in 0..<4 {
            clock.now += 1.0
            manager.tick()
        }
        XCTAssertEqual(prepTicks, [5, 4, 3, 2, 1])
        XCTAssertTrue(try XCTUnwrap(manager.timer(for: item.id)).isPreparing)

        clock.now += 1.0
        manager.tick()
        let running = try XCTUnwrap(manager.timer(for: item.id))
        XCTAssertTrue(running.isRunning)
        XCTAssertEqual(startCount, 1)
        XCTAssertEqual(running.remaining(at: manager.now), 10.0, accuracy: 0.001)

        clock.now += 10.0
        manager.tick()
        XCTAssertTrue(try XCTUnwrap(manager.timer(for: item.id)).isCompleted)
        XCTAssertEqual(completedIDs, [item.id])
    }

    func testRestartPreservesFiveSecondPreparationSetting() throws {
        let clock = FakeClock()
        let manager = TimerManager(clock: { clock.now }, autoStartTicker: false)

        var prepTicks: [Int] = []
        var startCount = 0
        manager.onPreparationTick = { prepTicks.append($0) }
        manager.onTimerStarted = { startCount += 1 }

        let item = try XCTUnwrap(manager.createTimer(from: "10 sec"))
        XCTAssertEqual(item.completedCount, 0)
        XCTAssertEqual(prepTicks, [5])

        clock.now += 5.0
        manager.tick()
        XCTAssertEqual(startCount, 1)
        XCTAssertEqual(try XCTUnwrap(manager.timer(for: item.id)).completedCount, 0)

        clock.now += 10.0
        manager.tick()
        let firstDone = try XCTUnwrap(manager.timer(for: item.id))
        XCTAssertTrue(firstDone.isCompleted)
        XCTAssertEqual(firstDone.completedCount, 1)

        // Restarting a 5-sec-prep timer must run the 5-sec prep countdown again, keeping completedCount == 1
        prepTicks.removeAll()
        manager.togglePauseResume(id: item.id)
        let secondPrep = try XCTUnwrap(manager.timer(for: item.id))
        XCTAssertTrue(secondPrep.isPreparing)
        XCTAssertEqual(secondPrep.completedCount, 1)
        XCTAssertEqual(prepTicks, [5])
        XCTAssertEqual(startCount, 1)

        for _ in 0..<4 {
            clock.now += 1.0
            manager.tick()
        }
        XCTAssertEqual(prepTicks, [5, 4, 3, 2, 1])

        clock.now += 1.0
        manager.tick()
        XCTAssertTrue(try XCTUnwrap(manager.timer(for: item.id)).isRunning)
        XCTAssertEqual(startCount, 2)

        clock.now += 10.0
        manager.tick()
        let secondDone = try XCTUnwrap(manager.timer(for: item.id))
        XCTAssertTrue(secondDone.isCompleted)
        XCTAssertEqual(secondDone.completedCount, 2)

        prepTicks.removeAll()
        manager.togglePauseResume(id: item.id)
        let thirdPrep = try XCTUnwrap(manager.timer(for: item.id))
        XCTAssertTrue(thirdPrep.isPreparing)
        XCTAssertEqual(thirdPrep.completedCount, 2)
        XCTAssertEqual(prepTicks, [5])
    }

    func testCancellingPreparationPausesAtFullDurationWithoutStartCue() throws {
        let clock = FakeClock()
        let manager = TimerManager(clock: { clock.now }, autoStartTicker: false)

        var startCount = 0
        manager.onTimerStarted = { startCount += 1 }

        let item = try XCTUnwrap(manager.createTimer(from: "2 min"))
        XCTAssertTrue(item.isPreparing)

        clock.now += 1.0
        manager.tick()
        manager.pause(id: item.id)

        let paused = try XCTUnwrap(manager.timer(for: item.id))
        XCTAssertTrue(paused.isPaused)
        XCTAssertEqual(paused.remaining(at: manager.now), 120.0, accuracy: 0.001)
        XCTAssertEqual(startCount, 0)
    }

    func testImmediateStartFiresStartCueWithoutPreparationTicks() throws {
        let clock = FakeClock()
        let manager = TimerManager(clock: { clock.now }, autoStartTicker: false)

        var prepTicks: [Int] = []
        var startCount = 0
        manager.onPreparationTick = { prepTicks.append($0) }
        manager.onTimerStarted = { startCount += 1 }

        let item = try XCTUnwrap(manager.createTimer(from: "30 sec", preparationSeconds: 0))
        XCTAssertTrue(item.isRunning)
        XCTAssertTrue(prepTicks.isEmpty)
        XCTAssertEqual(startCount, 1)
    }

    func testRestartCompletedTimer() throws {
        let clock = FakeClock()
        let manager = TimerManager(clock: { clock.now }, autoStartTicker: false)

        var startCount = 0
        manager.onTimerStarted = { startCount += 1 }

        let item = try XCTUnwrap(manager.createTimer(from: "5 sec", preparationSeconds: 0))
        XCTAssertEqual(startCount, 1)
        XCTAssertEqual(item.completedCount, 0)

        clock.now += 5.0
        manager.tick()
        let firstCompleted = try XCTUnwrap(manager.timer(for: item.id))
        XCTAssertTrue(firstCompleted.isCompleted)
        XCTAssertEqual(firstCompleted.completedCount, 1)

        manager.togglePauseResume(id: item.id)
        let secondRun = try XCTUnwrap(manager.timer(for: item.id))
        XCTAssertTrue(secondRun.isRunning)
        XCTAssertEqual(secondRun.completedCount, 1)
        XCTAssertEqual(secondRun.remaining(at: manager.now), 5.0, accuracy: 0.001)
        XCTAssertEqual(startCount, 2)

        clock.now += 5.0
        manager.tick()
        let secondCompleted = try XCTUnwrap(manager.timer(for: item.id))
        XCTAssertTrue(secondCompleted.isCompleted)
        XCTAssertEqual(secondCompleted.completedCount, 2)

        manager.togglePauseResume(id: item.id)
        let thirdRun = try XCTUnwrap(manager.timer(for: item.id))
        XCTAssertTrue(thirdRun.isRunning)
        XCTAssertEqual(thirdRun.completedCount, 2)
        XCTAssertEqual(startCount, 3)

        // Pausing and resuming during run 3 must not increment completedCount
        manager.pause(id: item.id)
        manager.resume(id: item.id)
        XCTAssertEqual(try XCTUnwrap(manager.timer(for: item.id)).completedCount, 2)

        clock.now += 5.0
        manager.tick()
        let thirdCompleted = try XCTUnwrap(manager.timer(for: item.id))
        XCTAssertTrue(thirdCompleted.isCompleted)
        XCTAssertEqual(thirdCompleted.completedCount, 3)
    }

    func testEchoChimeResourceExistsInAppBundle() throws {
        let url = try XCTUnwrap(
            Bundle.main.url(
                forResource: "freesound_community-echo-chime-chime-89653",
                withExtension: "mp3"
            )
        )
        let data = try Data(contentsOf: url)
        XCTAssertFalse(data.isEmpty)
    }

    func testCompletedTimerTracksRestElapsedAndResetsOnRestart() throws {
        let clock = FakeClock()
        let manager = TimerManager(clock: { clock.now }, autoStartTicker: false)

        let item = try XCTUnwrap(manager.createTimer(from: "10 sec", preparationSeconds: 0))
        XCTAssertNil(item.restElapsed(at: clock.now))

        clock.now += 10.0
        manager.tick()
        let completed = try XCTUnwrap(manager.timer(for: item.id))
        XCTAssertTrue(completed.isCompleted)
        XCTAssertEqual(completed.completedCount, 1)
        XCTAssertEqual(try XCTUnwrap(completed.restElapsed(at: manager.now)), 0, accuracy: 0.001)

        clock.now += 75.0
        manager.tick()
        let resting = try XCTUnwrap(manager.timer(for: item.id))
        XCTAssertEqual(try XCTUnwrap(resting.restElapsed(at: manager.now)), 75.0, accuracy: 0.001)

        manager.togglePauseResume(id: item.id)
        let restarted = try XCTUnwrap(manager.timer(for: item.id))
        XCTAssertTrue(restarted.isRunning)
        XCTAssertEqual(restarted.completedCount, 1)
        XCTAssertNil(restarted.restElapsed(at: manager.now))
    }

    func testContinuousClockIsPositiveAndMonotonic() {
        let t1 = TimerManager.continuousNow()
        let t2 = TimerManager.continuousNow()
        XCTAssertGreaterThan(t1, 0)
        XCTAssertGreaterThanOrEqual(t2, t1)
    }

    func testStopwatchCountsUpWithoutDriftAndWrapsSixtySecondProgress() {
        let clock = FakeClock()
        let manager = TimerManager(clock: { clock.now }, autoStartTicker: false)

        let sw = manager.createStopwatch(label: "  Reading  ", preparationSeconds: 0)
        XCTAssertTrue(sw.isStopwatch)
        XCTAssertTrue(sw.isRunning)
        XCTAssertEqual(sw.durationLabel, "Reading")
        XCTAssertEqual(sw.elapsed(at: clock.now), 0, accuracy: 0.001)

        clock.now += 15.0
        manager.tick()
        let at15 = try! XCTUnwrap(manager.timer(for: sw.id))
        XCTAssertEqual(at15.elapsed(at: manager.now), 15.0, accuracy: 0.001)
        XCTAssertEqual(at15.progress(at: manager.now), 0.25, accuracy: 0.001)

        clock.now += 45.0
        manager.tick()
        let at60 = try! XCTUnwrap(manager.timer(for: sw.id))
        XCTAssertEqual(at60.elapsed(at: manager.now), 60.0, accuracy: 0.001)
        XCTAssertEqual(at60.progress(at: manager.now), 1.0, accuracy: 0.001)

        clock.now += 15.0
        manager.tick()
        let at75 = try! XCTUnwrap(manager.timer(for: sw.id))
        XCTAssertEqual(at75.elapsed(at: manager.now), 75.0, accuracy: 0.001)
        XCTAssertEqual(at75.progress(at: manager.now), 0.25, accuracy: 0.001)
    }

    func testStopwatchFiveSecondPreparationThenStartsCounting() throws {
        let clock = FakeClock()
        let manager = TimerManager(clock: { clock.now }, autoStartTicker: false)

        var prepTicks: [Int] = []
        var startCount = 0
        manager.onPreparationTick = { prepTicks.append($0) }
        manager.onTimerStarted = { startCount += 1 }

        let sw = manager.createStopwatch()
        XCTAssertTrue(sw.isStopwatch)
        XCTAssertTrue(sw.isPreparing)
        XCTAssertEqual(sw.durationLabel, "Stopwatch")
        XCTAssertEqual(prepTicks, [5])
        XCTAssertEqual(startCount, 0)

        for _ in 0..<4 {
            clock.now += 1.0
            manager.tick()
        }
        XCTAssertEqual(prepTicks, [5, 4, 3, 2, 1])

        clock.now += 1.0
        manager.tick()
        let running = try XCTUnwrap(manager.timer(for: sw.id))
        XCTAssertTrue(running.isRunning)
        XCTAssertEqual(startCount, 1)
        XCTAssertEqual(running.elapsed(at: manager.now), 0, accuracy: 0.001)

        clock.now += 12.5
        manager.tick()
        XCTAssertEqual(try XCTUnwrap(manager.timer(for: sw.id)).elapsed(at: manager.now), 12.5, accuracy: 0.001)
    }

    func testStopwatchPauseResumeAndReset() throws {
        let clock = FakeClock()
        let manager = TimerManager(clock: { clock.now }, autoStartTicker: false)

        let sw = manager.createStopwatch(preparationSeconds: 0)
        clock.now += 20.0
        manager.tick()
        manager.pause(id: sw.id)

        clock.now += 100.0
        manager.tick()
        let paused = try XCTUnwrap(manager.timer(for: sw.id))
        XCTAssertTrue(paused.isPaused)
        XCTAssertEqual(paused.elapsed(at: manager.now), 20.0, accuracy: 0.001)

        manager.resume(id: sw.id)
        clock.now += 10.0
        manager.tick()
        let resumed = try XCTUnwrap(manager.timer(for: sw.id))
        XCTAssertTrue(resumed.isRunning)
        XCTAssertEqual(resumed.elapsed(at: manager.now), 30.0, accuracy: 0.001)

        manager.pause(id: sw.id)
        manager.resetStopwatch(id: sw.id)
        let reset = try XCTUnwrap(manager.timer(for: sw.id))
        XCTAssertTrue(reset.isPaused)
        XCTAssertEqual(reset.elapsed(at: manager.now), 0, accuracy: 0.001)
    }

    func testStopwatchCoexistsIndependentlyWithCountdownTimer() throws {
        let clock = FakeClock()
        let manager = TimerManager(clock: { clock.now }, autoStartTicker: false)

        let cd = try XCTUnwrap(manager.createTimer(from: "30 sec", preparationSeconds: 0))
        let sw = manager.createStopwatch(label: "Focus", preparationSeconds: 0)

        clock.now += 10.0
        manager.tick()

        XCTAssertEqual(try XCTUnwrap(manager.timer(for: cd.id)).remaining(at: manager.now), 20.0, accuracy: 0.001)
        XCTAssertEqual(try XCTUnwrap(manager.timer(for: sw.id)).elapsed(at: manager.now), 10.0, accuracy: 0.001)
    }
}
