import Foundation

enum AppSettings {
    private static let excludedSuffixKey = "excludedAlbumSuffix"
    static let doneAlbumsFolderNameKey = "doneAlbumsFolderName"
    static let videoFolderNameKey = "videoFolderName"
    private static let omittedFromOrganizeAlbumIDsKey = "omittedFromOrganizeAlbumIDs"
    private static let thumbnailDisplayModeKey = "thumbnailDisplayMode"
    private static let mediaGridColumnCountKey = "mediaGridColumnCount"
    static let mediaGridColumnCountMin = 3
    static let mediaGridColumnCountMax = 9
    private static let defaultMediaGridColumnCount = 6
    private static let exportDirectoryBookmarkKey = "exportDirectoryBookmark"
    private static let exportDirectoryPathKey = "exportDirectoryPath"
    private static let organizeByYearEnabledKey = "organizeByYearEnabled"
    static let photosExportEditedVersionsKey = "photosExportEditedVersions"
    static let photosExportCompanionFilesKey = "photosExportCompanionFiles"
    private static let localMediaExtensionsKey = "fileDateRepairExtensions"
    private static let localConvertHEICKey = "localConvertHEIC"
    private static let localConvertLegacyVideosKey = "localConvertLegacyVideos"
    private static let localKeepOriginalsAfterConversionKey = "localKeepOriginalsAfterConversion"
    private static let localVideoOutputContainerKey = "localVideoOutputContainer"
    private static let localVideoCodecKey = "localVideoCodec"

    static var mediaGridColumnCount: Int {
        get {
            let stored = UserDefaults.standard.integer(forKey: mediaGridColumnCountKey)
            let value = stored > 0 ? stored : defaultMediaGridColumnCount
            return min(max(value, mediaGridColumnCountMin), mediaGridColumnCountMax)
        }
        set {
            let clamped = min(max(newValue, mediaGridColumnCountMin), mediaGridColumnCountMax)
            UserDefaults.standard.set(clamped, forKey: mediaGridColumnCountKey)
        }
    }

