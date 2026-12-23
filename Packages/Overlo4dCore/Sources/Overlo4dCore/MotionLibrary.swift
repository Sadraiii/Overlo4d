import Foundation

/// The movements the figure can show, and which one each exercise uses.
public enum MotionMove: String, CaseIterable, Sendable {
    case squat, frontSquat, airSquat, wallSit, deadlift, romanianDeadlift, goodMorning
    case benchPress, inclinePress, chestPress, dumbbellFly, cableFly, pushUp, dip, benchDip
    case declinePress, inclineChestPress, pecDeck, seatedDip
    case overheadPress, seatedPress, lateralRaise, frontRaise, rearDeltFly, uprightRow, facePull, shrug
    case pullUp, pulldown, row, oneArmRow, seatedRow, straightArmPulldown, invertedRow, backExtension, chestSupportedRow
    case curl, preacherCurl, inclineCurl, concentrationCurl, pushdown, overheadExtension, skullCrusher, kickback
    case lunge, splitSquat, stepUp, legPress, legExtension, legCurl, seatedLegCurl, calfRaise, seatedCalfRaise
    case hipThrust, gluteBridge, gluteKickback, hipAdduction, hipAbduction
    case plank, sidePlank, crunch, machineCrunch, cableCrunch, sitUp, hangingLegRaise, lyingLegRaise, russianTwist
    case abWheel, deadBug, woodchop, pallofPress
    case run, walk, cycle, rowErg, elliptical, stairClimb, jumpRope, burpee, mountainClimber
    case kettlebellSwing, powerClean, thruster, farmersWalk

    public var pattern: MotionPattern { MotionLibrary.pattern(self) }
}

public enum MotionLibrary {
    typealias P = MotionPose
    typealias Pt = MotionPoint

    // Poses reused across moves.
    static let stand = P()
    static let rack = P(upperArm: 210, forearm: 20)            // bar on the upper back
    static let frontRack = P(upperArm: 115, forearm: 330)      // bar on the front of the shoulders
    static let overhead = P(upperArm: 0, forearm: 0, shrug: 0.6)
    // Gripping a bar on the floor: bar over the midfoot, shoulders just ahead of it, hips above the knees.
    static let floorPull = P(torso: 65, upperArm: 189, forearm: 189, thigh: 122, shin: 190)
    // Bar on the front of the shoulders, ready to press, leaning back a little to clear the face.
    static let pressRack = P(torso: 350, upperArm: 158, forearm: 8, thigh: 177, shin: 182)

    // A flat bench under someone lying with the hip at (0, 46), head to the right.
    static let flatBench = MotionFixture.block(x: -18, y: 0, width: 90, height: 38)
    static let seat = MotionFixture.block(x: -16, y: 0, width: 30, height: 40)
    // Burpee positions.
    static let burpeeCrouch = P(torso: 58, upperArm: 172, forearm: 170, thigh: 78, shin: 218)
    static let burpeeHop = P(torso: 94, upperArm: 176, forearm: 174, thigh: 154, shin: 274, foot: 150, shift: -46)
    static let burpeePlank = P(torso: 68, upperArm: 180, forearm: 180, thigh: 248, shin: 248, foot: 165, shift: -89)

