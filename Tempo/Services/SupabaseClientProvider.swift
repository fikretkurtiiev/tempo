import Foundation
import Supabase

@MainActor
final class SupabaseClientProvider {
    static let shared = SupabaseClientProvider()

    let client: SupabaseClient

    private init() {
        guard
            let urlString = Bundle.main.object(forInfoDictionaryKey: "SUPABASEUrl") as? String,
            let anonKey = Bundle.main.object(forInfoDictionaryKey: "SUPABASEAnonKey") as? String,
            let url = URL(string: urlString),
            !urlString.contains("YOUR-PROJECT.supabase.co"),
            !anonKey.contains("YOUR-ANON")
        else {
            fatalError(
                "Missing Supabase credentials. Copy Config/Secrets.example.xcconfig → " +
                "Config/Secrets.xcconfig and fill in SUPABASE_URL and SUPABASE_ANON_KEY."
            )
        }

        client = SupabaseClient(
            supabaseURL: url,
            supabaseKey: anonKey,
            options: SupabaseClientOptions(
                auth: SupabaseClientOptions.AuthOptions(
                    emitLocalSessionAsInitialSession: true
                )
            )
        )
    }
}
