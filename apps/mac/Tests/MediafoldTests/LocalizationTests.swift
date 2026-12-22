import Foundation
@testable import Mediafold
import XCTest

final class LocalizationTests: XCTestCase {
    override func tearDown() {
        AppStrings.language = "en"
        super.tearDown()
    }

    func testPackageResolvesEnglishByDefault() {
        XCTAssertEqual(L("Cancel"), "Cancel")
    }

    func testPackageBundleIsEnglishLproj() {
        XCTAssertEqual(AppStrings.bundle.bundleURL.lastPathComponent, "en.lproj")
    }

    func testPolishResolvesFromCatalog() {
        AppStrings.language = "pl"
        XCTAssertEqual(L("Cancel"), "Anuluj")
    }

    func testEveryKeyHasPolish() throws {
        let strings = try Self.catalog("Localization/Localizable.xcstrings")
        let missing = strings.compactMap { key, entry -> String? in
            if entry["extractionState"] as? String == "stale" { return nil }
            if entry["shouldTranslate"] as? Bool == false { return nil }
            let localizations = entry["localizations"] as? [String: Any]
            guard let polish = localizations?["pl"] else { return key }
            let units = Self.stringUnits(in: polish)
            let translated = !units.isEmpty && units.allSatisfy { $0["state"] as? String == "translated" }
            return translated ? nil : key
        }
        XCTAssertTrue(missing.isEmpty, "Keys without a translated Polish value: \(missing.sorted())")
    }

    func testCatalogHasNoStaleKeys() throws {
        let strings = try Self.catalog("Localization/Localizable.xcstrings")
        let stale = strings.filter { $0.value["extractionState"] as? String == "stale" }.keys
        XCTAssertTrue(stale.isEmpty, "Keys the code no longer uses: \(stale.sorted())")
    }

    func testNoEmDashes() throws {
        var offending: [String] = []
        for file in ["Localization/Localizable.xcstrings", "InfoPlist.xcstrings"] {
            for (key, entry) in try Self.catalog(file) {
                let localizations = entry["localizations"] as? [String: Any] ?? [:]
                // Without an English value the key is the English text.
                if localizations["en"] == nil, key.contains("—") { offending.append("key: \(key)") }
                for language in ["en", "pl"] {
                    guard let localization = localizations[language] else { continue }
                    let values = Self.stringUnits(in: localization).compactMap { $0["value"] as? String }
                    if values.contains(where: { $0.contains("—") }) { offending.append("\(language): \(key)") }
                }
            }
        }
        XCTAssertTrue(offending.isEmpty, "Values with an em dash: \(offending.sorted())")
    }

    func testPhotosPromptHasPolish() throws {
        let strings = try Self.catalog("InfoPlist.xcstrings")
        let entry = try XCTUnwrap(strings["NSPhotoLibraryUsageDescription"])
        let polish = try XCTUnwrap((entry["localizations"] as? [String: Any])?["pl"])
        let units = Self.stringUnits(in: polish)
        XCTAssertFalse(units.isEmpty)
        for unit in units {
            XCTAssertEqual(unit["state"] as? String, "translated")
            XCTAssertFalse((unit["value"] as? String ?? "").isEmpty)
        }
    }

    func testPolishFilePlurals() {
        AppStrings.language = "pl"
        let expected = [1: "1 plik", 2: "2 pliki", 5: "5 plików", 12: "12 plików", 22: "22 pliki", 0: "0 plików"]
        for (count, text) in expected {
            XCTAssertEqual(LocalMediaText.chunkTitle(count), text)
        }
        XCTAssertEqual(LocalMediaText.chunkTitle(nil), "Wszystkie pliki")
    }

    func testEnglishFilePlurals() {
        XCTAssertEqual(LocalMediaText.chunkTitle(1), "1 file")
        XCTAssertEqual(LocalMediaText.chunkTitle(2), "2 files")
    }

    func testPolishRepairSubtitle() {
        AppStrings.language = "pl"
        XCTAssertEqual(
            LocalMediaText.repairSubtitle(scanned: 5, wrong: 2, repaired: 0, remaining: 2),
            "Przeskanowano 5 plików, 2 mają złą datę. Nic się nie zmieni, dopóki nie potwierdzisz."
        )
    }

