import Overlo4dKit
import Overlo4dPlayer
import SwiftUI

/// Licence notices the app has to show, from Settings › About.
struct AcknowledgementsView: View {
    var body: some View {
        ScrollView {
            Text(Demo3DLibrary.notices)
                .font(Typo.body(13))
                .foregroundStyle(Theme.ink2)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .card()
                .padding(16)
        }
        .screenBackground()
        .navigationTitle("Acknowledgements")
        .navigationBarTitleDisplayMode(.inline)
    }
}
