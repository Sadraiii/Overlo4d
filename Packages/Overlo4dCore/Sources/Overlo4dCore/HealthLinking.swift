import Foundation

/// An Overlo4d workout as the Health sync sees it.
public struct LinkableSession: Sendable, Equatable {
    public var id: UUID
    public var interval: DateInterval
    /// The Health workout this session is already merged with.
    public var linkedHealthID: UUID?
    /// The workout Overlo4d itself saved to Health for this session.
    public var savedHealthID: UUID?

    public init(id: UUID, interval: DateInterval, linkedHealthID: UUID? = nil, savedHealthID: UUID? = nil) {
        self.id = id
        self.interval = interval
        self.linkedHealthID = linkedHealthID
        self.savedHealthID = savedHealthID
    }
}

public struct HealthLinkPlan: Sendable, Equatable {
    /// New links: Overlo4d session ID → Health workout ID.
    public var links: [UUID: UUID]
    /// Overlo4d's own Health copies that are now duplicates and should be deleted.
    public var deletions: [UUID]
}

public enum HealthLinking {
    /// True when a Health workout is a copy of something recorded here: it has the ID a record saved,
    /// or carries a record's ID. After a move to an app with another bundle ID (backup and restore),
    /// Health treats the old app's copies as another app's, so the source alone doesn't tell.
    public static func isCopy(healthID: UUID, externalID: UUID?, recordIDs: Set<UUID>, savedHealthIDs: Set<UUID>) -> Bool {
        savedHealthIDs.contains(healthID) || externalID.map(recordIDs.contains) == true
    }

    /// Links every unlinked session to the strength workout it overlaps, using each Health workout
    /// once. Only copies Overlo4d saved for sessions started within `deleteWindow` are deleted, so
    /// older Health data is never removed.
    public static func plan(
        sessions: [LinkableSession],
        candidates: [(id: UUID, interval: DateInterval)],
        now: Date,
        deleteWindow: TimeInterval = 3 * 86_400
    ) -> HealthLinkPlan {
        var taken = Set(sessions.compactMap(\.linkedHealthID))
        var links: [UUID: UUID] = [:]
        for session in sessions.sorted(by: { $0.interval.start < $1.interval.start }) where session.linkedHealthID == nil {
            let free = candidates.filter { !taken.contains($0.id) }
            if let match = Overlap.bestMatch(for: session.interval, in: free) {
                links[session.id] = match
                taken.insert(match)
            }
        }
        let recent = now.addingTimeInterval(-deleteWindow)
        let deletions = sessions.compactMap { session -> UUID? in
            let isLinked = session.linkedHealthID != nil || links[session.id] != nil
            return isLinked && session.interval.start >= recent ? session.savedHealthID : nil
        }
        return HealthLinkPlan(links: links, deletions: deletions)
    }
}
