import SwiftUI
import Overlo4dKit

/// One look for "nothing here yet": an icon, what's missing and how to get it.
struct EmptyStateView: View {
    let symbol: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(Theme.ink3)
                .accessibilityHidden(true)
            Text(title).font(Typo.body(16, .semibold)).foregroundStyle(Theme.ink)
            Text(message)
                .font(Typo.body(13.5))
                .foregroundStyle(Theme.ink3)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22)
        .padding(.horizontal, 16)
        .accessibilityElement(children: .combine)
    }
}
