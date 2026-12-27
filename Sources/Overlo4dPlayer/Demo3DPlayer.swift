import SwiftUI

/// The player for SwiftUI.
///
///     Demo3DPlayer(exercise, sex: .female, library: library)
public struct Demo3DPlayer: UIViewRepresentable {
  private let exercise: Demo3DExercise
  private let sex: Demo3DSex
  private let library: Demo3DLibrary
  private let playing: Bool
  private let mistake: Demo3DExercise.Mistake?
  private let wrong: Bool
  private let theme: Demo3DTheme
  private let accent: Color
  private let speed: Double
  private let frame: Binding<Int>?
  private let muscle: Binding<Int>?
  private let onReady: (@MainActor () -> Void)?
  private let onError: (@MainActor (any Error) -> Void)?

  /// `mistake` moves the camera to that part of the body. With `wrong` false it stays there and shows the good form.
  /// `frame` is written when playback pauses, and moving it while paused moves through the rep.
  /// `muscle` shows one muscle (1 is the first of the exercise) or all of them with 0; tapping the body writes it.
  public init(_ exercise: Demo3DExercise, sex: Demo3DSex = .male, library: Demo3DLibrary, playing: Bool = true,
              mistake: Demo3DExercise.Mistake? = nil, wrong: Bool = true, theme: Demo3DTheme = .softBlue, accent: Color = .red,
              speed: Double = 1, frame: Binding<Int>? = nil, muscle: Binding<Int>? = nil,
              onReady: (@MainActor () -> Void)? = nil, onError: (@MainActor (any Error) -> Void)? = nil) {
    self.exercise = exercise
    self.sex = sex
    self.library = library
    self.playing = playing
    self.mistake = mistake
    self.wrong = wrong
    self.theme = theme
    self.accent = accent
    self.speed = speed
    self.frame = frame
    self.muscle = muscle
    self.onReady = onReady
    self.onError = onError
  }

  public final class Coordinator {
    var shown: String?
    var playing = true
  }

  public func makeCoordinator() -> Coordinator { Coordinator() }

  public func makeUIView(context: Context) -> Demo3DPlayerView { Demo3DPlayerView() }

  public func updateUIView(_ view: Demo3DPlayerView, context: Context) {
    let model = "\(exercise.id)-\(sex.rawValue)"
    view.onReady = onReady
    view.onError = onError
    view.theme = theme
    view.speed = speed
    view.playing = playing
    if let frame {
      if !playing, context.coordinator.playing {
        // Writing the binding during an update is not allowed, so report the paused frame just after.
        let current = view.currentFrame
        Task { @MainActor in frame.wrappedValue = current }
      } else if !playing, view.currentFrame != frame.wrappedValue {
        view.currentFrame = frame.wrappedValue
      }
    }
    context.coordinator.playing = playing
    view.onMuscle = muscle.map { binding in { binding.wrappedValue = $0 } }
    if let muscle { view.select(muscle: muscle.wrappedValue) }
    view.wrong = wrong
    view.mistake = mistake
    if context.coordinator.shown != model {
      context.coordinator.shown = model
      view.load(exercise, sex, from: library, accent: UIColor(accent))
    }
  }

  public static func dismantleUIView(_ view: Demo3DPlayerView, coordinator: Coordinator) {
    view.stop()
  }
}
