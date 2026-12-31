import Foundation

/// The plan, recovery, sleep and milestones the app writes for the widgets added in 0.35.
public struct DaySnapshot: Codable, Sendable {
    public struct Session: Codable, Sendable {
        public var date: Date
        public var planName: String?

        public init(date: Date, planName: String?) {
            self.date = date
            self.planName = planName
        }
    }

    /// A muscle trained in the last week. Recovery is worked out for the moment it is shown.
    public struct Muscle: Codable, Sendable {
        public var name: String
        public var trainedAt: Date
        public var readyAt: Date

        public init(name: String, trainedAt: Date, readyAt: Date) {
            self.name = name
            self.trainedAt = trainedAt
            self.readyAt = readyAt
        }

        /// 0 just after training, 1 once recovered.
        public func progress(at date: Date) -> Double {
            let total = readyAt.timeIntervalSince(trainedAt)
            return total > 0 ? min(1, max(0, date.timeIntervalSince(trainedAt) / total)) : 1
        }
    }

    public struct Night: Codable, Sendable {
        public var day: Date
        public var score: Int
        public var asleep: TimeInterval

        public init(day: Date, score: Int, asleep: TimeInterval) {
            self.day = day
            self.score = score
            self.asleep = asleep
        }
    }

    public struct Goal: Codable, Sendable {
        public var title: String
        public var symbol: String
        /// "43 of 50".
        public var detail: String
        public var progress: Double

        public init(title: String, symbol: String, detail: String, progress: Double) {
            self.title = title
            self.symbol = symbol
            self.detail = detail
            self.progress = progress
        }
    }

    /// Scheduled training in the next two weeks, soonest first.
    public var sessions: [Session]
    /// The plan "Up next" picks, and what's in it ("6 exercises").
    public var upNext: String?
    public var upNextDetail: String?
    public var muscles: [Muscle]
    /// The last week of nights, oldest first.
    public var nights: [Night]
    public var sleepGoal: TimeInterval
    public var milestones: [Goal]

    public init(sessions: [Session] = [], upNext: String? = nil, upNextDetail: String? = nil, muscles: [Muscle] = [],
                nights: [Night] = [], sleepGoal: TimeInterval = 8 * 3600, milestones: [Goal] = []) {
        self.sessions = sessions
        self.upNext = upNext
        self.upNextDetail = upNextDetail
        self.muscles = muscles
        self.nights = nights
        self.sleepGoal = sleepGoal
        self.milestones = milestones
    }

    /// The session planned on the day of `date`.
    public func session(on date: Date, calendar: Calendar = .current) -> Session? {
        sessions.first { calendar.isDate($0.date, inSameDayAs: date) }
    }

    /// The night that ended on the day of `date`.
    public func night(on date: Date, calendar: Calendar = .current) -> Night? {
        nights.last { calendar.isDate($0.day, inSameDayAs: date) }
    }

    /// Muscles still recovering at `date`, most tired first.
    public func tired(at date: Date) -> [(name: String, progress: Double)] {
        muscles.map { (name: $0.name, progress: $0.progress(at: date)) }
            .filter { $0.progress < 1 }
            .sorted { ($0.progress, $0.name) < ($1.progress, $1.name) }
    }

    public static func load() -> DaySnapshot {
        SharedStorage.load(DaySnapshot.self, from: SharedStorage.dayFile) ?? DaySnapshot()
    }

    public func save() {
        SharedStorage.save(self, to: SharedStorage.dayFile)
    }
}
