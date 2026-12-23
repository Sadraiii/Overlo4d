import SwiftUI
import Overlo4dCore
import Overlo4dKit

/// The app's own exercise animation: an anatomical figure moving between the exercise's start and
/// end position, with the worked muscles in their role colours, glowing as the lift gets heavy. Its
/// limbs bend at the joints rather than hinge, so the body has no seams. Drawn from shapes in the
/// app, so it works offline, in light and dark mode, for every built-in exercise.
struct MotionFigureView: View {
    let move: MotionMove
    var load: MotionLoad = .none
    var primary: Set<Muscle> = []
    var secondary: Set<Muscle> = []
    var tertiary: Set<Muscle> = []
    /// false shows the end position, faded over the start one, without moving.
    var animated = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let pattern = move.pattern
        if animated && !reduceMotion {
            TimelineView(.animation(minimumInterval: 1.0 / 60)) { context in
                let phase = pattern.phase(at: context.date.timeIntervalSinceReferenceDate)
                canvas(pattern, phases: [phase])
            }
        } else {
            canvas(pattern, phases: pattern.stillPhases)
        }
    }

    private func canvas(_ pattern: MotionPattern, phases: [Double]) -> some View {
        Canvas { context, size in
            let frame = MotionFrame(pattern: pattern, load: load, roles: roles, size: size)
            frame.draw(phases: phases, in: context)
        }
        .accessibilityHidden(true)
    }

    private var roles: [Muscle: MuscleRole] {
        var result: [Muscle: MuscleRole] = [:]
        for muscle in tertiary { result[muscle] = .tertiary }
        for muscle in secondary { result[muscle] = .secondary }
        for muscle in primary { result[muscle] = .primary }
        return result
    }
}

/// A piece of the figure.
enum MotionBodyPart: Hashable, Sendable {
    case torso, head, upperArm, forearm, thigh, shin, foot
}

/// The drawing of one piece: an outline, and the muscles clipped to it. Every shape is a run of
/// points along the piece (see MotionShapes.swift), which `MotionChain` places on the skeleton.
struct MotionPartShape: Sendable {
    struct Region: Sendable {
        /// Nil for parts that aren't tracked (neck, kneecaps), drawn in a neutral tone.
        let muscle: Muscle?
        let points: [MotionPoint]
        /// A muscle head drawn over its own muscle; only its outline adds anything.
        let detail: Bool
        /// Where the light falls on the muscle, and how far its shading spreads from there.
        let light: MotionPoint
        let spread: Double
    }

    let outline: [MotionPoint]
    let regions: [Region]
    let lines: [[MotionPoint]]

    init(outline: String, regions: [(Muscle?, String, Bool)], lines: [String]) {
        self.outline = Self.points(outline)
        self.regions = regions.map { region in
            let points = Self.points(region.1)
            let xs = points.map(\.x), ys = points.map(\.y)
            let minX = xs.min() ?? 0, maxX = xs.max() ?? 0, minY = ys.min() ?? 0, maxY = ys.max() ?? 0
            return Region(
                muscle: region.0, points: points, detail: region.2,
                light: MotionPoint(minX + (maxX - minX) * 0.4, minY + (maxY - minY) * 0.3),
                spread: max(maxX - minX, maxY - minY) * 0.8
            )
        }
        self.lines = lines.map { Self.points($0) }
    }

    /// "x,y x,y …" as points.
    private static func points(_ text: String) -> [MotionPoint] {
        text.split(separator: " ").compactMap { pair in
            let parts = pair.split(separator: ",")
            guard parts.count == 2, let x = Double(parts[0]), let y = Double(parts[1]) else { return nil }
            return MotionPoint(x, y)
        }
    }
}

/// Scene-to-view mapping and the drawing itself. The scene has y up and a figure about 175 tall.
/// Not private, so scripts/motion/preview.sh can run the same drawing outside the app.
struct MotionFrame {
    let pattern: MotionPattern
    let load: MotionLoad
    let roles: [Muscle: MuscleRole]
    /// Points per scene unit.
    let scale: Double
    let originX: Double, originY: Double
    let minX: Double, minY: Double
    let left: Double, right: Double
    /// Where the soles are: a little under the ankle-to-toe line the skeleton stands on.
    let ground: Double

