import AppKit
import SwiftUI

/// How large the Compare sheet can be on this screen: big pictures, with the whole sheet still visible.
struct CompareSheetSize: Equatable {
    static let maxWidth: CGFloat = 1400
    /// Everything in the sheet but the pictures.
    static let chromeHeight: CGFloat = 330
    static let margin: CGFloat = 12
    static let minimum = CompareSheetSize(width: 780, pictureHeight: 300)

    let width: CGFloat
    let pictureHeight: CGFloat

    /// The sheet is centered on its window, so the nearer edge of the screen limits it.
    static func fitting(window: CGRect, in screen: CGRect) -> CompareSheetSize {
        let halfWidth = min(window.midX - screen.minX, screen.maxX - window.midX)
        let halfHeight = min(window.midY - screen.minY, screen.maxY - window.midY)
        let height = min(2 * halfHeight, window.maxY - screen.minY) - 2 * margin
        return CompareSheetSize(
            width: max(minimum.width, min(maxWidth, 2 * (halfWidth - margin))),
            pictureHeight: max(minimum.pictureHeight, height - chromeHeight)
        )
    }
}

/// The zoom both pictures share: pinching, scrolling or dragging one moves the other to the same place.
@MainActor
@Observable
final class PictureZoom {
    /// 1 shows the whole picture.
    static let range: ClosedRange<CGFloat> = 1...12
    static let doubleClick: CGFloat = 4
    private static let step: CGFloat = 1.6

    private(set) var magnification: CGFloat = 1
    @ObservationIgnored private let views = NSHashTable<PictureScrollView>.weakObjects()
    @ObservationIgnored private var isSyncing = false

    var canZoomIn: Bool { magnification < Self.range.upperBound - 0.01 }
    var canZoomOut: Bool { magnification > Self.range.lowerBound + 0.01 }

    func zoomIn() { zoom(to: magnification * Self.step) }
    func zoomOut() { zoom(to: magnification / Self.step) }
    func fit() { zoom(to: Self.range.lowerBound) }

    private func zoom(to magnification: CGFloat) {
        guard let view = views.anyObject else { return }
        let visible = view.contentView.bounds
        view.setMagnification(
            min(max(magnification, Self.range.lowerBound), Self.range.upperBound),
            centeredAt: CGPoint(x: visible.midX, y: visible.midY))
    }

    fileprivate func add(_ view: PictureScrollView) { views.add(view) }

    fileprivate func changed(in view: PictureScrollView) {
        guard !isSyncing, view.contentView.bounds.width > 0 else { return }
        isSyncing = true
        defer { isSyncing = false }
        // Read from the visible part: `magnification` itself is late while the fingers still pinch.
        let current = view.contentView.frame.width / view.contentView.bounds.width
        if abs(current - magnification) > 0.001 { magnification = current }
        let origin = view.contentView.bounds.origin
        for other in views.allObjects where other !== view {
            if abs(other.magnification - current) > 0.001 { other.magnification = current }
            other.contentView.scroll(to: origin)
            other.reflectScrolledClipView(other.contentView)
        }
    }
}

/// One picture, fitted into the view and zoomed together with the other one.
struct ComparePicture: NSViewRepresentable {
    let image: NSImage
    let label: String
    let zoom: PictureZoom

    func makeNSView(context: Context) -> PictureScrollView { PictureScrollView(zoom: zoom) }

    func updateNSView(_ view: PictureScrollView, context: Context) {
        view.picture.image = image
        view.picture.setAccessibilityLabel(label)
    }
}

final class PictureScrollView: NSScrollView {
    fileprivate let picture = PictureView()
    private let zoom: PictureZoom

    init(zoom: PictureZoom) {
        self.zoom = zoom
        super.init(frame: .zero)
        drawsBackground = false
        allowsMagnification = true
        minMagnification = PictureZoom.range.lowerBound
        maxMagnification = PictureZoom.range.upperBound
        // Bouncing would pull the two pictures apart.
        horizontalScrollElasticity = .none
        verticalScrollElasticity = .none
        documentView = picture
        contentView.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(
            self, selector: #selector(visiblePartChanged), name: NSView.boundsDidChangeNotification,
            object: contentView)
        zoom.add(self)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// The picture fills the view at magnification 1, so the same number shows the same part on both sides.
    override func layout() {
        super.layout()
        if picture.frame.size != frame.size { picture.setFrameSize(frame.size) }
    }

    @objc private func visiblePartChanged() {
        zoom.changed(in: self)
        window?.invalidateCursorRects(for: picture)
    }

    func toggleZoom(at point: CGPoint) {
        setMagnification(zoom.canZoomOut ? PictureZoom.range.lowerBound : PictureZoom.doubleClick, centeredAt: point)
    }

    fileprivate func drag(by delta: CGSize) {
        var visible = contentView.bounds
        visible.origin.x -= delta.width / magnification
        visible.origin.y += delta.height / magnification
        contentView.scroll(to: contentView.constrainBoundsRect(visible).origin)
        reflectScrolledClipView(contentView)
    }
}

private final class PictureView: NSImageView {
    private var scrollView: PictureScrollView? { enclosingScrollView as? PictureScrollView }

    init() {
        super.init(frame: .zero)
        imageScaling = .scaleProportionallyUpOrDown
        // The scroll view sets the size, not the picture.
        for axis in [NSLayoutConstraint.Orientation.horizontal, .vertical] {
            setContentHuggingPriority(.fittingSizeCompression, for: axis)
            setContentCompressionResistancePriority(.fittingSizeCompression, for: axis)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func mouseDown(with event: NSEvent) {
        if event.clickCount == 2 { scrollView?.toggleZoom(at: convert(event.locationInWindow, from: nil)) }
    }

    override func mouseDragged(with event: NSEvent) {
        scrollView?.drag(by: CGSize(width: event.deltaX, height: event.deltaY))
    }

    override func resetCursorRects() {
        if let scrollView, scrollView.magnification > 1.01 { addCursorRect(visibleRect, cursor: .openHand) }
    }
}
