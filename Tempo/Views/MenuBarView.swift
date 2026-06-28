import SwiftUI

struct MenuBarView: View {
    @Environment(AuthManager.self) private var authManager
    @Environment(TimerEngine.self) private var timerEngine
    @Environment(NotificationManager.self) private var notificationManager
    @Environment(MenuBarViewModel.self) private var viewModel

    @Environment(\.openWindow) private var openWindow

    @State private var hasInitialized = false

    var body: some View {
        Group {
            if authManager.isLoading {
                ProgressView()
                    .padding(24)
            } else if !authManager.isAuthenticated {
                SignInView()
            } else {
                mainContent
            }
        }
        .task {
            guard !hasInitialized else { return }
            hasInitialized = true
            await authManager.initialize()
            if authManager.isAuthenticated {
                await notificationManager.requestAuthorization()
                await viewModel.loadTodayTotal()
            }
        }
        .onChange(of: authManager.isAuthenticated) { _, isAuth in
            if isAuth {
                Task {
                    await notificationManager.requestAuthorization()
                    await viewModel.loadTodayTotal()
                }
            }
        }
    }

    @ViewBuilder
    private var mainContent: some View {
        VStack(spacing: 0) {
            timerSection
            Divider()
            actionButtons
        }
        .frame(width: 240)
    }

    private var timerSection: some View {
        VStack(spacing: 8) {
            Button(action: { Task { await viewModel.toggleTracking() } }) {
                Label(
                    timerEngine.isTracking ? "Stop" : "Start",
                    systemImage: timerEngine.isTracking ? "stop.circle.fill" : "play.circle.fill"
                )
                .font(.title3.weight(.semibold))
                .foregroundStyle(timerEngine.isTracking ? Color.red : Color.green)
            }
            .buttonStyle(.plain)

            if timerEngine.isTracking, let start = timerEngine.startedAt {
                TimelineView(.periodic(from: start, by: 1)) { _ in
                    Text(elapsedString(from: start))
                        .font(.system(.title, design: .monospaced).weight(.light))
                        .foregroundStyle(.primary)
                }
            }

            HStack {
                Text("Today")
                    .foregroundStyle(.secondary)
                Spacer()
                Text(formatDuration(viewModel.todayTotal))
                    .foregroundStyle(.secondary)
                    .font(.system(.body, design: .monospaced))
            }
            .font(.caption)

            if let error = viewModel.actionError {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(16)
    }

    private var actionButtons: some View {
        HStack {
            Button("Dashboard") {
                NSApp.activate(ignoringOtherApps: true)
                openWindow(id: "dashboard")
            }
            .buttonStyle(.plain)
            .font(.caption)

            Spacer()

            Button("Settings") {
                NSApp.activate(ignoringOtherApps: true)
                openWindow(id: "settings")
            }
            .buttonStyle(.plain)
            .font(.caption)

            Divider().frame(height: 12)

            Button("Sign Out") {
                Task { try? await authManager.signOut() }
            }
            .buttonStyle(.plain)
            .font(.caption)
            .foregroundStyle(.secondary)

            Divider().frame(height: 12)

            Button("Exit") {
                NSApp.terminate(nil)
            }
            .buttonStyle(.plain)
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    private func elapsedString(from start: Date) -> String {
        let elapsed = Int(Date().timeIntervalSince(start))
        let h = elapsed / 3600
        let m = (elapsed % 3600) / 60
        let s = elapsed % 60
        return String(format: "%d:%02d:%02d", h, m, s)
    }

    private func formatDuration(_ seconds: TimeInterval) -> String {
        let total = Int(seconds)
        let h = total / 3600
        let m = (total % 3600) / 60
        return String(format: "%dh %02dm", h, m)
    }
}