    // The figure's own greys: the muscle map's are too faint for a small moving figure on a card.
    private static let skin = Color(light: 0xD9DDD6, dark: 0x3A403A)
    private static let tissue = Color(light: 0xCBD0C8, dark: 0x495049)
    private static let untrained = Color(light: 0xB9BFB6, dark: 0x596159)
    /// The line round the silhouette.
    private static let edge = Color(light: 0x7F877D, dark: 0x8B948A)

    /// One body part placed on a bone of a chain. `far` fades it toward the card.
    private struct Piece {
        let shape: MotionPartShape
        let chain: MotionChain
        let bone: Int
        let far: Bool
    }

    init(pattern: MotionPattern, load: MotionLoad, roles: [Muscle: MuscleRole], size: CGSize) {
        self.pattern = pattern
        self.load = load
        self.roles = roles
        let b = pattern.bounds
        let ground = pattern.view == .front ? -8.5 : -3.2
        // The joints' bounds, plus room for the body around them and for a barbell's plates.
        let margin = load == .barbell ? 22.0 : 14.0
        let bottom = b.minY + ground - 2
        let width = max(b.maxX - b.minX, 1) + 2 * margin, height = max(b.maxY + margin - bottom, 1)
        let pad = 4.0
        let viewWidth = Double(size.width), viewHeight = Double(size.height)
        let scale = max(min((viewWidth - 2 * pad) / width, (viewHeight - 2 * pad) / height), 0.01)
        self.scale = scale
        originX = pad + ((viewWidth - 2 * pad) - width * scale) / 2
        originY = viewHeight - pad - ((viewHeight - 2 * pad) - height * scale) / 2
        minX = b.minX - margin
        minY = bottom
        left = b.minX
        right = b.maxX
        self.ground = ground
    }

    private func point(_ p: MotionPoint) -> CGPoint {
        CGPoint(x: originX + (p.x - minX) * scale, y: originY - (p.y - minY) * scale)
    }

