import AppKit
import SwiftUI

@MainActor
public final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?
    private var popover: NSPopover?
    private let timerManager = TimerManager()
    private var windowControllers: [UUID: FloatingTimerWindowController] = [:]
    private var completionSounds: [ObjectIdentifier: NSSound] = [:]
    private var cueSounds: [NSSound] = []
    private var createdCount: Int = 0
    private var wakeObserver: NSObjectProtocol?

    private let popoverWidth: CGFloat = 330
    private let basePopoverHeight: CGFloat = 258
    private let additionalTimerHeight: CGFloat = 100
    private let maximumPopoverHeight: CGFloat = 560

    public func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        setupTimerCallbacks()
        setupStatusItem()
        setupPopover()
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.timerManager.tick()
            }
        }
    }

    public func applicationWillTerminate(_ notification: Notification) {
        if let wakeObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver)
            self.wakeObserver = nil
        }
    }

    private func setupTimerCallbacks() {
        timerManager.onTimerCreated = { [weak self] item in
            guard let self else { return }
            let controller = FloatingTimerWindowController(
                manager: self.timerManager,
                timerID: item.id,
                cascadeIndex: self.createdCount
            )
            self.createdCount += 1
            self.windowControllers[item.id] = controller
            controller.window?.orderFrontRegardless()
            self.updatePopoverSize(animated: false)
        }

        timerManager.onTimerRemoved = { [weak self] id in
            guard let self else { return }
            self.windowControllers.removeValue(forKey: id)?.close()
            self.updatePopoverSize(animated: true)
        }

        timerManager.onTimerCompleted = { [weak self] _ in self?.playCompletionSound() }
        timerManager.onPreparationTick = { [weak self] _ in self?.playCue(named: "Tink", volume: 0.48) }
        timerManager.onTimerStarted = { [weak self] in self?.playCue(named: "Glass", volume: 0.78) }
    }

    private func playCue(named name: String, volume: Float) {
        guard let sound = NSSound(named: NSSound.Name(name)) else {
            NSSound.beep()
            return
        }
        sound.stop()
        sound.volume = volume
        cueSounds.append(sound)
        sound.play()
        if cueSounds.count > 8 { cueSounds.removeFirst(cueSounds.count - 8) }
    }

    private func playCompletionSound() {
        guard let url = Bundle.main.url(
            forResource: "freesound_community-echo-chime-chime-89653",
            withExtension: "mp3"
        ), let sound = NSSound(contentsOf: url, byReference: false) else {
            NSLog("LucidTimer: completion sound resource could not be loaded")
            return
        }
        sound.delegate = self
        let key = ObjectIdentifier(sound)
        completionSounds[key] = sound
        if !sound.play() {
            completionSounds.removeValue(forKey: key)
            NSLog("LucidTimer: completion sound failed to start")
        }
    }

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            let image = NSImage(systemSymbolName: "timer", accessibilityDescription: "Lucid Timer")
            image?.isTemplate = true
            button.image = image
            button.action = #selector(togglePopover(_:))
            button.target = self
        }
        statusItem = item
    }

    private func setupPopover() {
        let popover = NSPopover()
        popover.contentSize = NSSize(width: popoverWidth, height: basePopoverHeight)
        popover.behavior = .transient
        popover.animates = true
        popover.appearance = NSAppearance(named: .darkAqua)

        let rootView = MenuBarPopoverView(
            manager: timerManager,
            onTimerSubmitted: { [weak self] in
                Task { @MainActor [weak self] in
                    self?.popover?.performClose(nil)
                }
            },
            onQuit: { NSApp.terminate(nil) }
        )
        let hostingController = NSHostingController(rootView: rootView)
        hostingController.view.wantsLayer = true
        hostingController.view.layer?.backgroundColor = NSColor.clear.cgColor
        popover.contentViewController = hostingController
        self.popover = popover
    }

    private func updatePopoverSize(animated: Bool) {
        guard let popover else { return }
        let desiredHeight = basePopoverHeight
            + CGFloat(max(0, timerManager.timers.count - 1)) * additionalTimerHeight
        let newSize = NSSize(width: popoverWidth, height: min(desiredHeight, maximumPopoverHeight))
        guard popover.contentSize != newSize else { return }
        popover.contentSize = newSize
    }

    @objc private func togglePopover(_ sender: AnyObject?) {
        guard let popover, let button = statusItem?.button else { return }
        if popover.isShown {
            popover.performClose(sender)
        } else {
            updatePopoverSize(animated: false)
            NSApp.activate(ignoringOtherApps: true)
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }
}

extension AppDelegate: NSSoundDelegate {
    public func sound(_ sound: NSSound, didFinishPlaying successfully: Bool) {
        completionSounds.removeValue(forKey: ObjectIdentifier(sound))
    }
}