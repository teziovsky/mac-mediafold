import Foundation

/// One line of the home screen's Status group.
struct HomeStatus: Equatable {
    enum Level: Equatable {
        case good
        case warning
        case neutral
    }

    let level: Level
    let text: String

    static func photos(_ state: PhotosAuthorizationState) -> HomeStatus {
        switch state {
        case .authorized: HomeStatus(level: .good, text: L("Allowed"))
        case .limited: HomeStatus(level: .warning, text: L("Limited access"))
        case .denied, .restricted: HomeStatus(level: .warning, text: L("Not allowed"))
        case .notDetermined: HomeStatus(level: .neutral, text: L("Not asked yet"))
        }
    }

    static func drive(name: String, preflight: ExternalDrivePreflight) -> HomeStatus {
        switch preflight {
        case .ready: HomeStatus(level: .good, text: L("\(name) connected"))
        case .notConnected: HomeStatus(level: .warning, text: L("\(name) not connected"))
        case .notChosen: HomeStatus(level: .neutral, text: L("Not chosen"))
        }
    }
}

/// Everything the home screen's Status group shows.
struct HomeStatusReport: Equatable {
    var photos = HomeStatus.photos(.notDetermined)
    var drive = HomeStatus(level: .neutral, text: L("Not chosen"))

    /// Looks at the saved drive folder as it is right now.
    static func current(photos: PhotosAuthorizationState) -> HomeStatusReport {
        let folder = AppSettings.resolveExternalDriveFolder(.destination)
        return HomeStatusReport(
            photos: .photos(photos),
            drive: .drive(name: folder.name, preflight: ExternalDriveLocations.preflight(destination: folder))
        )
    }
}
