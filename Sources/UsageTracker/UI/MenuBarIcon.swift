import AppKit

/// The menu bar glyph: `ClaudeIcon.svg` from the app bundle, falling back to the
/// code-drawn `SparkIcon` when the file is missing (e.g. under `swift run`).
@MainActor
enum MenuBarIcon {
    private static let size = NSSize(width: 16, height: 16)
    private static let resourceName = "ClaudeIcon"

    static let image: NSImage = {
        guard let url = Bundle.main.url(forResource: resourceName, withExtension: "svg"),
              let image = NSImage(contentsOf: url)
        else { return SparkIcon.image }
        image.size = size
        // Template: macOS tints it for light and dark menu bars.
        image.isTemplate = true
        image.accessibilityDescription = "Claude"
        return image
    }()
}
