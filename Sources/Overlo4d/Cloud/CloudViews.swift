#if APP_STORE
import AuthenticationServices
import CryptoKit
import SwiftUI
import Overlo4dKit

/// The row in Settings. Nothing shows until there is a server to sign in to.
struct AccountSettingsLink: View {
    @Environment(CloudStore.self) private var cloud

    var body: some View {
        if cloud.isAvailable {
            VStack(alignment: .leading, spacing: 12) {
                Text("Account").eyebrow(11.5)
                NavigationLink {
                    AccountView()
                } label: {
                    HStack {
                        Label(cloud.email ?? "Sync across devices", systemImage: "arrow.triangle.2.circlepath")
                            .font(Typo.body(15, .semibold))
                            .foregroundStyle(Theme.ink)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Theme.ink3)
                            .accessibilityHidden(true)
                    }
                    .frame(minHeight: 44)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .card(padding: 12, cornerRadius: 18)
            }
        }
    }
}

struct AccountView: View {
    @Environment(CloudStore.self) private var cloud

    var body: some View {
        Form {
            switch cloud.step {
            case .signedOut: SignInSections()
            case .confirmingEmail(let email): ConfirmEmailSection(email: email)
            case .resettingPassword(let email): NewPasswordSection(email: email)
            case .needsRecoveryCode: RecoveryEntrySection()
            case .showingRecoveryCode(let code): NewRecoveryCodeSection(code: code)
            case .ready: SyncSections()
            }
            if let problem = cloud.problem {
                Text(problem).foregroundStyle(.red)
            }
        }
        .disabled(cloud.isBusy)
        .overlay { if cloud.isBusy { ProgressView() } }
        .navigationTitle("Account")
        // A phone that has just signed in syncs without being asked.
        .task(id: cloud.step) {
            if cloud.step == .ready && cloud.lastSync == nil { await cloud.sync() }
        }
    }
}

private struct SignInSections: View {
    @Environment(CloudStore.self) private var cloud
    @Environment(\.colorScheme) private var colorScheme
    @State private var email = ""
    @State private var password = ""
    @State private var nonce = ""

    private static let minimumPasswordLength = 8

    private var address: String { email.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var isComplete: Bool { address.contains("@") && password.count >= Self.minimumPasswordLength }

    var body: some View {
        Section {
            TextField("Email", text: $email)
                .textContentType(.emailAddress)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            SecureField("Password", text: $password)
                .textContentType(.password)
            Button("Sign in") { Task { await cloud.signIn(email: address, password: password) } }
                .disabled(!isComplete)
            Button("Create account") { Task { await cloud.signUp(email: address, password: password) } }
                .disabled(!isComplete)
            Button("Forgot password?") { Task { await cloud.requestPasswordReset(email: address) } }
                .disabled(!address.contains("@"))
        } footer: {
            Text("An account is optional. It keeps your devices in step. Your data is encrypted on this iPhone before it is sent, so the server can't read it. Passwords need 8 characters or more.")
        }
        if CloudConfig.offersSignInWithApple {
            Section {
                SignInWithAppleButton(.continue) { request in
                    nonce = UUID().uuidString
                    request.requestedScopes = [.email]
                    request.nonce = SHA256.hash(data: Data(nonce.utf8)).map { String(format: "%02x", $0) }.joined()
                } onCompletion: { result in
                    guard case .success(let authorization) = result,
                          let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
                          let token = credential.identityToken.flatMap({ String(data: $0, encoding: .utf8) }) else { return }
                    Task { await cloud.signInWithApple(identityToken: token, nonce: nonce) }
                }
                .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
                .frame(height: 44)
            }
        }
    }
}

private struct ConfirmEmailSection: View {
    @Environment(CloudStore.self) private var cloud
    let email: String
    @State private var code = ""

