#if APP_STORE
import Foundation
import Overlo4dCore

/// The account server. While `server` is nil the app has no account screens and sends nothing.
/// Set it once the server exists (supabase/README.md), together with the privacy answers listed there.
enum CloudConfig {
    static let server: CloudServer? = nil
    /// Also needs the Sign in with Apple capability and token revocation on account deletion.
    static let offersSignInWithApple = false
}
#endif
