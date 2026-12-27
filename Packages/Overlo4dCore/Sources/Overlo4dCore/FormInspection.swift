/// What the user is looking at on a 3D exercise demo: the correct form or a common mistake, and
/// whether one worked muscle is singled out. Follows the controls of the talktofit player.
public struct FormInspection: Equatable, Sendable {
    /// The mistake whose part of the body is being looked at; nil shows the whole body.
    public private(set) var mistakeID: String?
    /// True plays the mistake itself; false plays the correct form from the same view.
    public private(set) var showsWrongForm = false
    /// The singled-out muscle, counted from 1 in the order the exercise lists them; 0 shows all.
    public private(set) var focusedMuscle = 0

    public init() {}

    /// Plays a mistake, seen from its part of the body.
    public mutating func showMistake(_ id: String) {
        mistakeID = id
        showsWrongForm = true
    }

    /// Plays the correct form from the same view, so the two can be compared.
    public mutating func showFix() {
        showsWrongForm = false
    }

    /// Goes back to the correct form and the whole body.
    public mutating func showGoodForm() {
        mistakeID = nil
        showsWrongForm = false
    }

    /// Singles out a muscle, or shows them all with 0. The player marks a mistake's part of the body
    /// in place of the muscles, so singling one out leaves the comparison to make it visible.
    public mutating func focus(muscle number: Int) {
        focusedMuscle = number
        if number != 0 { showGoodForm() }
    }
}
