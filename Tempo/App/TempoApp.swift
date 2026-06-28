import SwiftUI

@main
struct TempoApp: App {
    @State private var authManager: AuthManager
    @State private var timerEngine: TimerEngine
    @State private var repository: SupabaseRepository
    @State private var notificationManager: NotificationManager
    @State private var launchAtLoginManager: LaunchAtLoginManager
    @State private var appSettings: AppSettings
    @State private var menuBarVM: MenuBarViewModel
    @State private var dashboardVM: DashboardViewModel

    init() {
        let client = SupabaseClientProvider.shared.client
        let repo = SupabaseRepository(client: client)
        let auth = AuthManager(client: client)
        let nm = NotificationManager()
        let settings = AppSettings()
        let engine = TimerEngine(repository: repo, notificationManager: nm)
        let menuVM = MenuBarViewModel(
            timerEngine: engine,
            repository: repo,
            authManager: auth,
            appSettings: settings
        )
        let dashVM = DashboardViewModel(repository: repo)

        _repository = State(initialValue: repo)
        _authManager = State(initialValue: auth)
        _notificationManager = State(initialValue: nm)
        _appSettings = State(initialValue: settings)
        _launchAtLoginManager = State(initialValue: LaunchAtLoginManager())
        _timerEngine = State(initialValue: engine)
        _menuBarVM = State(initialValue: menuVM)
        _dashboardVM = State(initialValue: dashVM)
    }

    var body: some Scene {
        MenuBarExtra("Tempo", systemImage: "timer") {
            MenuBarView()
                .environment(authManager)
                .environment(timerEngine)
                .environment(repository)
                .environment(notificationManager)
                .environment(appSettings)
                .environment(launchAtLoginManager)
                .environment(menuBarVM)
        }
        .menuBarExtraStyle(.window)

        Window("Dashboard", id: "dashboard") {
            DashboardView()
                .environment(dashboardVM)
        }
        .windowResizability(.contentSize)
        .defaultPosition(.center)

        Window("Settings", id: "settings") {
            SettingsView()
                .environment(appSettings)
                .environment(launchAtLoginManager)
                .environment(authManager)
        }
        .windowResizability(.contentSize)
        .defaultPosition(.center)
    }
}
