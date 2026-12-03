import AppKit
import SwiftUI

public struct MenuBarPopoverView: View {
    private enum InputField: Hashable {
        case countdown
    }

    @ObservedObject var manager: TimerManager
    var onTimerSubmitted: (() -> Void)?
    var onQuit: (() -> Void)?

    @State private var inputText: String = ""
    @State private var showInvalidHint: Bool = false
    @State private var lastStopwatchSubmitAt: TimeInterval = 0
    @FocusState private var focusedField: InputField?
    @AppStorage("LucidTimer.preparationCountdownEnabled") private var preparationCountdownEnabled = true
    @AppStorage("LucidTimer.isStopwatchMode") private var isStopwatchMode = false

    public init(
        manager: TimerManager,
        onTimerSubmitted: (() -> Void)? = nil,
        onQuit: (() -> Void)? = nil
    ) {
        self.manager = manager
        self.onTimerSubmitted = onTimerSubmitted
        self.onQuit = onQuit
    }

    public var body: some View {
        ZStack {
            VisualEffectView(
                material: .hudWindow,
                blendingMode: .behindWindow,
                state: .active,
                // Lucid's warm charcoal/brown smoked-glass appearance.
                tintColor: NSColor(srgbRed: 0.19, green: 0.135, blue: 0.115, alpha: 0.58),
                cornerRadius: 16
            )

            VStack(alignment: .leading, spacing: 12) {
                header

                Picker("Mode", selection: $isStopwatchMode) {
                    Text("Countdown").tag(false)
                    Text("Stopwatch").tag(true)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .onChange(of: isStopwatchMode) { _, _ in
                    showInvalidHint = false
                    focusActiveField()
                }

                HStack(spacing: 8) {
                    Text("Start")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.55))
                    Picker("Start mode", selection: $preparationCountdownEnabled) {
                        Text("5 sec prep").tag(true)
                        Text("Start now").tag(false)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 172)
                    Spacer(minLength: 0)
                }

                if isStopwatchMode {
                    Button(action: startStopwatch) {
                        HStack(spacing: 8) {
                            Image(systemName: "stopwatch.fill")
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(Color(red: 0.45, green: 0.85, blue: 1.0).opacity(0.95))

                            Text("Start Stopwatch")
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(Color.white.opacity(0.95))
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 36)
                        .background(
                            Capsule()
                                .fill(Color.white.opacity(0.14))
                                .overlay(
                                    Capsule()
                                        .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.75)
                                )
                        )
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .keyboardShortcut(.defaultAction)
                } else {
                    HStack(spacing: 9) {
                        Image(systemName: "clock.fill")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Color.white.opacity(0.58))

                        TextField("Set 1 hr, 20 min, 10 sec...", text: $inputText)
                            .textFieldStyle(.plain)
                            .font(.system(size: 12.5))
                            .foregroundStyle(Color.white.opacity(0.94))
                            .focused($focusedField, equals: .countdown)
                            .onSubmit(submitInput)
                            .onChange(of: inputText) { _, _ in
                                if showInvalidHint { showInvalidHint = false }
                            }
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 36)
                    .background(
                        Capsule().fill(Color.black.opacity(0.24))
                    )

                    if showInvalidHint {
                        Text("Try \"1 min\", \"25 minutes\", or \"1 hr, 20 min, 10 sec\"")
                            .font(.system(size: 10.5))
                            .foregroundStyle(Color.red.opacity(0.9))
                            .padding(.leading, 4)
                    }
                }

                if manager.timers.isEmpty {
                    Spacer(minLength: 0)
                    HStack {
                        Spacer()
                        Text(isStopwatchMode ? "Click Start Stopwatch or press Return" : "Type a duration and press Return")
                            .font(.system(size: 11.5))
                            .foregroundStyle(Color.white.opacity(0.45))
                        Spacer()
                    }
                    Spacer(minLength: 0)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 9) {
                            ForEach(manager.timers) { item in
                                TimerCardView(
                                    item: item,
                                    now: manager.now,
                                    onToggle: { manager.togglePauseResume(id: item.id) },
                                    onReset: item.isStopwatch ? { manager.resetStopwatch(id: item.id) } : nil,
                                    onDelete: { manager.deleteTimer(id: item.id) }
                                )
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                }
            }
            .padding(14)
        }
        .frame(width: 330)
        .frame(maxHeight: .infinity)
        .preferredColorScheme(.dark)
        .onAppear {
            focusActiveField()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSPopover.didShowNotification)) { _ in
            focusActiveField()
        }
    }

    private var header: some View {
        HStack {
            Text("Timers")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color.white.opacity(0.96))

            Spacer()

            if let onQuit {
                Button(action: onQuit) {
                    Image(systemName: "power")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.48))
                }
                .buttonStyle(.plain)
                .help("Quit Lucid Timer")
            }
        }
    }

    private func submitInput() {
        let trimmed = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        if manager.createTimer(from: trimmed, preparationSeconds: preparationCountdownEnabled ? 5 : 0) != nil {
            inputText = ""
            showInvalidHint = false
            onTimerSubmitted?()
        } else {
            showInvalidHint = true
        }
    }

    private func startStopwatch() {
        let now = TimerManager.continuousNow()
        guard now - lastStopwatchSubmitAt > 0.25 else { return }
        lastStopwatchSubmitAt = now
        manager.createStopwatch(
            label: nil,
            preparationSeconds: preparationCountdownEnabled ? 5 : 0
        )
        showInvalidHint = false
        onTimerSubmitted?()
    }

    private func focusActiveField() {
        let target: InputField? = isStopwatchMode ? nil : .countdown
        Task { @MainActor in
            focusedField = target
        }
    }
}

