import Foundation

enum FolderOverlap {
    /// Whether the folders are the same or one is inside the other, on whatever path they are reached.
    static func overlaps(_ first: URL, _ second: URL) -> Bool {
        zip(components(first), components(second)).allSatisfy { $0 == $1 }
    }

    /// The path on disk: without symbolic links, in the letter case the folders really have.
    private static func components(_ url: URL) -> [String] {
        let canonical = try? url.resourceValues(forKeys: [.canonicalPathKey]).canonicalPath
        return canonical.map { URL(fileURLWithPath: $0).pathComponents } ?? url.standardizedFileURL.pathComponents
    }
}
