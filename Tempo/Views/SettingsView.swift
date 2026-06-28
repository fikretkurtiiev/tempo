import SwiftUI
import ServiceManagement

struct SettingsView: View {
    @Environment(AppSettings.self) private var appSettings
    @Environment(LaunchAtLoginManager.self) private var launchManager
    @Environment(AuthManager.self) private var authManager

    @State private var breakMinutes: Int = 60
    @State private var launchAtLogin = false
    @State private var isSigningOut = false
    @State private var signOutError: String?

    var body: some View {
        Form {
            Section("Notifications") {
                Stepper(
                    "Break reminder every \(breakMinutes) min",
                    value: $breakMinutes,
                    in: 1...480,
                    step: 5
                )
                .onChange(of: breakMinutes) { _, v in
                    appSettings.setBreakInterval(v)
                }
            }

            Section("System") {
                Toggle("Launch at Login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, v in
                        launchManager.setEnabled(v)
                    }

                if launchManager.requiresApproval {
                    Text("Open System Settings → General → Login Items to approve.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if let error = launchManager.errorMessage {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }

            Section("Account") {
                Button(role: .destructive) {
                    isSigningOut = true
                    Task {
                        do {
                            try await authManager.signOut()
                        } catch {
                            signOutError = error.localizedDescription
                        }
                        isSigningOut = false
                    }
                } label: {
                    if isSigningOut {
                        ProgressView().controlSize(.small)
                    } else {
                        Text("Sign Out")
                    }
                }
                .disabled(isSigningOut)

                if let error = signOutError {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
        }
        .formStyle(.grouped)
        .padding(8)
        .frame(width: 340)
        .onAppear {
            breakMinutes = appSettings.breakIntervalMinutes
            launchAtLogin = launchManager.isEnabled
        }
    }
}