    private func stroke(_ a: MotionPoint, _ b: MotionPoint, width: Double, _ color: Color, in context: GraphicsContext) {
        var path = Path()
        path.move(to: point(a))
        path.addLine(to: point(b))
        context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width * scale, lineCap: .round))
    }

    private func circle(_ p: MotionPoint, radius: Double) -> Path {
        let c = point(p), r = radius * scale
        return Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
    }

    private func dot(_ p: MotionPoint, radius: Double, _ color: Color, in context: GraphicsContext) {
        context.fill(circle(p, radius: radius), with: .color(color))
    }

    /// One phase draws the moving figure. Two draw the still: the first position as a ghost behind
    /// the second.
    func draw(phases: [Double], in context: GraphicsContext) {
        drawScene(in: context)
        if phases.count > 1 {
            for (index, phase) in phases.enumerated() {
                let skeleton = pattern.skeleton(at: phase)
                var layer = context
                layer.opacity = index == 0 ? 0.25 : 1
                layer.drawLayer { drawFigure(skeleton, glow: 0, in: $0) }
            }
        } else if let phase = phases.first {
            // The worked muscles glow harder toward the end position, where the lift is heaviest.
            drawFigure(pattern.skeleton(at: phase), glow: pattern.effort(at: phase), in: context)
        }
    }

    private func drawScene(in context: GraphicsContext) {
        stroke(MotionPoint(left - 40, ground), MotionPoint(right + 40, ground), width: 1.6, Theme.line2, in: context)
        for fixture in pattern.fixtures {
            switch fixture {
            case .block(let x, let y, let w, let h):
                // A block on the floor stands on the same line as the feet.
                let a = point(MotionPoint(x, y + h)), c = point(MotionPoint(x + w, y == 0 ? ground : y))
                let rect = CGRect(x: a.x, y: a.y, width: c.x - a.x, height: c.y - a.y)
                context.fill(Path(roundedRect: rect, cornerRadius: 3 * scale), with: .color(Theme.fill))
                context.stroke(Path(roundedRect: rect, cornerRadius: 3 * scale), with: .color(Theme.line2), lineWidth: 1)
            case .line(let a, let c):
                stroke(a, c, width: 4, Theme.line2, in: context)
            case .footPlate:
                break
            }
        }
    }

    /// - Parameter glow: 0…1, how hard the worked muscles are working at this point of the movement.
    private func drawFigure(_ s: MotionSkeleton, glow: Double, in context: GraphicsContext) {
        if pattern.fixtures.contains(.footPlate) {
            let dx = s.toe.x - s.ankle.x, dy = s.toe.y - s.ankle.y, n = max(hypot(dx, dy), 0.001)
            let c = MotionPoint(s.toe.x + dx / n * 3, s.toe.y + dy / n * 3)
            stroke(MotionPoint(c.x - dy / n * 15, c.y + dx / n * 15), MotionPoint(c.x + dy / n * 15, c.y - dx / n * 15), width: 5, Theme.line2, in: context)
        }
        if load == .cable, let pulley = pattern.pulley {
            stroke(pulley, s.hand, width: 1.2, Theme.ink3, in: context)
            dot(pulley, radius: 3, Theme.ink3, in: context)
            if pattern.view == .front {
                let mirrored = MotionPoint(-pulley.x, pulley.y)
                stroke(mirrored, s.farHand, width: 1.2, Theme.ink3, in: context)
                dot(mirrored, radius: 3, Theme.ink3, in: context)
            }
        }

        let side = pattern.view == .side
        if side {
            // Lying face up, the front of the body is on the other side of every piece.
            let flip = pattern.faceUp
            // The trunk and a leg are one run of bones, so the hip bends the way the knee does.
            func trunk(_ hip: MotionPoint, _ knee: MotionPoint, _ ankle: MotionPoint) -> MotionChain {
                MotionChain(
                    joints: [s.shoulder, hip, knee, ankle], lengths: [MotionBody.torso, MotionBody.thigh, MotionBody.shin],
                    bends: [MotionBody.hipBend, MotionBody.kneeBend], flipped: flip
                )
            }
            let near = trunk(s.hip, s.knee, s.ankle)
            // The far arm and leg first, faded so the near side reads clearly.
            draw(arm(s.farShoulder, s.farElbow, s.farHand, flip: flip, far: true), glow: glow, in: context)
            let farLeg = leg(trunk(s.farHip, s.farKnee, s.farAnkle), thigh: 1, s.farAnkle, s.farToe, flip: flip, far: true)
            draw(farLeg, glow: glow, in: context)
            // The plate goes behind the near side, so it never hides the face or the worked muscles.
            if load == .barbell { drawPlate(at: pattern.loadAtHip ? s.hip : s.hand, in: context) }
            let torso = [piece(.torso, near, bone: 0)].compactMap { $0 }
            let head = rigid(.head, s.head, s.shoulder, flip: flip)
            draw(head + torso + leg(near, thigh: 1, s.ankle, s.toe, flip: flip), glow: glow, in: context)
            let nearArm = arm(s.shoulder, s.elbow, s.hand, flip: flip)
            draw(nearArm, glow: glow, in: context)
            for piece in torso { showThrough(piece, over: nearArm, in: context) }
        } else {
            // Both sides face the viewer; the far side is the near side mirrored.
            let neck = MotionPoint((s.shoulder.x + s.farShoulder.x) / 2, (s.shoulder.y + s.farShoulder.y) / 2)
            let pelvis = MotionPoint((s.hip.x + s.farHip.x) / 2, (s.hip.y + s.farHip.y) / 2)
            // Discs under the hips and shoulders close the gaps where the limbs turn against the torso.
            let discs = [s.hip, s.farHip].map { circle($0, radius: 8.4) } + [s.shoulder, s.farShoulder].map { circle($0, radius: 6.5) }
            var body: [Piece] = []
            for (hip, knee, ankle, flip) in [(s.hip, s.knee, s.ankle, false), (s.farHip, s.farKnee, s.farAnkle, true)] {
                let chain = MotionChain(
                    joints: [hip, knee, ankle], lengths: [MotionBody.thigh, MotionBody.shin],
                    bends: [MotionBody.kneeBend], flipped: flip
                )
                body += leg(chain, thigh: 0, ankle, nil, flip: flip)
            }
            let torso = rigid(.torso, neck, pelvis, flip: false)
            draw(body + torso + rigid(.head, s.head, neck, flip: false), discs: discs, glow: glow, in: context)
            let arms = arm(s.shoulder, s.elbow, s.hand, flip: false) + arm(s.farShoulder, s.farElbow, s.farHand, flip: true)
            draw(arms, glow: glow, in: context)
            for piece in torso { showThrough(piece, over: arms, in: context) }
        }

        let weight = Theme.ink2
        let hands = side ? [s.hand] : [s.hand, s.farHand]
        switch load {
        case .barbell:
            if side {
                let p = pattern.loadAtHip ? s.hip : s.hand
                dot(p, radius: 3.4, weight, in: context)
                dot(p, radius: 1.3, Theme.card, in: context)
            } else {
                // Seen from the front: the bar runs through both hands, with its plates edge on.
                let length = max(s.hand.distance(to: s.farHand), 0.001)
                let ux = (s.hand.x - s.farHand.x) / length, uy = (s.hand.y - s.farHand.y) / length
                func along(_ p: MotionPoint, _ d: Double) -> MotionPoint { MotionPoint(p.x + ux * d, p.y + uy * d) }
                stroke(along(s.farHand, -18), along(s.hand, 18), width: 2.4, weight, in: context)
                for (hand, outward) in [(s.hand, 1.0), (s.farHand, -1.0)] {
                    let middle = along(hand, 15 * outward)
                    stroke(MotionPoint(middle.x + uy * 11, middle.y - ux * 11), MotionPoint(middle.x - uy * 11, middle.y + ux * 11), width: 5, weight, in: context)
                }
            }
        case .dumbbell:
            for p in hands {
                dot(p, radius: 6, weight, in: context)
                dot(p, radius: 2, Theme.ink3, in: context)
            }
        case .kettlebell:
            for p in hands { dot(MotionPoint(p.x, p.y - 7), radius: 7, weight, in: context) }
        case .cable, .none:
            break
        }
    }

    /// A barbell plate seen from the side: a ring, so what is behind it shows through.
    private func drawPlate(at p: MotionPoint, in context: GraphicsContext) {
        let plate = circle(p, radius: 19)
        context.fill(plate, with: .color(Theme.ink2.opacity(0.14)))
        context.stroke(plate, with: .color(Theme.ink2), lineWidth: 2.4 * scale)
        context.stroke(circle(p, radius: 13.5), with: .color(Theme.ink2.opacity(0.6)), lineWidth: 0.7 * scale)
    }

    /// The forearm, then the upper arm over it; the two bend into each other at the elbow.
    private func arm(_ shoulder: MotionPoint, _ elbow: MotionPoint, _ hand: MotionPoint, flip: Bool, far: Bool = false) -> [Piece] {
        let chain = MotionChain(
            joints: [shoulder, elbow, hand], lengths: [MotionBody.upperArm, MotionBody.forearm],
            bends: [MotionBody.elbowBend], flipped: flip
        )
        return [piece(.forearm, chain, bone: 1, far: far), piece(.upperArm, chain, bone: 0, far: far)].compactMap { $0 }
    }

    /// The foot, the shin and the thigh over them.
    /// - Parameters:
    ///   - thigh: Which bone of the chain the thigh is; the shin is the next.
    ///   - toe: Nil in the front view, where the foot is drawn with the shin.
    private func leg(_ chain: MotionChain, thigh: Int, _ ankle: MotionPoint, _ toe: MotionPoint?, flip: Bool, far: Bool = false) -> [Piece] {
        let foot = toe.map { rigid(.foot, ankle, $0, flip: flip, far: far) } ?? []
        return foot + [piece(.shin, chain, bone: thigh + 1, far: far), piece(.thigh, chain, bone: thigh, far: far)].compactMap { $0 }
    }

    /// A piece that doesn't bend, from joint `a` to joint `b`.
    private func rigid(_ name: MotionBodyPart, _ a: MotionPoint, _ b: MotionPoint, flip: Bool, far: Bool = false) -> [Piece] {
        let length: Double
        switch name {
        case .head: length = MotionBody.head
        case .foot: length = MotionBody.foot
        default: length = MotionBody.torso
        }
        return [piece(name, MotionChain(joints: [a, b], lengths: [length], flipped: flip), bone: 0, far: far)].compactMap { $0 }
    }

    private func piece(_ name: MotionBodyPart, _ chain: MotionChain, bone: Int, far: Bool = false) -> Piece? {
        let shapes = pattern.view == .side ? MotionShapes.side : MotionShapes.front
        return shapes[name].map { Piece(shape: $0, chain: chain, bone: bone, far: far) }
    }

    private func place(_ p: MotionPoint, on piece: Piece) -> CGPoint {
        point(piece.chain.place(bone: piece.bone, x: p.x, y: p.y))
    }

    private func path(_ points: [MotionPoint], on piece: Piece, closed: Bool = true) -> Path {
        var path = Path()
        for (index, p) in points.enumerated() {
            if index == 0 { path.move(to: place(p, on: piece)) } else { path.addLine(to: place(p, on: piece)) }
        }
        if closed { path.closeSubpath() }
        return path
    }

    private func line(_ width: Double) -> StrokeStyle {
        StrokeStyle(lineWidth: width * scale, lineCap: .round, lineJoin: .round)
    }

    /// Pieces that make up one silhouette. All their edges go down before any of them is filled, so
    /// the line runs round the whole and never across a joint.
    private func draw(_ pieces: [Piece], discs: [Path] = [], glow: Double, in context: GraphicsContext) {
        for piece in pieces {
            let color = piece.far ? Self.edge.mix(with: Theme.card, by: 0.4) : Self.edge
            context.stroke(path(piece.shape.outline, on: piece), with: .color(color), style: line(3.2))
        }
        for disc in discs { context.fill(disc, with: .color(Self.skin)) }
        for piece in pieces { fill(piece, glow: glow, in: context) }
    }

    private func fill(_ piece: Piece, glow: Double, in context: GraphicsContext) {
        let outline = path(piece.shape.outline, on: piece)
        // Skin a little beyond the piece, so that where it lies over another piece their muscles don't touch.
        context.stroke(outline, with: .color(Self.skin), style: line(1.4))
        context.fill(outline, with: .color(Self.skin))
        // Everything else is clipped to the piece, so muscles can run to its edge.
        var layer = context
        layer.clip(to: outline)
        for region in piece.shape.regions {
            var role: MuscleRole?
            if let muscle = region.muscle { role = roles[muscle] }
            let fill: Color
            if region.muscle == nil {
                fill = Self.tissue
            } else {
                fill = role?.color ?? Self.untrained
            }
            let tension = glow * Self.effort(role)
            let muscle = path(region.points, on: piece)
            if tension > 0 && !region.detail {
                // A soft glow in the muscle's own colour: wider rings are fainter.
                for width in [4.4, 3, 1.6] {
                    layer.stroke(muscle, with: .color(fill.opacity(0.13 * tension)), style: line(width))
                }
            }
            layer.fill(muscle, with: .color(fill))
            if region.muscle != nil && !region.detail {
                // Light from one side, so each muscle belly reads as rounded.
                layer.fill(muscle, with: .radialGradient(Self.shade, center: place(region.light, on: piece), startRadius: 0, endRadius: region.spread * scale))
            }
            if tension > 0 {
                layer.fill(muscle, with: .color(.white.opacity(0.12 * tension)))
            }
            layer.stroke(muscle, with: .color(Self.skin), style: line(region.detail ? 0.35 : 0.7))
        }
        for points in piece.shape.lines {
            layer.stroke(path(points, on: piece, closed: false), with: .color(Self.untrained), style: line(0.6))
        }
        // A rim of skin around the piece (half of this width falls inside the clip).
        layer.stroke(outline, with: .color(Self.skin), style: line(1.5))
        if piece.far {
            let fade = Theme.card.opacity(0.4)
            context.fill(outline, with: .color(fade))
            context.stroke(outline, with: .color(fade), style: line(1.4))
        }
    }

    /// The main muscles of the trunk, seen faintly through the arm in front of them (the chest under
    /// a bench press, the
    /// hips under hanging hands).
    private func showThrough(_ torso: Piece, over arm: [Piece], in context: GraphicsContext) {
        var cover = Path()
        for piece in arm { cover.addPath(path(piece.shape.outline, on: piece)) }
        var layer = context
        layer.clip(to: cover)
        layer.clip(to: path(torso.shape.outline, on: torso))
        layer.opacity = 0.5
        for region in torso.shape.regions where !region.detail {
            guard let muscle = region.muscle, roles[muscle] == .primary else { continue }
            layer.fill(path(region.points, on: torso), with: .color(MuscleRole.primary.color))
        }
    }

    private static func effort(_ role: MuscleRole?) -> Double {
        switch role {
        case .primary?: 1
        case .secondary?: 0.6
        case .tertiary?: 0.3
        case nil: 0
        }
    }

    private static let shade = Gradient(stops: [
        .init(color: .white.opacity(0.22), location: 0),
        .init(color: .white.opacity(0), location: 0.55),
        .init(color: .black.opacity(0.16), location: 1),
    ])
}
