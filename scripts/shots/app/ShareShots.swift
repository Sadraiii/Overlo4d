import Overlo4dKit
import SwiftUI

/// Renders the real story and sticker views with sample content, as `ShareSheet.render` does.
@MainActor
enum ShareShots {
    static func write(to folder: URL) {
        let now = Date.now
        let day = now.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
        let longDay = now.formatted(.dateTime.weekday(.wide).day().month(.wide).year())
        let workout = ShareModel(
            eyebrow: "Strength · \(day)", title: "Push day",
            hero: .init(label: "Volume", value: 8420.formatted(), unit: "kg"),
            stats: [.init(label: "Time", value: "54", unit: "min"), .init(label: "Sets", value: "18"), .init(label: "Records", value: "2")],
            lines: [
                .init(lead: "4×", text: "Bench press", detail: "80 kg × 8"),
                .init(lead: "4×", text: "Overhead press", detail: "45 kg × 8"),
                .init(lead: "3×", text: "Incline dumbbell press", detail: "28 kg × 10"),
                .init(lead: "4×", text: "Lateral raise", detail: "12 kg × 15"),
                .init(lead: "3×", text: "Triceps pushdown", detail: "30 kg × 12"),
            ],
            footer: "\(longDay) · \(SampleText.clock(18, 0))–\(SampleText.clock(18, 54))", fileName: "workout")
        let week = ShareModel(
            eyebrow: "Week 53 · 27 Dec–2 Jan", title: "Training week",
            hero: .init(label: "Workouts", value: "4"),
            stats: [.init(label: "Volume", value: 29310.formatted(), unit: "kg"), .init(label: "Time", value: "3:41", unit: "h"), .init(label: "Sets", value: "71")],
            lines: [.init(lead: "8", text: "Bench press", detail: "sets"), .init(lead: "8", text: "Squat", detail: "sets"),
                    .init(lead: "7", text: "Barbell row", detail: "sets"), .init(lead: "6", text: "Deadlift", detail: "sets")],
            days: [false, true, true, false, true, true, false], todayIndex: 5,
            footer: "Week 53, 2026", fileName: "week")
        let reps = ShareModel(
            eyebrow: "Reps · \(day)", title: "Daily reps",
            hero: .init(label: "Today", value: "73", unit: "reps"), stats: [.init(label: "Goal", value: "100")],
            lines: [.init(lead: "40", text: "Push-ups"), .init(lead: "18", text: "Pull-ups"), .init(lead: "15", text: "Squats")],
            footer: longDay, fileName: "reps")

        let palettes = StoryPalette.all(accent: Theme.accentChoice)
        func palette(_ id: String) -> StoryPalette { palettes.first { $0.id == id }! }
        func save(_ name: String, _ content: some View, height: CGFloat?, opaque: Bool) {
            let renderer = ImageRenderer(content: content)
            renderer.proposedSize = ProposedViewSize(width: 1080, height: height)
            renderer.scale = 1
            renderer.isOpaque = opaque
            try! renderer.uiImage!.pngData()!.write(to: folder.appending(path: "\(name).png"))
        }
        func story(_ name: String, _ model: ShareModel, _ id: String) {
            save(name, StoryCard(model: model, palette: palette(id), photo: nil, hidden: [.health]), height: 1920, opaque: true)
        }
        story("story-workout-night", workout, "night")
        story("story-workout-violet", workout, "violet")
        story("story-week-paper", week, "paper")
        story("story-reps-ember", reps, "ember")
        save("sticker-workout", StickerCard(model: workout, color: .white, hidden: [.health, .lines]), height: nil, opaque: false)
    }
}