    static func pattern(_ move: MotionMove) -> MotionPattern {
        switch move {
        // MARK: Legs
        case .squat:
            MotionPattern(start: P(torso: 5, upperArm: 210, forearm: 20),
                          end: P(torso: 42, upperArm: 225, forearm: 30, thigh: 86, shin: 207))
        case .frontSquat:
            // Elbows high so the bar sits on the front of the shoulders, over the midfoot.
            MotionPattern(start: P(torso: 356, upperArm: 100, forearm: 305),
                          end: P(torso: 18, upperArm: 105, forearm: 312, thigh: 87, shin: 211))
        case .airSquat:
            MotionPattern(start: stand, end: P(torso: 38, upperArm: 95, forearm: 92, thigh: 87, shin: 207))
        case .wallSit:
            MotionPattern(start: P(torso: 0, upperArm: 180, forearm: 175, thigh: 92, shin: 180),
                          end: P(torso: 2, upperArm: 180, forearm: 172, thigh: 93, shin: 180),
                          fixtures: [.line(Pt(-54, 0), Pt(-54, 150))], duration: 3.2)
        case .deadlift:
            // The bar starts by the shins and travels straight up, ending in front of the thighs.
            MotionPattern(start: P(torso: 68, upperArm: 189, forearm: 189, thigh: 115, shin: 190),
                          end: P(upperArm: 172, forearm: 172), straightHands: true)
        case .romanianDeadlift:
            MotionPattern(start: P(upperArm: 174, forearm: 174),
                          end: P(torso: 76, upperArm: 203, forearm: 203, thigh: 155, shin: 180), straightHands: true)
        case .goodMorning:
            // Hips travel back behind the heels so the bar stays close to over the feet.
            MotionPattern(start: rack, end: P(torso: 76, upperArm: 286, forearm: 96, thigh: 149, shin: 172))
        case .lunge:
            // Split stance: both feet stay planted and the hips drop straight down.
            MotionPattern(start: P(thigh: 140, shin: 165, farThigh: 199, farShin: 227),
                          end: P(torso: 4, thigh: 99, shin: 186, farThigh: 184, farShin: 270))
        case .splitSquat:
            // The rear foot rests on the bench throughout.
            MotionPattern(start: P(torso: 4, thigh: 155, shin: 177, farThigh: 195, farShin: 282),
                          end: P(torso: 12, thigh: 100, shin: 189, farThigh: 207, farShin: 336),
                          fixtures: [.block(x: -93, y: 0, width: 28, height: 40)])
        case .stepUp:
            MotionPattern(anchor: .hip(Pt(0, 86)),
                          start: P(torso: 15, thigh: 125, shin: 218, farThigh: 178, farShin: 194),
                          end: P(torso: 2, thigh: 173, shin: 173, farThigh: 160, farShin: 220, lift: 26.6),
                          fixtures: [.block(x: 3, y: 0, width: 55, height: 26)])
        case .legPress:
            // The feet push the sled along a straight line up and away; the back rests on the pad.
            MotionPattern(anchor: .hip(Pt(0, 40)),
                          start: P(torso: 300, upperArm: 150, forearm: 100, thigh: 5, shin: 112, foot: 30),
                          end: P(torso: 300, upperArm: 150, forearm: 100, thigh: 36, shin: 70, foot: 30),
                          fixtures: [.block(x: -18, y: 0, width: 32, height: 31), .line(Pt(-8, 30), Pt(-58, 59)), .footPlate])
        case .legExtension:
            MotionPattern(anchor: .hip(Pt(0, 48)),
                          start: P(torso: 352, upperArm: 190, forearm: 140, thigh: 90, shin: 185, foot: 95),
                          end: P(torso: 350, upperArm: 190, forearm: 140, thigh: 90, shin: 96, foot: 12),
                          fixtures: [.block(x: -14, y: 0, width: 50, height: 44), .line(Pt(-14, 44), Pt(-22, 110))])
        case .legCurl:
            MotionPattern(anchor: .hip(Pt(0, 46)),
                          start: P(torso: 90, upperArm: 110, forearm: 150, thigh: 270, shin: 268, foot: 180),
                          end: P(torso: 90, upperArm: 110, forearm: 150, thigh: 270, shin: 30, foot: 300),
                          fixtures: [.block(x: -38, y: 0, width: 96, height: 40)])
        case .seatedLegCurl:
            // A pad over the thighs holds them down while the heels pull back under the seat.
            MotionPattern(anchor: .hip(Pt(0, 48)),
                          start: P(torso: 350, upperArm: 160, forearm: 120, thigh: 90, shin: 105, foot: 15),
                          end: P(torso: 350, upperArm: 160, forearm: 120, thigh: 90, shin: 205, foot: 115),
                          fixtures: [.block(x: -14, y: 0, width: 50, height: 44), .line(Pt(-14, 44), Pt(-22, 110)),
                                     .line(Pt(24, 59), Pt(40, 58))])
        case .calfRaise:
            MotionPattern(start: P(upperArm: 180, foot: 91), end: P(upperArm: 180, foot: 134), duration: 1.8)
        case .seatedCalfRaise:
            // Hips stay on the seat and toes on the step; the knees rise as the heels lift.
            MotionPattern(anchor: .hip(Pt(0, 48)),
                          start: P(torso: 5, upperArm: 150, forearm: 100, thigh: 93, shin: 180, foot: 82),
                          end: P(torso: 5, upperArm: 150, forearm: 100, thigh: 81, shin: 176, foot: 128),
                          fixtures: [.block(x: -18, y: 0, width: 36, height: 44), .block(x: 49, y: 0, width: 18, height: 4)],
                          duration: 1.8)

        // MARK: Hips
        case .hipThrust:
            // Upper back on the bench, which the body pivots on: hips from just off the floor up to a
            // straight line from shoulders to knees, with the shins upright at the top. The hands
            // hold the bar at the hips, elbows bending as the hips rise.
            MotionPattern(start: P(torso: 59, upperArm: 219, forearm: 253, thigh: 304, shin: 201, foot: 270, elbowOut: 0.25),
                          end: P(torso: 91, upperArm: 251, forearm: 286, thigh: 271, shin: 180, foot: 270, elbowOut: 0.25),
                          fixtures: [.block(x: 80, y: 0, width: 36, height: 30)], loadAtHip: true, faceUp: true, straightHands: true)
        case .gluteBridge:
            // Arms rest on the floor beside the body, elbows soft.
            MotionPattern(start: P(torso: 92, upperArm: 249, forearm: 268, thigh: 300, shin: 200, foot: 270),
                          end: P(torso: 108, upperArm: 249, forearm: 268, thigh: 282, shin: 185, foot: 270), faceUp: true)
        case .gluteKickback:
            // The far leg stands still (hip anchored) while the near leg drives back; hands on the frame.
            MotionPattern(anchor: .hip(Pt(0, 82)),
                          start: P(torso: 28, upperArm: 120, forearm: 95, thigh: 178, shin: 190, farThigh: 180, farShin: 180),
                          end: P(torso: 28, upperArm: 120, forearm: 95, thigh: 226, shin: 236, farThigh: 180, farShin: 180),
                          fixtures: [.line(Pt(82, 0), Pt(82, 118))])
        case .hipAdduction:
            MotionPattern(view: .front, anchor: .hip(Pt(7, 80)),
                          start: P(upperArm: 170, forearm: 170, thigh: 140, shin: 176),
                          end: P(upperArm: 170, forearm: 170, thigh: 175, shin: 180),
                          fixtures: [.block(x: -22, y: 80, width: 44, height: 58), .block(x: -28, y: 0, width: 56, height: 76)])
        case .hipAbduction:
            MotionPattern(view: .front, anchor: .hip(Pt(7, 80)),
                          start: P(upperArm: 170, forearm: 170, thigh: 175, shin: 180),
                          end: P(upperArm: 170, forearm: 170, thigh: 140, shin: 176),
                          fixtures: [.block(x: -22, y: 80, width: 44, height: 58), .block(x: -28, y: 0, width: 56, height: 76)])

        // MARK: Chest
        case .benchPress:
            MotionPattern(anchor: .hip(Pt(0, 52)),
                          start: P(torso: 90, upperArm: 0, forearm: 0, thigh: 255, shin: 180, foot: 270),
                          end: P(torso: 90, upperArm: 218, forearm: 0, thigh: 255, shin: 180, foot: 270, elbowOut: 0.42),
                          fixtures: [flatBench], faceUp: true, straightHands: true)
        case .inclinePress:
            // Bar from over the shoulders down to the upper chest, on a bench set to about 35 degrees.
            MotionPattern(anchor: .hip(Pt(0, 52)),
                          start: P(torso: 55, upperArm: 0, forearm: 0, thigh: 255, shin: 180, foot: 270),
                          end: P(torso: 55, upperArm: 212, forearm: 0, thigh: 255, shin: 180, foot: 270, elbowOut: 0.25),
                          fixtures: [.block(x: -16, y: 0, width: 32, height: 40), .line(Pt(8, 41), Pt(55, 74)),
                                     .line(Pt(40, 62), Pt(40, 0))], faceUp: true, straightHands: true)
        case .declinePress:
            // Head lower than the hips, shins hooked behind the pad, bar to the lower chest.
            MotionPattern(anchor: .hip(Pt(0, 62)),
                          start: P(torso: 104, upperArm: 0, forearm: 0, thigh: 290, shin: 200, foot: 250),
                          end: P(torso: 104, upperArm: 224, forearm: 0, thigh: 290, shin: 200, foot: 250, elbowOut: 0.42),
                          fixtures: [.line(Pt(-6, 51), Pt(70, 32)), .line(Pt(8, 47), Pt(8, 0)), .line(Pt(56, 35), Pt(56, 0)),
                                     .block(x: -50, y: 42, width: 10, height: 10), .line(Pt(-45, 42), Pt(-45, 0))],
                          faceUp: true, straightHands: true)
        case .chestPress:
            // The handles go straight out from the middle of the chest.
            MotionPattern(anchor: .hip(Pt(0, 48)),
                          start: P(torso: 0, upperArm: 250, forearm: 104, thigh: 90, shin: 180, elbowOut: 0.4),
                          end: P(torso: 0, upperArm: 115, forearm: 82, thigh: 90, shin: 180),
                          fixtures: [.block(x: -14, y: 0, width: 36, height: 44), .line(Pt(-14, 44), Pt(-16, 112))],
                          straightHands: true)
        case .inclineChestPress:
            // Leaning back a little and pressing up and away from the upper chest.
            MotionPattern(anchor: .hip(Pt(0, 48)),
                          start: P(torso: 345, upperArm: 235, forearm: 80, thigh: 90, shin: 180, elbowOut: 0.45),
                          end: P(torso: 345, upperArm: 75, forearm: 40, thigh: 90, shin: 180),
                          fixtures: [.block(x: -14, y: 0, width: 36, height: 44), .line(Pt(-11, 44), Pt(-27, 106))],
                          straightHands: true)
        case .dumbbellFly:
            // Seen from the side the arms open toward the viewer: the hands come almost straight down
            // to chest height instead of travelling toward the hips as in a press.
            MotionPattern(anchor: .hip(Pt(0, 52)),
                          start: P(torso: 90, upperArm: 0, forearm: 0, thigh: 255, shin: 180, foot: 270),
                          end: P(torso: 90, upperArm: 210, forearm: 355, thigh: 255, shin: 180, foot: 270, elbowOut: 0.65),
                          fixtures: [flatBench], faceUp: true, straightHands: true)
        case .cableFly:
            // Arms wide and slightly bent, hugging down and in until the hands meet.
            MotionPattern(view: .front, start: P(upperArm: 100, forearm: 88), end: P(upperArm: 166, forearm: 224),
                          pulley: Pt(78, 175))
        case .pecDeck:
            // Seated, forearms upright on the pads, squeezed together in front of the chest.
            MotionPattern(view: .front, anchor: .hip(Pt(7, 48)),
                          start: P(upperArm: 92, forearm: 2, thigh: 165, shin: 178),
                          end: P(upperArm: 162, forearm: 326, thigh: 165, shin: 178),
                          fixtures: [.block(x: -18, y: 44, width: 36, height: 66), .block(x: -28, y: 0, width: 56, height: 44)])
        case .pushUp:
            // The hands stay planted under the shoulders while the straight body lowers to them.
            MotionPattern(anchor: .floor(hands: true),
                          start: P(torso: 68, upperArm: 180, forearm: 180, thigh: 248, shin: 248, foot: 150),
                          end: P(torso: 84.5, upperArm: 286, forearm: 164, thigh: 264.5, shin: 264.5, foot: 160, elbowOut: 0.4),
                          straightHands: true)
        case .dip:
            // Down until the upper arms are about level, leaning forward to work the chest.
            MotionPattern(anchor: .hands(Pt(0, 112)),
                          start: P(torso: 5, upperArm: 180, forearm: 180, thigh: 185, shin: 240),
                          end: P(torso: 30, upperArm: 280, forearm: 170, thigh: 182, shin: 245, elbowOut: 0.1),
                          fixtures: [.line(Pt(-15, 112), Pt(15, 112)), .line(Pt(-8, 112), Pt(-8, 0))], straightHands: true)
        case .seatedDip:
            // Sitting upright, pushing the handles beside the body down until the arms are straight.
            MotionPattern(anchor: .hip(Pt(0, 48)),
                          start: P(torso: 4, upperArm: 235, forearm: 130, thigh: 90, shin: 180),
                          end: P(torso: 4, upperArm: 179, forearm: 175, thigh: 90, shin: 180),
                          fixtures: [.block(x: -14, y: 0, width: 36, height: 44), .line(Pt(-14, 44), Pt(-12, 108))],
                          straightHands: true)
        case .benchDip:
            // Hands on the bench edge, hips just in front of it, heels staying on the floor.
            MotionPattern(anchor: .hands(Pt(0, 44)),
                          start: P(torso: 0, upperArm: 190, forearm: 190, thigh: 120, shin: 135, foot: 40),
                          end: P(torso: 0, upperArm: 270, forearm: 165, thigh: 69, shin: 149, foot: 40, elbowOut: 0.25),
                          fixtures: [.block(x: -41, y: 0, width: 44, height: 40)], straightHands: true)

        // MARK: Shoulders
        case .overheadPress:
            // A slight lean back takes the face out of the bar's way; at the top the head comes
            // through, with the bar over the shoulders.
            MotionPattern(start: pressRack, end: overhead, straightHands: true)
        case .seatedPress:
            // Leaning on a backrest a little behind upright, so the bar goes up in front of the face.
            MotionPattern(anchor: .hip(Pt(0, 48)),
                          start: P(torso: 346, upperArm: 156, forearm: 0, thigh: 90, shin: 180),
                          end: P(torso: 346, upperArm: 6, forearm: 6, thigh: 90, shin: 180, shrug: 0.6),
                          fixtures: [.block(x: -14, y: 0, width: 36, height: 44), .line(Pt(-12, 44), Pt(-29, 112))], straightHands: true)
        case .lateralRaise:
            MotionPattern(view: .front, start: P(upperArm: 173, forearm: 176), end: P(upperArm: 94, forearm: 99),
                          pulley: Pt(-30, 5))
        case .frontRaise:
            MotionPattern(start: P(upperArm: 171, forearm: 167), end: P(upperArm: 93, forearm: 87))
        case .rearDeltFly:
            // The hands start together in front of the body and open out wide.
            MotionPattern(view: .front, start: P(upperArm: 188, forearm: 200), end: P(upperArm: 92, forearm: 88),
                          pulley: Pt(-70, 150))
        case .uprightRow:
            // Seen from the front: the elbows lead out and up, higher than the hands.
            MotionPattern(view: .front, start: P(upperArm: 180, forearm: 188),
                          end: P(upperArm: 74, forearm: 232, shrug: 0.8))
        case .facePull:
            // The elbows stay at shoulder height and open out to the sides. Seen side on, that is the
            // upper arm shortening to nothing and coming out behind (`elbowOut` past 1).
            MotionPattern(start: P(upperArm: 90, forearm: 88), end: P(upperArm: 90, forearm: 48, elbowOut: 1.5),
                          pulley: Pt(110, 148))
        case .shrug:
            // From the front, where the shoulders can be seen rising toward the ears.
            MotionPattern(view: .front, start: P(upperArm: 176, forearm: 178),
                          end: P(upperArm: 176, forearm: 178, shrug: 2.2), duration: 1.8)

        // MARK: Back
        case .pullUp:
            // The body leans back a little so the head passes behind the bar and the chin clears it.
            MotionPattern(anchor: .hands(Pt(0, 200)),
                          start: P(upperArm: 0, forearm: 0, thigh: 184, shin: 208),
                          end: P(torso: 345, upperArm: 177, forearm: 21, thigh: 180, shin: 215, elbowOut: 0.2),
                          fixtures: [.line(Pt(-30, 200), Pt(30, 200))], straightHands: true)
        case .pulldown:
            // Elbows drive down and out; the bar stops at the top of the chest. Pad over the thighs.
            MotionPattern(anchor: .hip(Pt(0, 48)),
                          start: P(torso: 355, upperArm: 8, forearm: 5, thigh: 90, shin: 180, elbowOut: 0.2),
                          end: P(torso: 345, upperArm: 185, forearm: 35, thigh: 90, shin: 180, elbowOut: 0.35),
                          fixtures: [.block(x: -14, y: 0, width: 36, height: 44), .block(x: 22, y: 56, width: 20, height: 8)],
                          pulley: Pt(14, 200), straightHands: true)
        case .straightArmPulldown:
            MotionPattern(start: P(torso: 25, upperArm: 55, forearm: 47, thigh: 175, shin: 182),
                          end: P(torso: 25, upperArm: 193, forearm: 180, thigh: 175, shin: 182), pulley: Pt(95, 190))
        case .chestSupportedRow:
            // Chest on an incline bench, feet back on the floor, so only the arms move.
            MotionPattern(start: P(torso: 52, upperArm: 180, forearm: 180, thigh: 205, shin: 215),
                          end: P(torso: 52, upperArm: 285, forearm: 185, thigh: 205, shin: 215, elbowOut: 0.35),
                          fixtures: [.line(Pt(52, 68), Pt(84, 93)), .line(Pt(68, 80), Pt(68, 0))], straightHands: true)
        case .row:
            // Bar from straight arms to the lower ribs, elbows going back past the torso.
            MotionPattern(start: P(torso: 70, upperArm: 180, forearm: 180, thigh: 150, shin: 186),
                          end: P(torso: 70, upperArm: 293, forearm: 188, thigh: 150, shin: 186, elbowOut: 0.35), straightHands: true)
        case .oneArmRow:
            // Far knee and hand on the bench, near foot on the floor, dumbbell pulled to the hip.
            MotionPattern(anchor: .hip(Pt(0, 81)),
                          start: P(torso: 70, upperArm: 180, forearm: 180, thigh: 172, shin: 186, farUpperArm: 180, farForearm: 180, farThigh: 162, farShin: 270),
                          end: P(torso: 70, upperArm: 285, forearm: 178, thigh: 172, shin: 186, farUpperArm: 180, farForearm: 180, farThigh: 162, farShin: 270, elbowOut: 0.1),
                          fixtures: [.block(x: -36, y: 0, width: 108, height: 34)], straightHands: true)
        case .seatedRow:
            MotionPattern(anchor: .hip(Pt(0, 22)),
                          start: P(torso: 18, upperArm: 112, forearm: 108, thigh: 70, shin: 120, foot: 15),
                          end: P(torso: 355, upperArm: 215, forearm: 95, thigh: 70, shin: 120, foot: 15),
                          fixtures: [.block(x: -26, y: 0, width: 40, height: 18), .block(x: 82, y: 0, width: 8, height: 34)],
                          pulley: Pt(115, 36), straightHands: true)
        case .invertedRow:
            // A straight body pivoting on the heels, pulled from long arms until the chest meets the bar.
            MotionPattern(anchor: .hands(Pt(0, 90)),
                          start: P(torso: 283, upperArm: 22, forearm: 22, thigh: 103, shin: 103, foot: 20),
                          end: P(torso: 301, upperArm: 124, forearm: 337, thigh: 121, shin: 121, foot: 35, elbowOut: 0.3),
                          fixtures: [.line(Pt(-10, 90), Pt(10, 90)), .line(Pt(0, 90), Pt(0, 0))], straightHands: true)
        case .backExtension:
            // 45° bench: hips on the pad, heels against the plate, torso from hanging to in line with the legs.
            MotionPattern(anchor: .hip(Pt(0, 70)),
                          start: P(torso: 150, upperArm: 310, forearm: 160, thigh: 225, shin: 225, foot: 135),
                          end: P(torso: 45, upperArm: 205, forearm: 55, thigh: 225, shin: 225, foot: 135),
                          fixtures: [.line(Pt(-4, 50), Pt(9, 63)), .line(Pt(2, 56), Pt(2, 0)), .line(Pt(-71, 18), Pt(-53, 0)),
                                     .line(Pt(-62, 9), Pt(2, 9))])

        // MARK: Arms
        case .curl:
            // Elbows stay at the sides; the hands start just in front of the thighs.
            MotionPattern(start: P(upperArm: 176, forearm: 168), end: P(upperArm: 176, forearm: 28),
                          pulley: Pt(30, 6), duration: 2.2)
        case .preacherCurl:
            // The upper arms lie on the slanted pad (two lines, for thickness) from armpit to elbow.
            MotionPattern(anchor: .hip(Pt(0, 48)),
                          start: P(torso: 15, upperArm: 135, forearm: 132, thigh: 101, shin: 180),
                          end: P(torso: 15, upperArm: 135, forearm: 12, thigh: 101, shin: 180),
                          fixtures: [.block(x: -16, y: 0, width: 32, height: 40), .line(Pt(30, 62), Pt(34, 0)),
                                     .line(Pt(9, 87), Pt(41, 55)), .line(Pt(7, 84), Pt(38, 53))], duration: 2.2)
        case .inclineCurl:
            // Arms hang straight down behind the body; the backrest reaches up to the head.
            MotionPattern(anchor: .hip(Pt(0, 46)),
                          start: P(torso: 330, upperArm: 182, forearm: 178, thigh: 98, shin: 180),
                          end: P(torso: 330, upperArm: 182, forearm: 30, thigh: 98, shin: 180),
                          fixtures: [.block(x: -16, y: 0, width: 36, height: 39),
                                     .line(Pt(-11, 37), Pt(-48, 101)), .line(Pt(-14, 35), Pt(-51, 99))], duration: 2.2)
        case .concentrationCurl:
            // Leaning in with the elbow braced on the thigh, the other hand resting on the far knee.
            MotionPattern(anchor: .hip(Pt(0, 46)),
                          start: P(torso: 45, upperArm: 172, forearm: 168, thigh: 98, shin: 180,
                                   farUpperArm: 195, farForearm: 128),
                          end: P(torso: 45, upperArm: 172, forearm: 40, thigh: 98, shin: 180,
                                 farUpperArm: 195, farForearm: 128),
                          fixtures: [.block(x: -18, y: 0, width: 36, height: 39)], duration: 2.2)
        case .pushdown:
            MotionPattern(start: P(torso: 8, upperArm: 178, forearm: 68), end: P(torso: 8, upperArm: 178, forearm: 168),
                          pulley: Pt(34, 195), duration: 2.0)
        case .overheadExtension:
            // Elbows stay by the ears; the hands drop behind the head, not through it.
            MotionPattern(start: P(torso: 5, upperArm: 5, forearm: 228), end: P(torso: 5, upperArm: 5, forearm: 5),
                          pulley: Pt(-40, 10), duration: 2.2)
        case .skullCrusher:
            // Upper arms tipped back a little, so the weight comes down just past the top of the head.
            MotionPattern(anchor: .hip(Pt(0, 52)),
                          start: P(torso: 90, upperArm: 18, forearm: 16, thigh: 255, shin: 180, foot: 270),
                          end: P(torso: 90, upperArm: 18, forearm: 124, thigh: 255, shin: 180, foot: 270),
                          fixtures: [flatBench], duration: 2.2, faceUp: true)
        case .kickback:
            // Upper arm level with the back, only the elbow moves; the free hand braces on the thigh.
            MotionPattern(start: P(torso: 70, upperArm: 258, forearm: 174, thigh: 165, shin: 190,
                                   farUpperArm: 228, farForearm: 222),
                          end: P(torso: 70, upperArm: 258, forearm: 260, thigh: 165, shin: 190,
                                 farUpperArm: 228, farForearm: 222), duration: 2.0)

        // MARK: Core
        case .plank:
            // Lifted a touch off the anchor so the forearms and toes rest on the floor, not in it.
            MotionPattern(anchor: .floor(hands: true),
                          start: P(torso: 80, upperArm: 180, forearm: 90, thigh: 260, shin: 260, foot: 170, lift: 3),
                          end: P(torso: 81, upperArm: 182, forearm: 90, thigh: 261, shin: 261, foot: 170, lift: 3), duration: 3.2)
        case .sidePlank:
            // On one forearm with the other arm to the ceiling; the hips dip and come up into one line.
            MotionPattern(anchor: .floor(hands: true),
                          start: P(torso: 70, upperArm: 0, forearm: 0, thigh: 263, shin: 263, foot: 180, farUpperArm: 180, farForearm: 90, lift: 3),
                          end: P(torso: 77, upperArm: 0, forearm: 0, thigh: 257, shin: 257, foot: 180, farUpperArm: 180, farForearm: 90, lift: 3), duration: 3.2)
        case .crunch:
            // Hands behind the head, elbows toward the knees; only the upper body comes up.
            MotionPattern(anchor: .hip(Pt(0, 13)),
                          start: P(torso: 90, upperArm: 344, forearm: 116, thigh: 316, shin: 170, foot: 270, elbowOut: 0.25),
                          end: P(torso: 62, upperArm: 316, forearm: 88, thigh: 316, shin: 170, foot: 270, elbowOut: 0.25), duration: 2.0, faceUp: true)
        case .sitUp:
            MotionPattern(anchor: .hip(Pt(0, 14)),
                          start: P(torso: 90, upperArm: 344, forearm: 116, thigh: 316, shin: 170, foot: 270, elbowOut: 0.25),
                          end: P(torso: 8, upperArm: 262, forearm: 34, thigh: 316, shin: 170, foot: 270, elbowOut: 0.25), faceUp: true)
        case .machineCrunch:
            MotionPattern(anchor: .hip(Pt(0, 48)),
                          start: P(torso: 355, upperArm: 100, forearm: 340, thigh: 90, shin: 180),
                          end: P(torso: 45, upperArm: 150, forearm: 30, thigh: 90, shin: 180),
                          fixtures: [.block(x: -14, y: 0, width: 36, height: 44), .line(Pt(-13, 44), Pt(-17, 108))])
        case .cableCrunch:
            // Kneeling under the pulley, rope held by the head: the hips stay put and the spine curls
            // until the elbows reach the thighs.
            MotionPattern(anchor: .hip(Pt(0, 48)),
                          start: P(torso: 20, upperArm: 125, forearm: 330, thigh: 180, shin: 270, foot: 270),
                          end: P(torso: 95, upperArm: 214, forearm: 62, thigh: 180, shin: 270, foot: 270),
                          pulley: Pt(40, 200))
        case .hangingLegRaise:
            MotionPattern(anchor: .hands(Pt(0, 200)),
                          start: P(upperArm: 0, forearm: 0, thigh: 180, shin: 180),
                          end: P(torso: 345, upperArm: 0, forearm: 0, thigh: 88, shin: 92),
                          fixtures: [.line(Pt(-30, 200), Pt(30, 200))])
        case .lyingLegRaise:
            MotionPattern(anchor: .hip(Pt(0, 13)),
                          start: P(torso: 90, upperArm: 270, forearm: 270, thigh: 268, shin: 268, foot: 270),
                          end: P(torso: 90, upperArm: 270, forearm: 270, thigh: 358, shin: 358, foot: 270), faceUp: true)
        case .russianTwist:
            // Leaning back, the clasped hands sweep from in front of the knees to the floor by the hip.
            MotionPattern(anchor: .hip(Pt(0, 14)),
                          start: P(torso: 335, upperArm: 135, forearm: 80, thigh: 55, shin: 122, foot: 90),
                          end: P(torso: 325, upperArm: 200, forearm: 125, thigh: 55, shin: 122, foot: 90), duration: 1.6)
        case .abWheel:
            // Kneeling, with the wheel on the floor the whole way out and back.
            MotionPattern(anchor: .floor(),
                          start: P(torso: 73, upperArm: 166, forearm: 166, thigh: 180, shin: 270, foot: 270, lift: 5),
                          end: P(torso: 96, upperArm: 110, forearm: 110, thigh: 235, shin: 270, foot: 270, lift: 5))
        case .deadBug:
            // Opposite arm and leg reach out (the near arm, the far leg) while the other two stay up.
            MotionPattern(anchor: .hip(Pt(0, 13)),
                          start: P(torso: 90, upperArm: 0, forearm: 0, thigh: 0, shin: 270, foot: 0),
                          end: P(torso: 90, upperArm: 80, forearm: 82, thigh: 0, shin: 270, foot: 0, farUpperArm: 0, farForearm: 0, farThigh: 275, farShin: 275), faceUp: true)
        case .woodchop:
            // Long arms from high by the pulley down past the knee, sitting into it.
            MotionPattern(start: P(torso: 355, upperArm: 35, forearm: 35), end: P(torso: 35, upperArm: 172, forearm: 165, thigh: 140, shin: 200),
                          pulley: Pt(60, 190))
        case .pallofPress:
            // The cable comes from the side, so from here it sits just behind the chest: the hands press
            // straight out from the breastbone and back.
            MotionPattern(start: P(upperArm: 205, forearm: 62, thigh: 170, shin: 188), end: P(upperArm: 98, forearm: 90, thigh: 170, shin: 188),
                          pulley: Pt(-32, 114), duration: 2.4, straightHands: true)

        // MARK: Cardio and full body
        case .run:
            MotionPattern(anchor: .treadmill, start: runStride[0], end: runStride[0], duration: 0.75,
                          via: cycle(runStride), cyclic: true)
        case .walk:
            MotionPattern(anchor: .treadmill, start: walkStride[0], end: walkStride[0], duration: 1.15,
                          via: cycle(walkStride), cyclic: true)
        case .farmersWalk:
            // The same steps with the weights hanging still.
            MotionPattern(anchor: .treadmill, start: carryStride[0], end: carryStride[0], duration: 1.2,
                          via: cycle(carryStride), cyclic: true)
        case .cycle:
            MotionPattern(anchor: .hip(Pt(0, 86)),
                          start: P(torso: 50, upperArm: 140, forearm: 105, foot: 105),
                          end: P(torso: 50, upperArm: 140, forearm: 105, foot: 105),
                          fixtures: ring(Pt(62, 27), 24) + ring(Pt(15, 26), 7) + [
                              .line(Pt(-13, 77), Pt(3, 77)), .line(Pt(-5, 77), Pt(15, 26)), .line(Pt(15, 26), Pt(62, 27)),
                              .line(Pt(62, 27), Pt(80, 82)), .line(Pt(74, 82), Pt(88, 82)),
                              .line(Pt(15, 26), Pt(2, 0)), .line(Pt(-10, 0), Pt(86, 0))],
                          duration: 1.0, cyclic: true,
                          orbit: MotionOrbit(center: Pt(15, 26), radiusX: 16, radiusY: 16))
        case .rowErg:
            // Legs first, then the back swings open, then the arms; the way back is the reverse.
            MotionPattern(anchor: .feet(Pt(45, 20)),
                          start: P(torso: 28, upperArm: 100, forearm: 92, thigh: 40, shin: 165, foot: 40),
                          end: P(torso: 340, upperArm: 215, forearm: 100, thigh: 84, shin: 97, foot: 40),
                          fixtures: [.line(Pt(-56, 9), Pt(58, 9)), .line(Pt(54, 12), Pt(48, 34)), .line(Pt(58, 9), Pt(84, 32))],
                          duration: 2.6,
                          via: [MotionKeyframe(0.45, P(torso: 22, upperArm: 100, forearm: 92, thigh: 80, shin: 104, foot: 40)),
                                MotionKeyframe(0.72, P(torso: 345, upperArm: 120, forearm: 100, thigh: 84, shin: 97, foot: 40))])
        case .elliptical:
            // The arm goes forward with the far foot.
            MotionPattern(anchor: .hip(Pt(0, 92)),
                          start: P(torso: 5, upperArm: 160, forearm: 75, farUpperArm: 160, farForearm: 75),
                          end: P(torso: 5, upperArm: 160, forearm: 75, farUpperArm: 160, farForearm: 75),
                          fixtures: ring(Pt(52, 24), 17) + [.line(Pt(-30, 0), Pt(66, 0)), .line(Pt(52, 24), Pt(46, 118))],
                          duration: 1.4,
                          via: [MotionKeyframe(0.25, P(torso: 5, upperArm: 196, forearm: 72, farUpperArm: 124, farForearm: 80)),
                                MotionKeyframe(0.75, P(torso: 5, upperArm: 124, forearm: 80, farUpperArm: 196, farForearm: 72))],
                          cyclic: true, orbit: MotionOrbit(center: Pt(2, 20), radiusX: 20, radiusY: 8))
        case .stairClimb:
            MotionPattern(anchor: .hip(Pt(0, 92)),
                          start: P(torso: 12, upperArm: 160, forearm: 100, foot: 95),
                          end: P(torso: 12, upperArm: 160, forearm: 100, foot: 95),
                          fixtures: [.line(Pt(44, 105), Pt(56, 105)), .line(Pt(50, 105), Pt(50, 0)), .line(Pt(-20, 0), Pt(52, 0))],
                          duration: 1.3, cyclic: true,
                          orbit: MotionOrbit(center: Pt(7, 24), radiusX: 7, radiusY: 15))
        case .jumpRope:
            MotionPattern(start: P(upperArm: 195, forearm: 120, thigh: 168, shin: 193, foot: 105),
                          end: P(upperArm: 192, forearm: 125, foot: 130, lift: 10), duration: 0.6)
        case .burpee:
            // Stand, hands down, feet back to a plank, feet in, jump. The hands stay at x = 27.
            MotionPattern(anchor: .floor(hands: true), start: stand,
                          end: P(upperArm: 4, forearm: 2, foot: 140, lift: 24),
                          duration: 6.4,
                          via: [MotionKeyframe(0.17, burpeeCrouch), MotionKeyframe(0.27, burpeeHop),
                                MotionKeyframe(0.37, burpeePlank), MotionKeyframe(0.47, burpeePlank),
                                MotionKeyframe(0.57, burpeeHop), MotionKeyframe(0.67, burpeeCrouch),
                                MotionKeyframe(0.85, P(upperArm: 60, forearm: 40, foot: 100))])
        case .mountainClimber:
            // One knee drives in while the other leg reaches back, with both feet light in between.
            MotionPattern(anchor: .hands(Pt(0, 0)),
                          start: P(torso: 70, thigh: 130, shin: 260, foot: 140, farThigh: 248, farShin: 250, farFoot: 165),
                          end: P(torso: 70, thigh: 248, shin: 250, foot: 165, farThigh: 130, farShin: 260, farFoot: 140),
                          duration: 0.9,
                          via: [MotionKeyframe(0.5, P(torso: 82, thigh: 198, shin: 276, foot: 160, farThigh: 198, farShin: 276, farFoot: 160))])
        case .kettlebellSwing:
            // The hips snap open first and the arms float after them.
            MotionPattern(start: P(torso: 68, upperArm: 212, forearm: 214, thigh: 140, shin: 196),
                          end: P(torso: 356, upperArm: 94, forearm: 92), duration: 2.0,
                          via: [MotionKeyframe(0.4, P(torso: 28, upperArm: 182, forearm: 180, thigh: 165, shin: 188)),
                                MotionKeyframe(0.7, P(torso: 0, upperArm: 132, forearm: 130))])
        case .powerClean:
            // Off the floor, past the knees, hips through, under the bar, stand.
            MotionPattern(start: floorPull, end: frontRack, duration: 3.6, straightHands: true,
                          via: [MotionKeyframe(0.25, P(torso: 55, upperArm: 186, forearm: 186, thigh: 140, shin: 182)),
                                MotionKeyframe(0.48, P(torso: 355, upperArm: 182, forearm: 178, thigh: 181, shin: 178, foot: 118, shrug: 1)),
                                MotionKeyframe(0.6, P(torso: 0, upperArm: 290, forearm: 160, thigh: 172, shin: 188, shrug: 0.6, elbowOut: 0.6)),
                                MotionKeyframe(0.76, P(torso: 14, upperArm: 112, forearm: 327, thigh: 120, shin: 204))])
        case .thruster:
            // Out of the squat with the bar on the shoulders, and the drive carries it overhead.
            MotionPattern(start: P(torso: 22, upperArm: 120, forearm: 335, thigh: 92, shin: 210), end: overhead,
                          duration: 3.0, straightHands: true,
                          via: [MotionKeyframe(0.55, P(torso: 2, upperArm: 118, forearm: 332))])
        }
    }

