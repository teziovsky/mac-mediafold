import SwiftUI
import XCTest
@testable import Mediafold

@MainActor
final class ScreenLayoutTests: XCTestCase {
    /// The window can't get smaller than its content's minimum. When a wrapping text leaked its
    /// height at zero width, the split view grew past the window and pushed the sidebar off screen.
    func testEmptyScreenFitsTheSmallestWindow() {
        let screen = EmptyScreen(
            .folder, title: "Choose a media folder",
            message: "It is scanned with all its subfolders. Every change is previewed before anything moves."
        )
        let minimum = NSHostingController(rootView: screen).sizeThatFits(in: .zero)
        XCTAssertLessThan(minimum.height, 400)
    }

    /// The names in Polish are longer: the sidebar cut "Przenoszenie na dysk zewnętrzny" short.
    func testSidebarShowsWholeWorkflowNamesInBothLanguages() {
        let language = AppStrings.language
        defer { AppStrings.language = language }
        for language in ["en", "pl"] {
            AppStrings.language = language
            for route in AppRoute.sidebar {
                let row = SidebarRow {} label: {
                    RouteTile(route: route)
                    // The open workflow's name is semibold, so wider.
                    Text(route.title).fontWeight(.semibold).fixedSize()
                }
                .font(.system(size: 13))
                .fixedSize()
                let needed = NSHostingController(rootView: row).sizeThatFits(in: .zero).width
                XCTAssertGreaterThanOrEqual(
                    SidebarView.width - 2 * SidebarView.margin, needed, "\(language): \(route.title)"
                )
            }
        }
    }

    func testSidebarKeepsTheWidthOfTheDesignInEnglish() {
        XCTAssertEqual(SidebarView.width, SidebarView.designWidth)
    }
}
