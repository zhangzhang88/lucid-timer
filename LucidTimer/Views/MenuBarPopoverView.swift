import AppKit
import SwiftUI

public struct MenuBarPopoverView: View {
    @ObservedObject var manager: TimerManager
    var onTimerSubmitted: (() -> Void)?
    var onQuit: (() -> Void)?

    @State private var inputText: String = ""
    @State private var showInvalidHint: Bool = false
    @AppStorage("LucidTimer.preparationCountdownEnabled") private var preparationCountdownEnabled = true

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

                HStack(spacing: 9) {
                    Image(systemName: "clock.fill")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.58))

                    TextField("Set 1 hr, 20 min, 10 sec...", text: $inputText)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12.5))
                        .foregroundStyle(Color.white.opacity(0.94))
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

                if manager.timers.isEmpty {
                    Spacer(minLength: 0)
                    HStack {
                        Spacer()
                        Text("Type a duration and press Return")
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
}

private struct TimerCardView: View {
    let item: TimerItem
    let now: TimeInterval
    let onToggle: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(item.completedCount > 0 ? "\(item.durationLabel) · \(item.completedCount)次" : item.durationLabel)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.52))
                    .lineLimit(1)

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