    // MARK: Cycles and keyframes

    /// One full stride in eighths, from the near foot landing, as (hip flexion, knee bend, foot angle).
    /// The far leg is half a stride behind, and each arm swings against its own leg.
    private static func gait(_ leg: [(Double, Double, Double)], torso: Double, lift: [Double],
                             arm: (Double) -> (Double, Double)) -> [P] {
        leg.indices.map { i in
            let near = leg[i], far = leg[(i + 4) % leg.count]
            let a = arm(near.0), b = arm(far.0)
            return P(torso: torso, upperArm: a.0, forearm: a.1,
                     thigh: 180 - near.0, shin: 180 - near.0 + near.1, foot: near.2,
                     farUpperArm: b.0, farForearm: b.1,
                     farThigh: 180 - far.0, farShin: 180 - far.0 + far.1,
                     lift: lift[i % 4], farFoot: far.2)
        }
    }

    private static let walkLeg: [(Double, Double, Double)] = [
        (28, 4, 76), (20, 16, 90), (8, 8, 90), (-6, 4, 92), (-16, 10, 108), (-4, 42, 126), (18, 64, 104), (30, 30, 86),
    ]
    static let walkStride = gait(walkLeg, torso: 3, lift: [0, 0, 0, 0]) { (180 + $0 * 0.7, 162 + $0 * 0.8) }
    static let carryStride = gait(walkLeg, torso: 2, lift: [0, 0, 0, 0]) { _ in (180, 180) }
    static let runStride = gait(
        [(30, 24, 82), (18, 42, 90), (0, 32, 98), (-20, 22, 128), (-12, 78, 130), (14, 114, 118), (44, 102, 100), (46, 52, 88)],
        torso: 10, lift: [0, 0, 1, 7]
    ) { (182 + ($0 - 10) * 1.2, 92 + ($0 - 10) * 1.3) }

