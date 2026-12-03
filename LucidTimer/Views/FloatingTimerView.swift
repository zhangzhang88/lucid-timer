import SwiftUI

public struct FloatingTimerView: View {
    @ObservedObject var manager: TimerManager
    let timerID: UUID

    @State private var isHovering = false

    public init(manager: TimerManager, timerID: UUID) {
        self.manager = manager
        self.timerID = timerID
    }

    public var body: some View {
        Group {
            if let item = manager.timer(for: timerID) {
                let remaining = item.remaining(at: manager.now)
                let elapsed = item.elapsed(at: manager.now)
                let progress = item.progress(at: manager.now)
                let clockText: String = if item.isPreparing {
                    String(Int(ceil(remaining)))
                } else if item.isStopwatch {
                    DurationParser.formatElapsedClock(elapsed)
                } else {
                    DurationParser.formatClock(remaining)
                }
                let secondsText = item.isPreparing ? "" : String(clockText.suffix(2))
                let leadingTimeText = item.isPreparing ? clockText : String(clockText.dropLast(2))
                let ringColor: Color = item.isStopwatch
                    ? Color(red: 0.45, green: 0.85, blue: 1.0).opacity(item.isPaused ? 0.50 : 0.92)
                    : Color.white.opacity(item.isPaused ? 0.55 : 0.96)
                let showResetButton = item.isStopwatch && item.isPaused && elapsed > 0

                ZStack {
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.16), lineWidth: 1)

                    ZStack {
                        Circle()
                            .stroke(Color.black.opacity(0.30), lineWidth: 10.5)

                        Circle()
                            .trim(from: 0, to: CGFloat(progress))
                            .stroke(
                                ringColor,
                                style: StrokeStyle(lineWidth: 10.5, lineCap: .round)
                            )
                            .rotationEffect(.degrees(-90))
                            .animation(
                                (item.isStopwatch && !item.isPreparing && progress < 0.02)
                                    ? nil
                                    : .linear(duration: 0.1),
                                value: progress
                            )

                        VStack(spacing: 4) {
                            if item.isCompleted {
                                Text("休息中...")
                                    .font(.system(size: 19, weight: .medium))
                                    .foregroundStyle(Color.white.opacity(0.98))
                                    .shadow(color: Color.black.opacity(0.22), radius: 2, x: 0, y: 1)
                                    .multilineTextAlignment(.center)
                                    .minimumScaleFactor(0.75)
                                    .lineLimit(1)

                                Text(
                                    isHovering
                                        ? item.durationLabel
                                        : DurationParser.formatElapsedClock(item.restElapsed(at: manager.now) ?? 0)
                                )
                                .font(.system(size: isHovering ? 11.5 : 13, weight: .medium, design: .default).monospacedDigit())
                                .foregroundStyle(Color.white.opacity(0.78))
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                                .frame(height: 16)
                                .animation(.easeInOut(duration: 0.18), value: isHovering)
                            } else {
                                HStack(spacing: 0) {
                                    Text(leadingTimeText)
                                        .monospacedDigit()

                                    Text(secondsText)
                                        .monospacedDigit()
                                        .contentTransition(.numericText(countsDown: !item.isStopwatch))
                                        .animation(.snappy(duration: 0.32), value: secondsText)
                                }
                                .font(.system(size: 23, weight: .medium, design: .default).monospacedDigit())
                                .foregroundStyle(Color.white.opacity(item.isPaused ? 0.72 : 0.98))
                                .shadow(color: Color.black.opacity(0.22), radius: 2, x: 0, y: 1)
                                .minimumScaleFactor(0.65)
                                .lineLimit(1)

                                if item.isPreparing {
                                    Text("GET READY")
                                        .font(.system(size: 9, weight: .semibold))
                                        .foregroundStyle(Color.white.opacity(0.62))
                                }

                                // Match Lucid: the duration label appears only while hovering.
                                if isHovering {
                                    Text(item.durationLabel)
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundStyle(Color.white.opacity(0.78))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.75)
                                        .transition(.opacity)
                                }

                                if item.isPaused {
                                    Text("Paused")
                                        .font(.system(size: 10, weight: .medium))
                                        .foregroundStyle(Color.white.opacity(0.72))
                                }
                            }
                        }
                        .frame(maxWidth: 130)
                        .animation(.easeInOut(duration: 0.18), value: isHovering)
                        .zIndex(2)
                    }
                    .frame(width: 154, height: 154)
                    .offset(y: isHovering ? -7 : 0)
                    .animation(.spring(response: 0.38, dampingFraction: 0.82), value: isHovering)

                    if item.isStopwatch {
                        Image(systemName: "stopwatch")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Color(red: 0.45, green: 0.85, blue: 1.0).opacity(0.65))
                            .padding(.top, 15)
                            .padding(.leading, 15)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                            .allowsHitTesting(false)
                    } else if item.completedCount > 0 {
                        Text("\(item.completedCount)")
                            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(Color.white.opacity(0.88))
                            .padding(.horizontal, 6)
                            .frame(minWidth: 22, minHeight: 22)
                            .background(
                                Capsule()
                                    .fill(Color.black.opacity(0.32))
                                    .overlay(
                                        Capsule()
                                            .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.75)
                                    )
                            )
                            .padding(.top, 14)
                            .padding(.leading, 14)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                            .allowsHitTesting(false)
                    }

                    HStack {
                        controlButton(
                            systemName: (item.isRunning || item.isPreparing) ? "pause.fill" : "play.fill",
                            help: item.isCompleted ? "Restart timer" : ((item.isRunning || item.isPreparing) ? "Pause timer" : "Resume timer")
                        ) {
                            manager.togglePauseResume(id: timerID)
                        }

                        Spacer()

                        if showResetButton {
                            Button {
                                manager.resetStopwatch(id: timerID)
                            } label: {
                                Image(systemName: "arrow.counterclockwise")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(Color.white.opacity(0.92))
                                    .frame(width: 32, height: 32)
                                    .background(Circle().fill(Color.black.opacity(0.48)))
                                    .contentShape(Circle())
                            }
                            .buttonStyle(.plain)
                            .help("Reset stopwatch")

                            Spacer()
                        }

                        controlButton(systemName: "xmark", help: "Close timer") {
                            manager.deleteTimer(id: timerID)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.bottom, 14)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    .opacity(isHovering ? 1 : 0)
                    .offset(y: isHovering ? 0 : 6)
                    .allowsHitTesting(isHovering)
                    .animation(
                        .spring(response: 0.34, dampingFraction: 0.82)
                            .delay(isHovering ? 0.06 : 0),
                        value: isHovering
                    )
                }
                .frame(width: 200, height: 200)
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                .onHover { hovering in
                    guard hovering != isHovering else { return }
                    isHovering = hovering
                }
                .background(Color.clear)
            } else {
                Color.clear.frame(width: 200, height: 200)
            }
        }
        .background(Color.clear)
    }

    private func controlButton(
        systemName: String,
        help: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Color.white.opacity(0.94))
                .frame(width: 36, height: 36)
                .background(Circle().fill(Color.black.opacity(0.48)))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(help)
    }
}