# Overlo4dPlayer

The Swift/RealityKit player from [cihataykas/talktofit-3d-exercises](https://github.com/cihataykas/talktofit-3d-exercises)
(`swift/Sources/ExercisePlayer`), MIT, see `LICENSE`. Pinned commit: `bb23e63eb1ffb52d192842584e12abadb783ffe4`.
The data it plays is not in git: `scripts/exercises3d/fetch.sh` downloads it at the same commit into `Resources/Exercise3D`.

Built in Swift 5 language mode, as upstream. Changes from upstream:
- Public types renamed: `Exercise` → `Demo3DExercise`, `ExerciseSex` → `Demo3DSex`, `ExerciseLibrary` → `Demo3DLibrary`,
  `ExerciseTheme` → `Demo3DTheme`, `ExercisePlayer` → `Demo3DPlayer`, `ExercisePlayerView` → `Demo3DPlayerView`.
- `Demo3DLibrary`: `bundled`, `exercise(id:)`, `has(_:sex:)`, catalogue read once, `notices` (in `Notices.swift`).
- `Demo3DPlayer`: `onReady` and `onError`, and it stops its display link when dismantled.

To update: change `COMMIT` in the fetch script, re-copy the sources and redo the changes above.
