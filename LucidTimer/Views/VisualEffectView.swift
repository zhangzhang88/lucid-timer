import AppKit
import SwiftUI

/// SwiftUI wrapper around AppKit's NSVisualEffectView for translucent glass surfaces.
public struct VisualEffectView: NSViewRepresentable {
    public var material: NSVisualEffectView.Material
    public var blendingMode: NSVisualEffectView.BlendingMode
    public var state: NSVisualEffectView.State
    public var tintColor: NSColor?
    public var cornerRadius: CGFloat

    public init(
        material: NSVisualEffectView.Material = .hudWindow,
        blendingMode: NSVisualEffectView.BlendingMode = .behindWindow,
        state: NSVisualEffectView.State = .active,
        tintColor: NSColor? = nil,
        cornerRadius: CGFloat = 0
    ) {
        self.material = material
        self.blendingMode = blendingMode
        self.state = state
        self.tintColor = tintColor
        self.cornerRadius = cornerRadius
    }

    public func makeNSView(context: Context) -> FrostedGlassView {
        let view = FrostedGlassView(
            material: material,
            blendingMode: blendingMode,
            state: state,
            tintColor: tintColor,
            cornerRadius: cornerRadius
        )
        return view
    }

    public func updateNSView(_ nsView: FrostedGlassView, context: Context) {
        nsView.configure(
            material: material,
            blendingMode: blendingMode,
            state: state,
            tintColor: tintColor,
            cornerRadius: cornerRadius
        )
    }
}

/// AppKit NSVisualEffectView subclass with an optional translucent blue-gray tint
/// and stretchable rounded-rect maskImage so borderless windows remain truly
/// transparent/frosted with no opaque black corners.
public final class FrostedGlassView: NSVisualEffectView {
    private let tintOverlay = NSView()
    private var currentCornerRadius: CGFloat = 0

    public init(
        material: NSVisualEffectView.Material = .hudWindow,
        blendingMode: NSVisualEffectView.BlendingMode = .behindWindow,
        state: NSVisualEffectView.State = .active,
        tintColor: NSColor? = nil,
        cornerRadius: CGFloat = 0
    ) {
        super.init(frame: .zero)
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
        appearance = NSAppearance(named: .darkAqua)

        tintOverlay.wantsLayer = true
        tintOverlay.translatesAutoresizingMaskIntoConstraints = false
        addSubview(tintOverlay)
        NSLayoutConstraint.activate([
            tintOverlay.leadingAnchor.constraint(equalTo: leadingAnchor),
            tintOverlay.trailingAnchor.constraint(equalTo: trailingAnchor),
            tintOverlay.topAnchor.constraint(equalTo: topAnchor),
            tintOverlay.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])

        configure(
            material: material,
            blendingMode: blendingMode,
            state: state,
            tintColor: tintColor,
            cornerRadius: cornerRadius
        )
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func configure(
        material: NSVisualEffectView.Material,
        blendingMode: NSVisualEffectView.BlendingMode,
        state: NSVisualEffectView.State,
        tintColor: NSColor?,
        cornerRadius: CGFloat
    ) {
        self.material = material
        self.blendingMode = blendingMode
        self.state = state

        if let tintColor {
            tintOverlay.layer?.backgroundColor = tintColor.cgColor
            tintOverlay.isHidden = false
        } else {
            tintOverlay.layer?.backgroundColor = NSColor.clear.cgColor
            tintOverlay.isHidden = true
        }

        if currentCornerRadius != cornerRadius {
            currentCornerRadius = cornerRadius
            maskImage = cornerRadius > 0 ? Self.makeRoundedMaskImage(cornerRadius: cornerRadius) : nil
        }
    }

    private static func makeRoundedMaskImage(cornerRadius: CGFloat) -> NSImage {
        let edge = cornerRadius * 2 + 2
        let size = NSSize(width: edge, height: edge)
        let image = NSImage(size: size, flipped: false) { rect in
            NSColor.clear.set()
            rect.fill()
            let path = NSBezierPath(roundedRect: rect, xRadius: cornerRadius, yRadius: cornerRadius)
            NSColor.black.setFill()
            path.fill()
            return true
        }
        image.capInsets = NSEdgeInsets(
            top: cornerRadius,
            left: cornerRadius,
            bottom: cornerRadius,
            right: cornerRadius
        )
        image.resizingMode = .stretch
        return image
    }
}
