import Foundation

/// Describes the pre-rendered body of the muscle view (`Resources/MuscleBody`, written by
/// scripts/muscle_body.py): where each muscle's tint mask sits, and which muscle is under a tap.
public struct MuscleBody: Decodable, Sendable {
    /// Where a mask sits on its picture, in picture pixels.
    public struct Place: Decodable, Sendable, Equatable {
        public let x, y, width, height: Int

        public init(from decoder: any Decoder) throws {
            var values = try decoder.unkeyedContainer()
            x = try values.decode(Int.self)
            y = try values.decode(Int.self)
            width = try values.decode(Int.self)
            height = try values.decode(Int.self)
        }
    }

    /// The size of every body picture, in pixels.
    public let width, height: Int
    /// Picture pixels covered by one cell of a label grid.
    public let labelCell: Int
    /// Muscle names; a label grid stores a muscle's position here plus one, and zero for none.
    public let muscles: [String]
    /// Picture name ("male-front") to the muscles seen on it.
    public let places: [String: [String: Place]]

    public static func pictureName(sex: String, back: Bool) -> String {
        "\(sex)-\(back ? "back" : "front")"
    }

    /// The muscle at a point of a picture, or the closest one within `reach` pixels, so that narrow
    /// muscles can still be tapped.
    /// - Parameter labels: The picture's label grid, one byte per cell, row by row.
    public func muscle(atX x: Double, y: Double, labels: Data, reach: Double) -> String? {
        let columns = width / labelCell, rows = height / labelCell
        guard labels.count == columns * rows else { return nil }
        let cell = Double(labelCell)
        var closest: (muscle: String, distance: Double)?
        let span = Int((reach / cell).rounded(.up))
        let column = Int((x / cell).rounded(.down)), row = Int((y / cell).rounded(.down))
        for r in (row - span)...(row + span) where r >= 0 && r < rows {
            for c in (column - span)...(column + span) where c >= 0 && c < columns {
                let index = Int(labels[labels.startIndex + r * columns + c]) - 1
                guard muscles.indices.contains(index) else { continue }
                // Zero inside the cell itself, so a direct hit always wins.
                let dx = max(Double(c) * cell - x, 0, x - Double(c + 1) * cell)
                let dy = max(Double(r) * cell - y, 0, y - Double(r + 1) * cell)
                let distance = (dx * dx + dy * dy).squareRoot()
                if distance <= reach, distance < closest?.distance ?? .infinity {
                    closest = (muscles[index], distance)
                }
            }
        }
        return closest?.muscle
    }
}
