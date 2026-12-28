import Overlo4dCore
import Overlo4dKit
import SwiftUI
import UIKit

/// The muscle view's body, rendered from the 3D demo's model (`Resources/MuscleBody`, written by
/// scripts/muscle_body.py): a grey picture per side, with a mask per muscle to tint.
@MainActor
final class MuscleBodyLibrary {
    /// Nil only if the app was built without the pictures.
    static let bundled = MuscleBodyLibrary()

    let body: MuscleBody
    private let folder: URL
    private let images = NSCache<NSString, UIImage>()

    private init?() {
        guard let folder = Bundle.main.resourceURL?.appending(path: "MuscleBody", directoryHint: .isDirectory),
              let manifest = try? Data(contentsOf: folder.appending(path: "manifest.json")),
              let body = try? JSONDecoder().decode(MuscleBody.self, from: manifest)
        else { return nil }
        self.folder = folder
        self.body = body
    }

    func image(_ name: String) -> UIImage? {
        if let cached = images.object(forKey: name as NSString) { return cached }
        guard let image = UIImage(contentsOfFile: folder.appending(path: "\(name).png").path) else { return nil }
        images.setObject(image, forKey: name as NSString)
        return image
    }

    func labels(_ picture: String) -> Data? {
        try? Data(contentsOf: folder.appending(path: "\(picture).labels"))
    }
}

extension MuscleRole {
    /// The role's colour on the rendered body. The body stays light grey in dark mode, as in the
    /// 3D demo, so weaker roles are paler in both appearances rather than closer to the card.
    var bodyColor: Color {
        switch self {
        case .primary: Theme.accent
        case .secondary: Theme.accent.mix(with: .white, by: 0.38)
        case .tertiary: Theme.accent.mix(with: .white, by: 0.62)
        }
    }
}

/// Front and back of the 3D body with the trained muscles tinted.
struct MuscleBodyFigure: View {
    let library: MuscleBodyLibrary
    /// The role of every muscle to tint.
    let roles: [Muscle: MuscleRole]
    let sex: String
    /// A muscle was tapped, or the body where there is none (nil).
    let onTap: (Muscle?) -> Void

    /// How far from a muscle, in points, a tap still picks it.
    private static let tapReach = 12.0

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            side("Front", back: false)
            side("Back", back: true)
        }
    }

    private func side(_ title: String, back: Bool) -> some View {
        let picture = MuscleBody.pictureName(sex: sex, back: back)
        let size = CGSize(width: library.body.width, height: library.body.height)
        return VStack(spacing: 6) {
            GeometryReader { proxy in
                let scale = proxy.size.width / size.width
                ZStack(alignment: .topLeading) {
                    if let base = library.image(picture) {
                        Image(uiImage: base).resizable()
                    }
                    ForEach(tints(on: picture), id: \.muscle) { tint in
                        // Multiplying keeps the muscle's shading and fibres under the colour; a
                        // light screen of the same colour stops them turning muddy.
                        layer(tint, scale: scale).blendMode(.multiply)
                        layer(tint, scale: scale).blendMode(.screen).opacity(0.12)
                    }
                }
                .compositingGroup()
                .contentShape(.rect)
                .onTapGesture { location in
                    onTap(muscle(at: location, scale: scale, picture: picture))
                }
            }
            .aspectRatio(size.width / size.height, contentMode: .fit)
            Text(title).eyebrow(10).foregroundStyle(Theme.ink3)
        }
    }

    private func layer(_ tint: Tint, scale: Double) -> some View {
        Image(uiImage: tint.mask)
            .renderingMode(.template)
            .resizable()
            .foregroundStyle(tint.color)
            .frame(width: Double(tint.place.width) * scale, height: Double(tint.place.height) * scale)
            .offset(x: Double(tint.place.x) * scale, y: Double(tint.place.y) * scale)
    }

    private struct Tint {
        let muscle: Muscle
        let mask: UIImage
        let place: MuscleBody.Place
        let color: Color
    }

    private func tints(on picture: String) -> [Tint] {
        let places = library.body.places[picture] ?? [:]
        return Muscle.allCases.compactMap { muscle in
            guard let role = roles[muscle], let place = places[muscle.rawValue],
                  let mask = library.image("\(picture)-\(muscle.rawValue)") else { return nil }
            return Tint(muscle: muscle, mask: mask, place: place, color: role.bodyColor)
        }
    }

    private func muscle(at location: CGPoint, scale: Double, picture: String) -> Muscle? {
        guard scale > 0, let labels = library.labels(picture) else { return nil }
        let name = library.body.muscle(
            atX: location.x / scale, y: location.y / scale, labels: labels, reach: Self.tapReach / scale
        )
        return name.flatMap(Muscle.init(rawValue:))
    }
}