    func testPolishSentencesWithSeveralCounts() {
        AppStrings.language = "pl"
        XCTAssertEqual(
            LocalMediaText.organizeSubtitle(moves: 3, scanned: 12, alreadyOrganized: 4, videoFolderName: "Videos"),
            "Przeskanowano plików: 12, do przeniesienia: 3, już uporządkowane: 4. Filmy trafią do RRRR/Videos."
        )
        XCTAssertEqual(
            LocalMediaText.summaryHeader(LocalMediaOrganizationSummary(moved: 22, failed: 5, total: 27)).subtitle,
            "Nie udało się przenieść 5 plików. Pozostały na miejscu."
        )
        XCTAssertEqual(MediaSummary.text(photoCount: 2, videoCount: 5, mediaCount: 7), "2 zdjęcia, 5 filmów")
    }

    func testPolishReplacementSummaryReadsAsOneSentence() {
        AppStrings.language = "pl"
        let summary = LocalMediaReplacementSummary(replaced: 3, keptCopyName: 1, failed: 0, cancelled: 2)
        XCTAssertEqual(
            LocalMediaText.replacementSummary(summary),
            "Zastąpiono: 3, zachowano nazwę kopii: 1, niepowodzenia: 0, anulowano: 2"
        )
    }

    func testPolishMoveStepIsANoun() {
        AppStrings.language = "pl"
        XCTAssertEqual(
            WorkflowSteps.externalDrive(.review).items.map(\.title), ["Przegląd", "Przenoszenie", "Podsumowanie"]
        )
        XCTAssertEqual(L("Move"), "Przenieś")
    }

    func testPolishNotificationCountAgrees() {
        AppStrings.language = "pl"
        let one = ExternalDriveRunSummary(
            kind: .move, totalUnits: 2, attemptedUnits: 2, succeededUnits: 1,
            results: [ExternalDriveRunResult(relativePath: "a", outcome: .failed("x"))],
            notAttempted: [], wasCancelled: false, stoppedReason: nil
        )
        XCTAssertEqual(
            ExternalDriveText.notificationBody(one, destinationName: "MEDIA"),
            "Przeniesiono 1 z 2 na MEDIA, 1 wymaga uwagi"
        )
    }

    @MainActor
    func testPolishNotice() {
        AppStrings.language = "pl"
        let state = AppState()
        state.isPresentingModalUI = { false }
        XCTAssertFalse(state.updates.isSupported)
        XCTAssertEqual(
            state.decision(for: .checkForUpdates),
            .notice("Ta kopia została zbudowana ze źródeł, więc nie aktualizuje się sama.")
        )
    }

    func testPolishServiceError() {
        AppStrings.language = "pl"
        XCTAssertEqual(
            ExternalDriveMover.changedMessage,
            "Coś się zmieniło od czasu sprawdzenia. Sprawdź ponownie (⌘R)."
        )
        XCTAssertEqual(ExternalDriveMover.nothingToMoveMessage, "Nie ma nic do przeniesienia")
    }

    func testPolishCountsAndFieldsInServiceMessages() {
        AppStrings.language = "pl"
        let difference = MetadataDifference(field: "xattr com.example.x", before: "missing", after: "ab12")
        XCTAssertEqual(difference.localizedField, "atrybut rozszerzony com.example.x")
        XCTAssertEqual(difference.localizedBefore, "brak")
        XCTAssertEqual(
            LocalMediaReplacementError.sizeMismatch(copy: (12_345, 9), original: (12_345, 10)).errorDescription,
            "Przekonwertowana kopia ma wymiary 12345×9 px, a oryginał 12345×10"
        )
    }

    func testPolishDifferenceMessageAgreesWithAnyField() {
        AppStrings.language = "pl"
        let difference = MetadataDifference(field: "flags", before: "0x0", after: "0x8000")
        let field = difference.localizedField
        XCTAssertEqual(
            L("Copied, but \(field) differs: \(difference.localizedBefore) → \(difference.localizedAfter)"),
            "Skopiowano, ale kopia różni się od oryginału (flagi Findera): 0x0 → 0x8000"
        )
        let path = "a.jpg"
        XCTAssertEqual(
            L("\(path): \(field) differs: \(difference.localizedBefore) → \(difference.localizedAfter)"),
            "a.jpg: kopia różni się od oryginału (flagi Findera): 0x0 → 0x8000"
        )
    }

    func testAlbumNameFallbackStaysEnglish() {
        AppStrings.language = "pl"
        let name = PhotosService.albumName(fromTitle: nil)
        XCTAssertEqual(name, "Untitled")
        XCTAssertEqual(PhotosService.destinationAlbumTitle(forSourceAlbumNamed: name, suffix: "_done"), "Untitled_done")
    }

    @MainActor
    func testPolishBusyNoticeReadsAfterTheColon() {
        AppStrings.language = "pl"
        let state = AppState()
        state.route = .localPhotos
        state.localPhotosService.isReplacing = true
        XCTAssertEqual(
            state.busyReason(),
            "Trwa operacja: Zastępowanie oryginałów. Użyj przycisku Anuluj albo poczekaj na zakończenie."
        )
    }

