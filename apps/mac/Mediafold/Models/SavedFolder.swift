import Foundation

enum FolderAvailability: Equatable, Sendable {
    case available(URL)
    /// Gone, in the Trash or on a disconnected drive; carries the last known path.
    case unavailable(path: String)

    var url: URL? {
        guard case let .available(url) = self else { return nil }
        return url
    }

    var path: String {
        switch self {
        case let .available(url): url.path
        case let .unavailable(path): path
        }
    }
}

/// A folder the user chose, remembered between launches: a security-scoped bookmark, which follows the
/// folder when it is moved, and its last known path.
struct SavedFolder: Codable, Equatable, Sendable {
    private(set) var path: String
    private(set) var bookmark: Data?

    init(_ url: URL) {
        path = url.path
        bookmark = Self.makeBookmark(url)
    }

    /// Finds the folder, updating the saved path and bookmark when it has moved. A folder in the Trash counts
    /// as gone: nothing may be exported there, and its place on disk stays the saved path.
    mutating func resolve() -> FolderAvailability {
        if let url = resolvedBookmark(), Self.isFolder(url), !Self.isInTrash(url) {
            return .available(url)
        }
        let url = URL(fileURLWithPath: path, isDirectory: true)
        guard Self.isFolder(url), !Self.isInTrash(url) else { return .unavailable(path: path) }
        // A new folder took the old one's place; follow this one from now on.
        self = SavedFolder(url)
        return .available(url)
    }

    static func isFolder(_ url: URL) -> Bool {
        var isDirectory: ObjCBool = false
        return FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) && isDirectory.boolValue
    }

    /// `isFolder` off the main thread: a sleeping disk can take seconds to answer.
    @MainActor
    static func folderExists(_ url: URL) async -> Bool {
        await Task.detached(priority: .userInitiated) { isFolder(url) }.value
    }

    private mutating func resolvedBookmark() -> URL? {
        guard let bookmark else { return nil }
        var isStale = false
        guard let url = try? URL(
            resolvingBookmarkData: bookmark,
            // Never mounts a network drive or asks for its password: that folder is just not available now.
            options: [.withSecurityScope, .withoutUI, .withoutMounting],
            relativeTo: nil,
            bookmarkDataIsStale: &isStale
        ) else { return nil }
        if isStale || url.path != path, Self.isFolder(url), !Self.isInTrash(url) {
            let didAccess = url.startAccessingSecurityScopedResource()
            self = SavedFolder(url)
            if didAccess { url.stopAccessingSecurityScopedResource() }
        }
        return url
    }

    private static func makeBookmark(_ url: URL) -> Data? {
        try? url.bookmarkData(options: .withSecurityScope, includingResourceValuesForKeys: nil, relativeTo: nil)
    }

    private static func isInTrash(_ url: URL) -> Bool {
        url.pathComponents.contains { $0 == ".Trash" || $0 == ".Trashes" }
    }
}