    /// Keyframes for a cycle: evenly spaced, the first being the start itself.
    private static func cycle(_ poses: [P]) -> [MotionKeyframe] {
        poses.indices.dropFirst().map { MotionKeyframe(Double($0) / Double(poses.count), poses[$0]) }
    }

    /// A wheel drawn with straight lines.
    private static func ring(_ c: Pt, _ r: Double) -> [MotionFixture] {
        let points = (0...12).map { i in Pt(c.x + r * cos(Double(i) * .pi / 6), c.y + r * sin(Double(i) * .pi / 6)) }
        return (0..<12).map { .line(points[$0], points[$0 + 1]) }
    }

    // MARK: Exercises

    /// The move and what is held for each built-in exercise.
    public static let exercises: [String: (MotionMove, MotionLoad)] = [
        "Bench Press (Barbell)": (.benchPress, .barbell),
        "Incline Bench Press (Barbell)": (.inclinePress, .barbell),
        "Decline Bench Press (Barbell)": (.declinePress, .barbell),
        "Bench Press (Dumbbell)": (.benchPress, .dumbbell),
        "Incline Bench Press (Dumbbell)": (.inclinePress, .dumbbell),
        "Bench Press (Smith Machine)": (.benchPress, .barbell),
        "Incline Bench Press (Smith Machine)": (.inclinePress, .barbell),
        "Chest Press (Machine)": (.chestPress, .none),
        "Incline Chest Press (Machine)": (.inclineChestPress, .none),
        "Chest Fly (Machine)": (.pecDeck, .none),
        "Chest Fly (Dumbbell)": (.dumbbellFly, .dumbbell),
        "Chest Fly (Cable)": (.cableFly, .cable),
        "Cable Crossover": (.cableFly, .cable),
        "Push-ups": (.pushUp, .none),
        "Dips": (.dip, .none),
        "Dips (Weighted)": (.dip, .none),
        "Assisted Dip (Machine)": (.dip, .none),
        "Deadlift (Barbell)": (.deadlift, .barbell),
        "Pull-ups": (.pullUp, .none),
        "Chin-ups": (.pullUp, .none),
        "Pull-ups (Weighted)": (.pullUp, .none),
        "Chin-ups (Weighted)": (.pullUp, .none),
        "Assisted Pull-up (Machine)": (.pullUp, .none),
        "Lat Pulldown (Cable)": (.pulldown, .cable),
        "Close Grip Lat Pulldown (Cable)": (.pulldown, .cable),
        "Lat Pulldown (Machine)": (.pulldown, .none),
        "Straight Arm Pulldown (Cable)": (.straightArmPulldown, .cable),
        "Bent Over Row (Barbell)": (.row, .barbell),
        "Pendlay Row (Barbell)": (.row, .barbell),
        "T-Bar Row": (.row, .barbell),
        "Seated Row (Cable)": (.seatedRow, .cable),
        "Seated Row (Machine)": (.seatedRow, .none),
        "Iso-Lateral Row (Machine)": (.seatedRow, .none),
        "Dumbbell Row": (.oneArmRow, .dumbbell),
        "Chest Supported Row (Dumbbell)": (.chestSupportedRow, .dumbbell),
        "Inverted Row": (.invertedRow, .none),
        "Back Extension": (.backExtension, .none),
        "Shrug (Barbell)": (.shrug, .barbell),
        "Shrug (Dumbbell)": (.shrug, .dumbbell),
        "Overhead Press (Barbell)": (.overheadPress, .barbell),
        "Shoulder Press (Dumbbell)": (.overheadPress, .dumbbell),
        "Shoulder Press (Machine)": (.seatedPress, .none),
        "Shoulder Press (Smith Machine)": (.seatedPress, .barbell),
        "Arnold Press (Dumbbell)": (.seatedPress, .dumbbell),
        "Lateral Raise (Dumbbell)": (.lateralRaise, .dumbbell),
        "Lateral Raise (Cable)": (.lateralRaise, .cable),
        "Lateral Raise (Machine)": (.lateralRaise, .none),
        "Front Raise (Dumbbell)": (.frontRaise, .dumbbell),
        "Upright Row (Barbell)": (.uprightRow, .barbell),
        "Face Pull (Cable)": (.facePull, .cable),
        "Rear Delt Fly (Dumbbell)": (.rearDeltFly, .dumbbell),
        "Rear Delt Fly (Cable)": (.rearDeltFly, .cable),
        "Rear Delt Fly (Machine)": (.rearDeltFly, .none),
        "Bicep Curl (Barbell)": (.curl, .barbell),
        "Bicep Curl (Dumbbell)": (.curl, .dumbbell),
        "Bicep Curl (EZ Bar)": (.curl, .barbell),
        "Bicep Curl (Cable)": (.curl, .cable),
        "Bicep Curl (Machine)": (.preacherCurl, .none),
        "Hammer Curl (Dumbbell)": (.curl, .dumbbell),
        "Hammer Curl (Cable)": (.curl, .cable),
        "Preacher Curl": (.preacherCurl, .barbell),
        "Preacher Curl (Machine)": (.preacherCurl, .none),
        "Incline Curl (Dumbbell)": (.inclineCurl, .dumbbell),
        "Concentration Curl (Dumbbell)": (.concentrationCurl, .dumbbell),
        "Reverse Curl (EZ Bar)": (.curl, .barbell),
        "Triceps Pushdown (Cable)": (.pushdown, .cable),
        "Rope Pushdown (Cable)": (.pushdown, .cable),
        "Overhead Triceps Extension (Cable)": (.overheadExtension, .cable),
        "Overhead Triceps Extension (Dumbbell)": (.overheadExtension, .dumbbell),
        "Triceps Extension (Machine)": (.pushdown, .none),
        "Seated Dip (Machine)": (.seatedDip, .none),
        "Skull Crusher (Barbell)": (.skullCrusher, .barbell),
        "Skull Crusher (Dumbbell)": (.skullCrusher, .dumbbell),
        "Triceps Kickback (Dumbbell)": (.kickback, .dumbbell),
        "Close Grip Bench Press": (.benchPress, .barbell),
        "Bench Dips": (.benchDip, .none),
        "Squat (Barbell)": (.squat, .barbell),
        "Front Squat (Barbell)": (.frontSquat, .barbell),
        "Squat (Smith Machine)": (.squat, .barbell),
        "Hack Squat (Machine)": (.squat, .none),
        "Pendulum Squat (Machine)": (.squat, .none),
        "Goblet Squat": (.frontSquat, .dumbbell),
        "Leg Press": (.legPress, .none),
        "Romanian Deadlift (Barbell)": (.romanianDeadlift, .barbell),
        "Romanian Deadlift (Dumbbell)": (.romanianDeadlift, .dumbbell),
        "Good Morning (Barbell)": (.goodMorning, .barbell),
        "Bulgarian Split Squat": (.splitSquat, .dumbbell),
        "Lunge (Dumbbell)": (.lunge, .dumbbell),
        "Step-up (Dumbbell)": (.stepUp, .dumbbell),
        "Leg Extension (Machine)": (.legExtension, .none),
        "Leg Curl (Machine)": (.legCurl, .none),
        "Seated Leg Curl (Machine)": (.seatedLegCurl, .none),
        "Hip Adduction (Machine)": (.hipAdduction, .none),
        "Calf Raise": (.calfRaise, .none),
        "Seated Calf Raise (Machine)": (.seatedCalfRaise, .none),
        "Squats": (.airSquat, .none),
        "Wall Sit": (.wallSit, .none),
        "Hip Thrust (Barbell)": (.hipThrust, .barbell),
        "Hip Thrust (Machine)": (.hipThrust, .none),
        "Hip Abduction (Machine)": (.hipAbduction, .none),
        "Glute Kickback (Cable)": (.gluteKickback, .cable),
        "Glute Kickback (Machine)": (.gluteKickback, .none),
        "Glute Bridge": (.gluteBridge, .none),
        "Plank": (.plank, .none),
        "Side Plank": (.sidePlank, .none),
        "Crunch": (.crunch, .none),
        "Crunch (Machine)": (.machineCrunch, .none),
        "Cable Crunch": (.cableCrunch, .cable),
        "Sit-ups": (.sitUp, .none),
        "Hanging Leg Raise": (.hangingLegRaise, .none),
        "Lying Leg Raise": (.lyingLegRaise, .none),
        "Russian Twist": (.russianTwist, .none),
        "Ab Wheel Rollout": (.abWheel, .dumbbell),
        "Dead Bug": (.deadBug, .none),
        "Woodchopper (Cable)": (.woodchop, .cable),
        "Pallof Press (Cable)": (.pallofPress, .cable),
        "Running": (.run, .none),
        "Walking": (.walk, .none),
        "Cycling": (.cycle, .none),
        "Rowing Machine": (.rowErg, .none),
        "Elliptical": (.elliptical, .none),
        "Stair Climber": (.stairClimb, .none),
        "Jump Rope": (.jumpRope, .none),
        "Burpees": (.burpee, .none),
        "Mountain Climbers": (.mountainClimber, .none),
        "Kettlebell Swing": (.kettlebellSwing, .kettlebell),
        "Power Clean (Barbell)": (.powerClean, .barbell),
        "Thruster (Barbell)": (.thruster, .barbell),
        "Farmer's Walk": (.farmersWalk, .dumbbell),
    ]