private struct TimerCardView: View {
    let item: TimerItem
    let now: TimeInterval
    let onToggle: () -> Void
    let onReset: (() -> Void)?
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 4) {
                    if item.isStopwatch {
                        Image(systemName: "stopwatch")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundStyle(Color(red: 0.45, green: 0.85, blue: 1.0).opacity(0.85))
                    }
                    Text(item.completedCount > 0 ? "\(item.durationLabel) · \(item.completedCount)次" : item.durationLabel)
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.52))
                        .lineLimit(1)
                }

                if item.isPreparing {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("GET READY")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(Color.white.opacity(0.55))
                        Text(String(Int(ceil(item.remaining(at: now)))))
                            .font(.system(size: 25, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(Color.white.opacity(0.98))
                    }
                } else if item.isStopwatch {
                    Text(DurationParser.formatElapsedClock(item.elapsed(at: now)))
                        .font(.system(size: 25, weight: .semibold, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(Color.white.opacity(item.isPaused ? 0.62 : 0.98))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                } else if item.isCompleted {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("休息中...")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Color.white.opacity(0.62))
                        Text(DurationParser.formatElapsedClock(item.restElapsed(at: now) ?? 0))
                            .font(.system(size: 23, weight: .semibold, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(Color.white.opacity(0.96))
                            .lineLimit(1)
                    }
                } else {
                    Text(DurationParser.formatClock(item.remaining(at: now)))
                        .font(.system(size: 25, weight: .semibold, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(Color.white.opacity(item.isPaused ? 0.62 : 0.98))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }

            Spacer(minLength: 4)

            if item.isStopwatch && item.isPaused && item.elapsed(at: now) > 0, let onReset {
                Button(action: onReset) {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color.white.opacity(0.90))
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(Color.black.opacity(0.48)))
                }
                .buttonStyle(.plain)
                .help("Reset stopwatch")
            }

            Button(action: onToggle) {
                Image(systemName: toggleIconName)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.92))
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(Color.black.opacity(0.48)))
            }
            .buttonStyle(.plain)
            .help(toggleHelpText)

            Button(action: onDelete) {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.88))
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(Color.black.opacity(0.48)))
            }
            .buttonStyle(.plain)
            .help("Close timer")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        // Extra room for GET READY and the large preparation numeral.
        .frame(maxWidth: .infinity, minHeight: item.isPreparing ? 96 : 84)
        .background(
            RoundedRectangle(cornerRadius: 17, style: .continuous)
                .fill(Color.black.opacity(0.30))
        )
    }

    private var toggleIconName: String {
        if item.isCompleted { return "arrow.clockwise" }
        if item.isPreparing { return "pause.fill" }
        return item.isRunning ? "pause.fill" : "play.fill"
    }

    private var toggleHelpText: String {
        if item.isCompleted { return "Restart" }
        return item.isRunning ? "Pause" : "Resume"
    }
}