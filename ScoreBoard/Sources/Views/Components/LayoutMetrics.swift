import SwiftUI

/// Shared adaptive-layout constants. Views scale between iPhone (compact)
/// and iPad (regular) size classes with these instead of magic numbers.
enum LayoutMetrics {
    /// Cap for reading-oriented content (forms, lists, result tables) so it
    /// doesn't stretch edge-to-edge on iPad.
    static let readableMaxWidth: CGFloat = 640
    /// Cap for the home content column on iPad.
    static let homeMaxWidth: CGFloat = 820
    /// Cap for control strips (undo/serve bar) on the big scoreboard.
    static let controlBarMaxWidth: CGFloat = 720

    /// Sport tile minimum size for the home grid.
    static func sportTileMinWidth(for sizeClass: UserInterfaceSizeClass?) -> CGFloat {
        sizeClass == .regular ? 150 : 110
    }

    /// Outer padding of the live scoreboard.
    static func boardPadding(for sizeClass: UserInterfaceSizeClass?) -> CGFloat {
        sizeClass == .regular ? 28 : 12
    }

    /// Gap between the two score cards.
    static func boardSpacing(for sizeClass: UserInterfaceSizeClass?) -> CGFloat {
        sizeClass == .regular ? 24 : 12
    }
}
