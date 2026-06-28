import Foundation
import Supabase

@Observable
@MainActor
final class AuthManager {
    private let client: SupabaseClient

    private(set) var isAuthenticated = false
    private(set) var currentUserId: UUID?
    private(set) var isLoading = true

    init(client: SupabaseClient) {
        self.client = client
    }

    func initialize() async {
        defer { isLoading = false }
        do {
            let session = try await client.auth.session
            isAuthenticated = true
            currentUserId = session.user.id
        } catch {
            isAuthenticated = false
            currentUserId = nil
        }
    }

    func signIn(email: String, password: String) async throws {
        let session = try await client.auth.signIn(email: email, password: password)
        isAuthenticated = true
        currentUserId = session.user.id
    }

    func signUp(email: String, password: String) async throws -> Bool {
        let response = try await client.auth.signUp(email: email, password: password)
        if let session = response.session {
            isAuthenticated = true
            currentUserId = session.user.id
            return true
        }
        // Email confirmation required — not signed in yet
        return false
    }

    func signOut() async throws {
        try await client.auth.signOut()
        isAuthenticated = false
        currentUserId = nil
    }
}
