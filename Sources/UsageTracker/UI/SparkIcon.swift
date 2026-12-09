import AppKit

/// Radial "spark" glyph for the menu bar, drawn in code (no bundled brand asset).
/// A template image, so macOS tints it for light/dark menu bars automatically.
@MainActor
enum SparkIcon {
    private static let size = NSSize(width: 16, height: 16)
    private static let rayCount = 12
    private static let lineWidth: CGFloat = 1.7

    static let image: NSImage = {
        let image = NSImage(size: size, flipped: false) { rect in
            let center = NSPoint(x: rect.midX, y: rect.midY)
            let path = NSBezierPath()
            path.lineWidth = lineWidth
            path.lineCapStyle = .round
            for index in 0..<rayCount {
                let angle = CGFloat(index) / CGFloat(rayCount) * 2 * .pi + .pi / 2
                // Alternate long and short rays for an organic, hand-drawn feel.
                let outer: CGFloat = index.isMultiple(of: 2) ? 7.0 : 5.4
                let inner: CGFloat = 1.6
                path.move(to: NSPoint(x: center.x + cos(angle) * inner, y: center.y + sin(angle) * inner))
                path.line(to: NSPoint(x: center.x + cos(angle) * outer, y: center.y + sin(angle) * outer))
            }
            NSColor.black.setStroke()
            path.stroke()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Claude"
        return image
    }()
}