    static var thumbnailDisplayMode: ThumbnailDisplayMode {
        get {
            guard let raw = UserDefaults.standard.string(forKey: thumbnailDisplayModeKey),
                  let mode = ThumbnailDisplayMode(rawValue: raw) else {
                return .square
            }
            return mode
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: thumbnailDisplayModeKey)
        }
    }

    static var excludedAlbumSuffix: String {
        get {
            let value = UserDefaults.standard.string(forKey: excludedSuffixKey)
            return value ?? "_exported"
        }
        set {
            UserDefaults.standard.set(newValue, forKey: excludedSuffixKey)
        }
    }

    static var omittedFromOrganizeAlbumIDs: Set<String> {
        get {
            Set(UserDefaults.standard.stringArray(forKey: omittedFromOrganizeAlbumIDsKey) ?? [])
        }
        set {
            UserDefaults.standard.set(Array(newValue), forKey: omittedFromOrganizeAlbumIDsKey)
        }
    }

    static func isAlbumOmittedFromOrganize(albumID: String) -> Bool {
        omittedFromOrganizeAlbumIDs.contains(albumID)
    }

    static var exportDirectoryPath: String? {
        get { UserDefaults.standard.string(forKey: exportDirectoryPathKey) }
        set { UserDefaults.standard.set(newValue, forKey: exportDirectoryPathKey) }
    }

    static var organizeByYearEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: organizeByYearEnabledKey) }
        set { UserDefaults.standard.set(newValue, forKey: organizeByYearEnabledKey) }
    }

    /// When true (the historical behaviour), edited photos export their edited render;
    /// when false, the unmodified original is exported.
    static var photosExportEditedVersions: Bool {
        get { bool(forKey: photosExportEditedVersionsKey, default: true) }
        set { UserDefaults.standard.set(newValue, forKey: photosExportEditedVersionsKey) }
    }

    /// Exports Live Photo motion and RAW alternates next to the primary file.
    static var photosExportCompanionFiles: Bool {
        get { bool(forKey: photosExportCompanionFilesKey, default: true) }
        set { UserDefaults.standard.set(newValue, forKey: photosExportCompanionFilesKey) }
    }

    private static func bool(forKey key: String, default defaultValue: Bool) -> Bool {
        UserDefaults.standard.object(forKey: key) == nil ? defaultValue : UserDefaults.standard.bool(forKey: key)
    }

    // MARK: - Local media

    /// The folder inside each year folder that videos are organized into.
    static var videoFolderName: String {
        get { videoFolderName(fromSetting: UserDefaults.standard.string(forKey: videoFolderNameKey) ?? "") }
        set { UserDefaults.standard.set(newValue, forKey: videoFolderNameKey) }
    }

    /// The trimmed setting, or the default when it can't name one folder: blank, a path, hidden,
    /// or a year (it would read as a year folder).
    static func videoFolderName(fromSetting setting: String) -> String {
        let name = setting.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, !name.hasPrefix("."), !name.contains("/"), !name.contains(":"),
              !LocalMediaOrganizationPlanner.isYearDirectory(name) else {
            return LocalMediaOrganizationPlanner.defaultVideoFolderName
        }
        return name
    }

    static var localMediaExtensions: String {
        get {
            UserDefaults.standard.string(forKey: localMediaExtensionsKey)
                ?? FileDateRepairExtensions.defaults.joined(separator: ", ")
        }
        set {
            UserDefaults.standard.set(
                FileDateRepairExtensions.normalizedString(newValue),
                forKey: localMediaExtensionsKey
            )
        }
    }

    static var localKeepOriginalsAfterConversion: Bool {
        get {
            if UserDefaults.standard.object(forKey: localKeepOriginalsAfterConversionKey) == nil {
                return LocalMediaConversionConfig.default.keepOriginals
            }
            return UserDefaults.standard.bool(forKey: localKeepOriginalsAfterConversionKey)
        }
        set {
            UserDefaults.standard.set(newValue, forKey: localKeepOriginalsAfterConversionKey)
        }
    }

    static var localConvertHEIC: Bool {
        get {
            if UserDefaults.standard.object(forKey: localConvertHEICKey) == nil {
                return LocalMediaConversionConfig.default.convertHEIC
            }
            return UserDefaults.standard.bool(forKey: localConvertHEICKey)
        }
        set {
            UserDefaults.standard.set(newValue, forKey: localConvertHEICKey)
        }
    }

    static var localConvertLegacyVideos: Bool {
        get {
            if UserDefaults.standard.object(forKey: localConvertLegacyVideosKey) == nil {
                return LocalMediaConversionConfig.default.convertLegacyVideos
            }
            return UserDefaults.standard.bool(forKey: localConvertLegacyVideosKey)
        }
        set {
            UserDefaults.standard.set(newValue, forKey: localConvertLegacyVideosKey)
        }
    }

    static var localVideoOutputContainer: LocalVideoOutputContainer {
        get {
            guard let rawValue = UserDefaults.standard.string(forKey: localVideoOutputContainerKey),
                  let container = LocalVideoOutputContainer(rawValue: rawValue) else {
                return LocalMediaConversionConfig.default.videoOutputContainer
            }
            return container
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: localVideoOutputContainerKey)
        }
    }

    static var localVideoCodec: LocalVideoCodec {
        get {
            guard let rawValue = UserDefaults.standard.string(forKey: localVideoCodecKey),
                  let codec = LocalVideoCodec(rawValue: rawValue) else {
                return LocalMediaConversionConfig.default.videoCodec
            }
            return codec
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: localVideoCodecKey)
        }
    }

    static var localMediaConversionConfig: LocalMediaConversionConfig {
        LocalMediaConversionConfig(
            convertHEIC: localConvertHEIC,
            convertLegacyVideos: localConvertLegacyVideos,
            keepOriginals: localKeepOriginalsAfterConversion,
            videoOutputContainer: localVideoOutputContainer,
            videoCodec: localVideoCodec
        )
    }

    static var exportDirectoryURL: URL? {
        guard let path = exportDirectoryPath else { return nil }
        return URL(fileURLWithPath: path, isDirectory: true)
    }

    static func setExportDirectory(_ url: URL) {
        exportDirectoryPath = url.path
        if let bookmark = try? url.bookmarkData(
            options: .withSecurityScope,
            includingResourceValuesForKeys: nil,
            relativeTo: nil
        ) {
            UserDefaults.standard.set(bookmark, forKey: exportDirectoryBookmarkKey)
        }
    }

    /// The chosen export folder. The security-scoped bookmark wins over the stored path: it
    /// follows the folder when it is moved and is the only form that grants access in a
    /// sandboxed build. Callers start/stop access themselves (see `ExportDirectoryAccess`).
    static func resolveExportDirectory() -> URL? {
        if let data = UserDefaults.standard.data(forKey: exportDirectoryBookmarkKey) {
            var isStale = false
            if let url = try? URL(
                resolvingBookmarkData: data,
                options: .withSecurityScope,
                relativeTo: nil,
                bookmarkDataIsStale: &isStale
            ) {
                if isStale || url.path != exportDirectoryPath {
                    let didAccess = url.startAccessingSecurityScopedResource()
                    setExportDirectory(url)
                    if didAccess { url.stopAccessingSecurityScopedResource() }
                }
                return url
            }
        }
        guard let url = exportDirectoryURL, FileManager.default.fileExists(atPath: url.path) else {
            return nil
        }
        return url
    }
}

extension AppSettings {
    /// Photos folder that new "done" albums are created in. Blank keeps them at the top level.
    static var doneAlbumsFolderName: String {
        get {
            UserDefaults.standard.string(forKey: doneAlbumsFolderNameKey) ?? "_exported"
        }
        set {
            UserDefaults.standard.set(newValue, forKey: doneAlbumsFolderNameKey)
        }
    }
}