    func testPolishOrganizeCompleteMessaging() {
        AppStrings.language = "pl"
        let album = PhotoAlbum(
            id: "a", name: "Wakacje", mediaCount: 3, photoCount: 3, videoCount: 0, collectionIdentifier: "c"
        )
        let hidden = OrganizeCompleteMessaging.sidebar(allAlbums: [album], selectableAlbums: [])
        XCTAssertEqual(hidden.title, "Brak widocznych albumów")
        XCTAssertEqual(
            hidden.description, "Wszystkie albumy są wyłączone. Włącz album w Ustawieniach, aby go uporządkować."
        )
        let done = OrganizeCompleteMessaging.sidebar(allAlbums: [], selectableAlbums: [])
        XCTAssertEqual(done.title, "Wszystko uporządkowane")
        XCTAssertTrue(done.description.hasSuffix("Twoja biblioteka jest uporządkowana."), done.description)
    }

    func testPolishWorkflowNames() {
        AppStrings.language = "pl"
        XCTAssertEqual(AppRoute.home.title, "Start")
        XCTAssertEqual(AppRoute.photos.title, "Eksport ze Zdjęć iCloud")
        XCTAssertEqual(AppRoute.localPhotos.title, "Porządkowanie plików")
        XCTAssertEqual(AppRoute.externalDrive.title, "Przenoszenie na dysk zewnętrzny")
    }

    func testPolishDateChangeWithSeconds() throws {
        AppStrings.language = "pl"
        let calendar = Calendar(identifier: .gregorian)
        let old = try XCTUnwrap(calendar.date(
            from: DateComponents(year: 2019, month: 7, day: 14, hour: 18, minute: 5, second: 7)
        ))
        let new = try XCTUnwrap(calendar.date(
            from: DateComponents(year: 2019, month: 7, day: 14, hour: 18, minute: 5, second: 41)
        ))
        let change = AppDateText.change(from: old, to: new)
        XCTAssertEqual(change.old, "14 lip 2019, 18:05:07")
        XCTAssertEqual(change.new, "14 lip 2019, 18:05:41")
    }

    func testPolishLocalMediaProgressSubtitles() {
        AppStrings.language = "pl"
        XCTAssertEqual(
            LocalMediaProgress.subtitle(isScanning: true, isConverting: false, isRepairing: false, isReplacing: false),
            "Podczas skanowania nic się nie zmienia."
        )
        XCTAssertEqual(
            LocalMediaProgress.subtitle(isScanning: false, isConverting: true, isRepairing: false, isReplacing: false),
            "Możesz anulować w każdej chwili. Pliki już przekonwertowane zostają zachowane."
        )
        XCTAssertEqual(
            LocalMediaProgress.subtitle(isScanning: false, isConverting: false, isRepairing: true, isReplacing: false),
            "Możesz anulować w każdej chwili. Pliki z naprawionymi datami zachowują nowe daty."
        )
        XCTAssertEqual(
            LocalMediaProgress.subtitle(isScanning: false, isConverting: false, isRepairing: false, isReplacing: true),
            "Możesz anulować w każdej chwili. Pliki już zastąpione pozostają zastąpione."
        )
        XCTAssertEqual(
            LocalMediaProgress.subtitle(isScanning: false, isConverting: false, isRepairing: false, isReplacing: false),
            "Możesz anulować w każdej chwili. Pliki już przeniesione zostają w folderach lat."
        )
    }

    func testPolishMoreIssuesRow() {
        AppStrings.language = "pl"
        XCTAssertEqual(LocalMediaIssues.moreText(hidden: 12_345), "Jeszcze 12\u{A0}345")
    }

    // MARK: - Catalog reading

    /// The `strings` dictionary of a catalog under `Mediafold/`, read from the source tree.
    static func catalog(_ path: String) throws -> [String: [String: Any]] {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Mediafold")
            .appendingPathComponent(path)
        let json = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any]
        return try XCTUnwrap(json?["strings"] as? [String: [String: Any]])
    }

    /// Every `stringUnit` in a localization, including those nested in plural or device variations.
    static func stringUnits(in node: Any) -> [[String: Any]] {
        if let array = node as? [Any] { return array.flatMap { stringUnits(in: $0) } }
        guard let dictionary = node as? [String: Any] else { return [] }
        var units: [[String: Any]] = []
        for (key, value) in dictionary {
            if key == "stringUnit", let unit = value as? [String: Any] {
                units.append(unit)
            } else {
                units += stringUnits(in: value)
            }
        }
        return units
    }
}
