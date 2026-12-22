import Foundation
@testable import Mediafold
import XCTest

/// Polish wording and plural agreement pinned by the final sweep (see also `LocalizationTests`).
final class LocalizationWordingTests: XCTestCase {
    override func tearDown() {
        AppStrings.language = "en"
        super.tearDown()
    }

    func testPolishFewFormInAnotherSentence() {
        AppStrings.language = "pl"
        XCTAssertEqual(L("\(1) issues"), "1 problem")
        XCTAssertEqual(L("\(3) issues"), "3 problemy")
        XCTAssertEqual(L("\(5) issues"), "5 problemów")
        XCTAssertEqual(L("\(3) have a wrong date"), "3 mają złą datę")
        XCTAssertEqual(L("\(5) have a wrong date"), "5 ma złą datę")
    }

    func testFilesStayInTheirYearFolderAgrees() {
        XCTAssertEqual(L("\(1) files stay in their year folder"), "1 file stays in its year folder")
        XCTAssertEqual(L("\(2) files stay in their year folder"), "2 files stay in their year folder")
        AppStrings.language = "pl"
        let expected = [
            1: "1 plik zostaje w swoim folderze roku", 2: "2 pliki zostają w swoim folderze roku",
            5: "5 plików zostaje w swoim folderze roku", 22: "22 pliki zostają w swoim folderze roku"
        ]
        for (count, text) in expected {
            XCTAssertEqual(L("\(count) files stay in their year folder"), text)
        }
    }

    func testProgressTitleResolvesInBothLanguages() {
        XCTAssertEqual(L("\(3) of \(12) files"), "3 of 12 files")
        XCTAssertEqual(L("\(1) of \(1) files"), "1 of 1 file")
        AppStrings.language = "pl"
        XCTAssertEqual(L("\(3) of \(12) files"), "Pliki: 3 z 12")
    }

    @MainActor
    func testPolishNoticeNamesTheCommand() {
        AppStrings.language = "pl"
        let state = AppState()
        state.isPresentingModalUI = { false }
        state.route = .home
        XCTAssertEqual(
            state.decision(for: .toggleThumbnails),
            .notice("Wyświetlanie miniatur działa tylko w trybie „Eksport ze Zdjęć iCloud”.")
        )
        XCTAssertEqual(state.decision(for: .refresh), .notice("Najpierw wybierz tryb."))
    }

    func testPolishWordingFromTheFinalSweep() {
        AppStrings.language = "pl"
        XCTAssertEqual(L("Fix at once"), "Liczba plików na raz")
        XCTAssertEqual(L("Organized"), "Uporządkowane")
        XCTAssertEqual(L("Moves to album"), "Album docelowy")
        XCTAssertEqual(L("Organization"), "Porządkowanie")
        XCTAssertEqual(L("Organize into year folders"), "Porządkuj w folderach lat")
        XCTAssertEqual(L("Folder for done albums"), "Folder na gotowe albumy")
        XCTAssertEqual(L("Interface language"), "Język interfejsu")
        XCTAssertEqual(L("Language"), "Język")
        XCTAssertEqual(L("Not media, left in place"), "To nie multimedia, zostają na miejscu")
        XCTAssertEqual(
            L("Identical copies, the originals can go"), "Identyczne kopie, oryginały można przenieść do Kosza"
        )
        XCTAssertEqual(
            L("The run couldn't start. Press Check Again (⌘R) and try again."),
            "Nie udało się rozpocząć przenoszenia. Kliknij „Sprawdź ponownie” (⌘R) i spróbuj jeszcze raz."
        )
        XCTAssertEqual(
            L("Nothing left to organize. Your library is caught up."),
            "Nie ma już nic do uporządkowania. Biblioteka jest na bieżąco."
        )
        XCTAssertEqual(
            L("Allow full access to your Photos library in System Settings. The other workflows work without it."),
            "Zezwól na pełny dostęp do biblioteki Zdjęć w Ustawieniach systemowych. Pozostałe tryby działają bez niego."
        )
    }

    func testPolishCheckAgainMessagesUseOneVerb() {
        AppStrings.language = "pl"
        let drive = "MEDIA"
        XCTAssertEqual(
            L("\(drive) is no longer the drive this run started on. Connect it and press Check Again (⌘R)."),
            "MEDIA to już nie ten dysk, na którym zaczęła się operacja. Podłącz go i kliknij „Sprawdź ponownie” (⌘R)."
        )
        XCTAssertEqual(
            L("\(drive) was disconnected. Connect it and press Check Again (⌘R)."),
            "Dysk MEDIA został odłączony. Podłącz go i kliknij „Sprawdź ponownie” (⌘R)."
        )
        XCTAssertEqual(
            L("Finish this step first. Move starts with the button at the top of the review."),
            "Najpierw zakończ ten krok. Przenoszenie zaczynasz przyciskiem u góry przeglądu."
        )
    }

    func testPolishDriveMessagesNameDriveAndFolderCorrectly() {
        AppStrings.language = "pl"
        let drive = "MEDIA"
        XCTAssertEqual(
            L("\(drive) isn't connected. Connect the drive and press Check Again (⌘R)."),
            "MEDIA: brak połączenia. Podłącz dysk i kliknij „Sprawdź ponownie” (⌘R)."
        )
        XCTAssertEqual(
            L("Not enough space on \(drive): \("2 GB") to move, \("1 GB") free."),
            "Za mało miejsca na dysku MEDIA: do przeniesienia 2 GB, wolne 1 GB."
        )
        XCTAssertEqual(
            L("Couldn't flush the copy to \("Archiwum"): \("busy")"),
            "Nie udało się zapisać kopii do folderu Archiwum: busy"
        )
    }
}
