import AppKit
import Combine
import SwiftUI

/// The landing screen: the workflows, and whether what they need is ready.
struct HomeView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        ScreenColumn {
            PageHeader(.home, AppBranding.appName, AppRoute.home.subtitle)
            RowGroup {
                ForEach(AppRoute.workflows, id: \.self, content: workflowRow)
            }
            RowGroup(L("Status")) {
                photosRow
                driveRow
            }
        }
        .toolbar {
            TitleBarHeightItem()
            ToolbarSpacer(.flexible)
            ExportsToolbarItem()
        }
        .onAppear(perform: appState.refreshHomeStatus)
        .onChange(of: appState.photosService.authorizationState) { appState.refreshHomeStatus() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            appState.refreshHomeStatus()
        }
        .onReceive(NSWorkspace.volumeChanges) { _ in appState.refreshHomeStatus() }
    }

    private func workflowRow(_ route: AppRoute) -> some View {
        Button {
            appState.run(.openWorkflow(route))
        } label: {
            GroupRow(route.title, subtitle: route.subtitle, minHeight: 56) {
                RouteTile(route: route, size: 30)
            } trailing: {
                RowChevron()
            }
        }
        .buttonStyle(RowButtonStyle())
        .accessibilityLabel(route.title)
        .accessibilityHint(route.subtitle)
    }

    private var photosRow: some View {
        let status = appState.homeStatus.photos
        return GroupRow(L("Photos access")) {
            StatusLabel(status)
            switch appState.photosService.authorizationState {
            case .limited, .denied, .restricted:
                if status.level == .warning {
                    Button("Open System Settings…", action: PhotosPrivacySettings.open)
                        .buttonStyle(.small)
                }
            case .notDetermined:
                if status.level == .neutral {
                    Button("Grant Access…") { Task { await appState.requestPhotosAccess() } }
                        .buttonStyle(.small)
                }
            case .authorized:
                EmptyView()
            }
        }
    }

    private var driveRow: some View {
        let status = appState.homeStatus.drive
        return GroupRow(L("Archive drive")) {
            StatusLabel(status)
            if status.level == .neutral {
                Button("Choose…") { appState.showSettings(.externalDrive) { openSettings() } }
                    .buttonStyle(.small)
            }
        }
    }
}

extension NSWorkspace {
    /// A drive was connected or removed.
    static var volumeChanges: some Publisher<Notification, Never> {
        let center = shared.notificationCenter
        return center.publisher(for: didMountNotification)
            .merge(with: center.publisher(for: didUnmountNotification))
            .receive(on: DispatchQueue.main)
    }
}
