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

    /// Plays a mistake. Choosing the mistake already playing goes back to the whole body.
    public mutating func toggleMistake(_ id: String) {
        if mistakeID == id && showsWrongForm {
            mistakeID = nil
            showsWrongForm = false
        } else {
            mistakeID = id
            showsWrongForm = true
        }
    }

    /// Switches to the correct form. The first time the view stays on the mistake's part of the body
    /// so the two can be compared; asking again goes back to the whole body.
    public mutating func showCorrectForm() {
        if !showsWrongForm { mistakeID = nil }
        showsWrongForm = false
    }

    /// Switches to the wrong form of the mistake being looked at, or else of the exercise's first one.
    public mutating func showWrongForm(firstMistakeID: String?) {
        guard let id = mistakeID ?? firstMistakeID else { return }
        mistakeID = id
        showsWrongForm = true
    }

    /// Singles out a muscle, or shows them all with 0. The player marks a mistake's part of the body
    /// in place of the muscles, so singling one out leaves the comparison to make it visible.
    public mutating func focus(muscle number: Int) {
        focusedMuscle = number
        guard number != 0 else { return }
        mistakeID = nil
        showsWrongForm = false
    }

    /// Chooses a muscle; choosing the focused one again shows them all.
    public mutating func toggleMuscle(_ number: Int) {
        focus(muscle: focusedMuscle == number ? 0 : number)
    }
}
