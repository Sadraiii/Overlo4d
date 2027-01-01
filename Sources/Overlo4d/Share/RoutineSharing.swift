import CoreImage.CIFilterBuiltins
import SwiftUI
import UniformTypeIdentifiers
import Overlo4dCore
import Overlo4dKit

extension UTType {
    /// A shared plan or program. Declared in Info.plist so tapping such a file opens Overlo4d.
    static let overlo4dRoutine = UTType(exportedAs: "com.mahmud.overlo4d.routine", conformingTo: .json)
}

/// Plans or a program that someone wants to send.
struct RoutineToShare: Identifiable {
    let id = UUID()
    let name: String
    var plans: [Plan] = []
    var program: StrengthProgram?
}

/// A shared routine waiting for the user to add it.
struct IncomingRoutine: Identifiable {
    let id = UUID()
    let routine: SharedRoutine
}

/// Turns a routine into a QR link and back, and reads shared files.
enum RoutineCode {
    /// A QR code past this many characters is too dense to scan off a phone screen.
    private static let maximumQRCharacters = 1800
    private static let maximumPayloadCharacters = 20_000

    static func link(for data: Data) -> URL? {
        guard let compressed = try? (data as NSData).compressed(using: .zlib) as Data else { return nil }
        let payload = compressed.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        guard payload.count <= maximumQRCharacters else { return nil }
        return AppLink.importRoutine(payload: payload).url
    }

    static func routine(payload: String) throws -> SharedRoutine {
        guard payload.count <= maximumPayloadCharacters else { throw RoutineShareError.notARoutine }
        var base64 = payload.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        base64 += String(repeating: "=", count: (4 - base64.count % 4) % 4)
        guard let compressed = Data(base64Encoded: base64),
              let data = try? (compressed as NSData).decompressed(using: .zlib) as Data
        else { throw RoutineShareError.notARoutine }
        return try RoutineShare.decode(data)
    }

    static func routine(file url: URL) throws -> SharedRoutine {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        guard size <= RoutineShare.maximumBytes else { throw RoutineShareError.notARoutine }
        return try RoutineShare.decode(try Data(contentsOf: url))
    }

    static func message(for error: Error) -> String {
        switch error as? RoutineShareError {
        case .notARoutine: "That isn't an Overlo4d plan or program."
        case .newerVersion: "This was shared from a newer version of Overlo4d. Update the app first."
        case .empty: "There are no exercises in it."
        case nil: "Overlo4d couldn't open the file."
        }
    }

    static func qrImage(for url: URL) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(url.absoluteString.utf8)
        filter.correctionLevel = "L"
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 8, y: 8)),
              let image = CIContext().createCGImage(output, from: output.extent)
        else { return nil }
        return UIImage(cgImage: image)
    }
}

/// Sends plans or a program as a QR code or a file. Weights and notes stay off unless switched on.
struct ShareRoutineSheet: View {
    @Environment(GymStore.self) private var gym
    @Environment(\.dismiss) private var dismiss
    let item: RoutineToShare

    private struct Prepared {
        var file: URL?
        var code: UIImage?
    }

    @State private var includesLoads = false
    @State private var prepared = Prepared()

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Toggle("Include my weights and notes", isOn: $includesLoads)
                } footer: {
                    Text(includesLoads
                        ? "The receiver sees your target weights, training maxes and notes."
                        : "Only exercises, sets and reps are sent.")
                }
                Section {
                    if let code = prepared.code {
                        Image(uiImage: code)
                            .interpolation(.none)
                            .resizable()
                            .scaledToFit()
                            .padding(12)
                            // Scanners need dark on white, also in dark mode.
                            .background(.white, in: .rect(cornerRadius: 14))
                            .frame(maxWidth: .infinity)
                            .accessibilityLabel("QR code for \(item.name)")
                    } else {
                        Text("Too big for a QR code. Send the file instead.")
                            .foregroundStyle(Theme.ink2)
                    }
                } footer: {
                    if prepared.code != nil { Text("Point another iPhone's camera at it. Overlo4d has to be installed there.") }
                }
                if let file = prepared.file {
                    Section {
                        ShareLink(item: file, preview: SharePreview(item.name)) {
                            Label("Send as a file", systemImage: "square.and.arrow.up")
                        }
                    }
                }
            }
            .navigationTitle("Share \(item.name)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                }
            }
            .onChange(of: includesLoads, initial: true) { prepare() }
        }
    }

    private func prepare() {
        let routine = RoutineShare.export(plans: item.plans, program: item.program, library: gym.exercises, includesLoads: includesLoads)
        guard let data = try? RoutineShare.encode(routine) else {
            prepared = Prepared()
            return
        }
        let safeName = item.name.components(separatedBy: CharacterSet(charactersIn: "/\\:")).joined(separator: " ")
        let file = URL.temporaryDirectory.appending(path: "\(safeName.prefix(60)).overlo4dplan")
        let written = (try? data.write(to: file, options: .atomic)) != nil
        prepared = Prepared(file: written ? file : nil, code: RoutineCode.link(for: data).flatMap(RoutineCode.qrImage))
    }
}

/// What is in a routine someone sent, before it is added.
struct ImportRoutineSheet: View {
    @Environment(GymStore.self) private var gym
    @Environment(ProgramStore.self) private var programs
    @Environment(\.dismiss) private var dismiss
    let incoming: IncomingRoutine

    var body: some View {
        let imported = adapted
        NavigationStack {
            List {
                if let program = imported.program {
                    Section("Program") {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(program.name).font(Typo.body(16, .semibold))
                            Text("\(program.weeks.count) weeks · \(program.days.count) days a week")
                                .font(Typo.body(13)).foregroundStyle(Theme.ink3)
                        }
                        ForEach(program.lifts, id: \.exercise) { lift in
                            LabeledContent(lift.exercise, value: Fmt.mass(lift.trainingMax))
                        }
                    }
                }
                ForEach(imported.plans) { plan in
                    Section(plan.name) {
                        ForEach(plan.exercises) { exercise in
                            LabeledContent(name(of: exercise.exerciseID, in: imported), value: "\(exercise.sets.count) sets")
                        }
                    }
                }
                Section {
                } footer: {
                    Text(footnote(imported))
                }
            }
            .navigationTitle("Add to Overlo4d")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        add(adapted)
                        dismiss()
                    }
                }
            }
        }
    }

    private var adapted: ImportedRoutine {
        RoutineShare.adapt(incoming.routine, to: gym.exercises, startDate: .now) { def in
            ProgramStore.estimatedMax(def.name, gym: gym).map { Plates.round($0 * ProgramTemplates.trainingMaxShare, to: Units.loadStepKg) }
        }
    }

    private func name(of id: UUID, in imported: ImportedRoutine) -> String {
        gym.exercise(id)?.name ?? imported.newExercises.first { $0.id == id }?.name ?? "Exercise"
    }

    private func footnote(_ imported: ImportedRoutine) -> String {
        var lines: [String] = []
        let added = imported.newExercises.count
        if added > 0 { lines.append(added == 1 ? "1 exercise is new and will be added as your own." : "\(added) exercises are new and will be added as your own.") }
        if imported.program != nil { lines.append("Check the training maxes after adding it. Lifts you haven't logged start at an empty bar.") }
        lines.append("Nothing you already have is changed.")
        return lines.joined(separator: " ")
    }

    private func add(_ imported: ImportedRoutine) {
        imported.newExercises.forEach(gym.addExercise)
        imported.plans.forEach(gym.savePlan)
        if let program = imported.program { programs.add(program) }
    }
}
