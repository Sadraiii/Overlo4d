import Foundation

public enum Demo3DSex: String, CaseIterable, Sendable { case male, female }

/// One entry of `catalog.json`.
public struct Demo3DExercise: Decodable, Identifiable, Hashable, Sendable {
  public struct Muscle: Decodable, Hashable, Sendable {
    public let name: String
    /// The hardest working muscle has 1.
    public let share: Float
  }
  public struct Mistake: Decodable, Identifiable, Hashable, Sendable {
    public let id: String
    public let region: String
    public let label: String
  }

  public let id: String
  public let name: String
  public let frames: Int
  public let fps: Int
  public let muscles: [Muscle]
  public let mistakes: [Mistake]
}

/// The upstream `data` folder, or a copy with only the exercises you need.
public struct Demo3DLibrary: Sendable {
  public let folder: URL
  private let catalogue = Catalogue()

  public init(folder: URL) {
    self.folder = folder
  }

  /// The data shipped in the app (`Exercise3D`, see scripts/exercises3d/fetch.sh).
  /// Nil if the app was built without it.
  public static let bundled: Demo3DLibrary? = {
    guard let folder = Bundle.main.resourceURL?.appending(path: "Exercise3D", directoryHint: .isDirectory),
          FileManager.default.fileExists(atPath: folder.appending(path: "catalog.json").path(percentEncoded: false))
    else { return nil }
    return Demo3DLibrary(folder: folder)
  }()

  /// Every exercise in `catalog.json`, read once.
  public func exercises() throws -> [Demo3DExercise] {
    try catalogue.load(folder.appending(path: "catalog.json")).all
  }

  public func exercise(id: String) -> Demo3DExercise? {
    try? catalogue.load(folder.appending(path: "catalog.json")).byID[id]
  }

  /// True if this exercise can be played with this body.
  public func has(_ id: String, sex: Demo3DSex) -> Bool {
    exercise(id: id) != nil && FileManager.default.fileExists(
      atPath: folder.appending(path: "clips/\(id)-\(sex.rawValue).bin").path(percentEncoded: false))
  }

  private final class Catalogue: @unchecked Sendable {
    typealias Value = (all: [Demo3DExercise], byID: [String: Demo3DExercise])
    private let lock = NSLock()
    private var value: Value?

    func load(_ file: URL) throws -> Value {
      lock.lock()
      defer { lock.unlock() }
      if let value { return value }
      let all = try JSONDecoder().decode([Demo3DExercise].self, from: Data(contentsOf: file))
      let loaded: Value = (all, Dictionary(all.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first }))
      value = loaded
      return loaded
    }
  }

  func skin(_ sex: Demo3DSex) -> URL {
    folder.appending(path: "skins/\(sex.rawValue).jpg")
  }

  struct Assets: Sendable {
    let clip, rig: ExerciseAsset
    /// Everything else the clip needs, by name.
    let equipment: [String: ExerciseAsset]
  }

  func assets(for model: String) throws -> Assets {
    let file = folder.appending(path: "clips/\(model).bin")
    let clip = try ExerciseAsset(clip: Data(contentsOf: file, options: .mappedIfSafe))
    guard let name = clip.header.rig else { throw ExerciseAsset.Failure.invalidAsset }
    let rig = try ExerciseAsset(shared: folder.appending(path: "rigs/\(name)"))
    try rig.verifyRig(clip.header.rigHash)
    let h = clip.header
    let names = Set([h.stationary, h.prop].compactMap { $0 } + (h.pieces ?? []).map(\.name) + (h.rigid ?? []))
    var equipment = [String: ExerciseAsset]()
    for name in names { equipment[name] = try ExerciseAsset(shared: folder.appending(path: "equipment/\(name)")) }
    return Assets(clip: clip, rig: rig, equipment: equipment)
  }
}
