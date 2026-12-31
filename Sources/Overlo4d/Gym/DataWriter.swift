import Foundation
import UIKit

/// Writes the app's data files and says so when a write fails, instead of losing the change quietly.
/// The atomic write leaves the previous file as it was.
@MainActor
enum DataWriter {
    private static weak var alert: UIAlertController?

    static func write(_ value: some Encodable, to url: URL, options: Data.WritingOptions = .atomic) {
        write(to: url, options: options) { try JSONEncoder().encode(value) }
    }

    /// For files with their own encoding.
    static func write(to url: URL, options: Data.WritingOptions, encoding: () throws -> Data) {
        do {
            try encoding().write(to: url, options: options)
        } catch {
            warn()
        }
    }

    /// Shown with UIKit so it also appears over sheets and the workout screen.
    private static func warn() {
        guard alert == nil,
              var top = UIApplication.shared.connectedScenes
                  .compactMap({ $0 as? UIWindowScene })
                  .flatMap(\.windows)
                  .first(where: \.isKeyWindow)?.rootViewController
        else { return }
        while let presented = top.presentedViewController { top = presented }
        let warning = UIAlertController(
            title: "Couldn't save",
            message: "Your last change isn't saved yet. Free up space on your iPhone, keep Overlo4d open and try again.",
            preferredStyle: .alert
        )
        warning.addAction(UIAlertAction(title: "OK", style: .default))
        top.present(warning, animated: true)
        alert = warning
    }
}
