import SwiftUI

struct SignInView: View {
    @Environment(AuthManager.self) private var authManager

    @State private var email = ""
    @State private var password = ""
    @State private var isSignUp = false
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var confirmationSent = false

    var body: some View {
        VStack(spacing: 16) {
            Text("Tempo")
                .font(.title2.bold())

            Picker("", selection: $isSignUp) {
                Text("Sign In").tag(false)
                Text("Sign Up").tag(true)
            }
            .pickerStyle(.segmented)
            .onChange(of: isSignUp) { _, _ in
                errorMessage = nil
                confirmationSent = false
            }

            if confirmationSent {
                VStack(spacing: 8) {
                    Image(systemName: "envelope.circle.fill")
                        .font(.largeTitle)
                        .foregroundStyle(.indigo)
                    Text("Check your email")
                        .font(.headline)
                    Text("We sent a confirmation link to **\(email)**. Click it to activate your account, then sign in.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.vertical, 8)

                Button("Back to Sign In") {
                    isSignUp = false
                    confirmationSent = false
                }
                .buttonStyle(.bordered)
            } else {
                VStack(spacing: 8) {
                    TextField("Email", text: $email)
                        .textFieldStyle(.roundedBorder)
                        .textContentType(.emailAddress)

                    SecureField("Password", text: $password)
                        .textFieldStyle(.roundedBorder)
                        .textContentType(isSignUp ? .newPassword : .password)
                }

                if let error = errorMessage {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                        .multilineTextAlignment(.center)
                }

                Button(action: submit) {
                    if isLoading {
                        ProgressView().controlSize(.small)
                    } else {
                        Text(isSignUp ? "Create Account" : "Sign In")
                            .frame(maxWidth: .infinity)
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(isLoading || email.isEmpty || password.isEmpty)
            }
        }
        .padding(20)
        .frame(width: 260)
    }

    private func submit() {
        isLoading = true
        errorMessage = nil
        Task {
            do {
                if isSignUp {
                    let signedIn = try await authManager.signUp(email: email, password: password)
                    if !signedIn { confirmationSent = true }
                } else {
                    try await authManager.signIn(email: email, password: password)
                }
            } catch {
                errorMessage = error.localizedDescription
            }
            isLoading = false
        }
    }
}
