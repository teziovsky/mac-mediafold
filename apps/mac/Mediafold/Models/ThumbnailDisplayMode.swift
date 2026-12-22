import Foundation

enum ThumbnailDisplayMode: String, CaseIterable, Sendable {
    case square
    case fit

    mutating func toggle() {
        self = self == .square ? .fit : .square
    }

    var toolbarLabel: String {
        switch self {
        case .square:
            L("Square Thumbnails")
        case .fit:
            L("Original Aspect Ratio")
        }
    }
}
