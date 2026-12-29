import Foundation

/// Security-scoped access to an export folder for as long as the export runs.
final class ExportDirectoryAccess {
    private var accessedURL: URL?

    init(_ url: URL) {
        // Stop is only allowed after a start that succeeded: an unbalanced stop can revoke
        // access that other code still relies on.
        if url.startAccessingSecurityScopedResource() {
            accessedURL = url
        }
    }

    func end() {
        accessedURL?.stopAccessingSecurityScopedResource()
        accessedURL = nil
    }

    deinit {
        end()
    }
}