    var body: some View {
        Section {
            TextField("Code from the email", text: $code)
                .textContentType(.oneTimeCode)
                .keyboardType(.numberPad)
            Button("Confirm") { Task { await cloud.confirm(email: email, code: code) } }
                .disabled(code.isEmpty)
            Button("Start over", role: .cancel) { cloud.startOver() }
        } footer: {
            Text("We sent a code to \(email).")
        }
    }
}

private struct NewPasswordSection: View {
    @Environment(CloudStore.self) private var cloud
    let email: String
    @State private var code = ""
    @State private var password = ""

    var body: some View {
        Section {
            TextField("Code from the email", text: $code)
                .textContentType(.oneTimeCode)
                .keyboardType(.numberPad)
            SecureField("New password", text: $password)
                .textContentType(.newPassword)
            Button("Change password") {
                Task { await cloud.resetPassword(email: email, code: code, newPassword: password) }
            }
            .disabled(code.isEmpty || password.count < 8)
            Button("Start over", role: .cancel) { cloud.startOver() }
        } footer: {
            Text("We sent a code to \(email).")
        }
    }
}

private struct NewRecoveryCodeSection: View {
    @Environment(CloudStore.self) private var cloud
    let code: String

    var body: some View {
        Section {
            Text(code)
                .font(.system(.body, design: .monospaced))
                .textSelection(.enabled)
            ShareLink("Save the code", item: code)
            Button("I've saved it") { cloud.recoveryCodeSaved() }
        } header: {
            Text("Your recovery code")
        } footer: {
            Text("Your other devices get the key through iCloud Keychain. If that fails, only this code opens your synced data. We can't recover it for you.")
        }
    }
}

private struct RecoveryEntrySection: View {
    @Environment(CloudStore.self) private var cloud
    @State private var code = ""

    var body: some View {
        Section {
            TextField("Recovery code", text: $code, axis: .vertical)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
            Button("Unlock and sync") { Task { await cloud.useRecoveryCode(code) } }
            .disabled(code.isEmpty)
        } footer: {
            Text("This account already has data. Enter its recovery code to merge it with this iPhone. A copy of what's here is kept first.")
        }
        AccountLeavingSection()
    }
}

private struct SyncSections: View {
    @Environment(CloudStore.self) private var cloud
    @State private var showsCode = false

    var body: some View {
        Section {
            Button("Sync now", systemImage: "arrow.triangle.2.circlepath") { Task { await cloud.sync() } }
        } footer: {
            if let last = cloud.lastSync {
                Text("Last synced \(last.formatted(date: .abbreviated, time: .shortened)). Progress photos aren't synced.")
            } else {
                Text("Not synced yet. Progress photos aren't synced.")
            }
        }
        if let count = cloud.largeRemoval {
            Section {
                Button("Remove \(count) items everywhere", role: .destructive) {
                    Task { await cloud.sync(allowingLargeRemoval: true) }
                }
            } footer: {
                Text("A lot was removed on this iPhone. Nothing is synced until you confirm, or restore a backup.")
            }
        }
        Section {
            if showsCode, let code = cloud.recoveryCode {
                Text(code)
                    .font(.system(.body, design: .monospaced))
                    .textSelection(.enabled)
            } else {
                Button("Show recovery code") { showsCode = true }
            }
        }
        AccountLeavingSection()
    }
}

private struct AccountLeavingSection: View {
    @Environment(CloudStore.self) private var cloud
    @State private var confirmsDeletion = false

    var body: some View {
        Section {
            Button("Sign out") { Task { await cloud.signOut() } }
            Button("Delete account", role: .destructive) { confirmsDeletion = true }
        } footer: {
            Text("Both keep the data on this iPhone.")
        }
        .confirmationDialog("Delete your account?", isPresented: $confirmsDeletion, titleVisibility: .visible) {
            Button("Delete account and synced data", role: .destructive) { Task { await cloud.deleteAccount() } }
        } message: {
            Text("This removes everything stored for your account on the server. It can't be undone.")
        }
    }
}
#endif