    /// Keywords for exercises the user made, checked in order; the first that appears in the name wins.
    static let keywords: [(String, MotionMove)] = [
        ("romanian", .romanianDeadlift), ("rdl", .romanianDeadlift), ("stiff", .romanianDeadlift),
        ("good morning", .goodMorning), ("deadlift", .deadlift), ("clean", .powerClean), ("thruster", .thruster),
        ("front squat", .frontSquat), ("goblet", .frontSquat), ("split squat", .splitSquat), ("wall sit", .wallSit),
        ("squat", .squat), ("lunge", .lunge), ("step", .stepUp), ("leg press", .legPress),
        ("leg extension", .legExtension), ("seated leg curl", .seatedLegCurl), ("leg curl", .legCurl), ("hamstring curl", .legCurl),
        ("seated calf", .seatedCalfRaise), ("calf", .calfRaise), ("hip thrust", .hipThrust), ("bridge", .gluteBridge),
        ("kickback", .gluteKickback), ("adduct", .hipAdduction), ("abduct", .hipAbduction),
        ("decline bench", .declinePress), ("decline press", .declinePress), ("pec deck", .pecDeck), ("incline press", .inclinePress), ("incline bench", .inclinePress), ("bench", .benchPress), ("chest press", .chestPress),
        ("fly", .cableFly), ("crossover", .cableFly), ("push-up", .pushUp), ("pushup", .pushUp), ("dip", .dip),
        ("overhead press", .overheadPress), ("shoulder press", .overheadPress), ("military", .overheadPress),
        ("lateral", .lateralRaise), ("front raise", .frontRaise), ("rear delt", .rearDeltFly), ("upright", .uprightRow),
        ("face pull", .facePull), ("shrug", .shrug), ("pull-up", .pullUp), ("pullup", .pullUp), ("chin", .pullUp),
        ("pulldown", .pulldown), ("pull down", .pulldown), ("seated row", .seatedRow), ("row", .row),
        ("extension", .overheadExtension), ("preacher", .preacherCurl), ("curl", .curl), ("pushdown", .pushdown),
        ("skull", .skullCrusher), ("side plank", .sidePlank), ("plank", .plank), ("crunch", .crunch), ("sit-up", .sitUp), ("leg raise", .hangingLegRaise),
        ("twist", .russianTwist), ("rollout", .abWheel), ("swing", .kettlebellSwing), ("burpee", .burpee),
        ("run", .run), ("jog", .run), ("walk", .walk), ("bike", .cycle), ("cycl", .cycle), ("rowing", .rowErg),
        ("press", .overheadPress),
    ]

    /// The move for an exercise: the built-in table, else keywords in the name. `equipment` is the app's
    /// equipment name (barbell, dumbbell, cable, kettlebell…) and picks what the hands hold.
    public static func motion(for name: String, equipment: String? = nil) -> (move: MotionMove, load: MotionLoad)? {
        if let known = exercises[name] { return known }
        let lower = name.lowercased()
        guard let move = keywords.first(where: { lower.contains($0.0) })?.1 else { return nil }
        let load: MotionLoad = switch equipment?.lowercased() {
        case "barbell", "smith", "ezbar": .barbell
        case "dumbbell": .dumbbell
        case "kettlebell": .kettlebell
        case "cable": move.pattern.pulley == nil ? .none : .cable
        default: .none
        }
        return (move, load)
    }
}
