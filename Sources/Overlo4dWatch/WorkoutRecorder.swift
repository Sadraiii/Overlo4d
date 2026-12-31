import Foundation
import HealthKit
import Observation

/// Runs the Watch's workout session: heart rate while training, and the workout saved to Health.
/// Without Health permission the set tracking still works.
@MainActor
@Observable
final class WorkoutRecorder: NSObject {
    private(set) var heartRate: Int?

    @ObservationIgnored private let store = HKHealthStore()
    @ObservationIgnored private var session: HKWorkoutSession?
    @ObservationIgnored private var builder: HKLiveWorkoutBuilder?

    func start() {
        guard HKHealthStore.isHealthDataAvailable(), session == nil else { return }
        let share: Set<HKSampleType> = [.workoutType()]
        let read: Set<HKObjectType> = [HKQuantityType(.heartRate), HKQuantityType(.activeEnergyBurned)]
        Task {
            do {
                try await store.requestAuthorization(toShare: share, read: read)
                try await begin()
            } catch {
                // Health declined or unavailable: carry on without it.
                session = nil
                builder = nil
            }
        }
    }

    private func begin() async throws {
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .traditionalStrengthTraining
        configuration.locationType = .indoor
        let session = try HKWorkoutSession(healthStore: store, configuration: configuration)
        let builder = session.associatedWorkoutBuilder()
        builder.dataSource = HKLiveWorkoutDataSource(healthStore: store, workoutConfiguration: configuration)
        builder.delegate = self
        self.session = session
        self.builder = builder
        let start = Date.now
        session.startActivity(with: start)
        try await builder.beginCollection(at: start)
    }

    /// Saves the workout to Health and returns its ID, tagged with the Overlo4d workout's ID.
    func finish(id: UUID) async -> UUID? {
        guard let session, let builder else { return nil }
        clear()
        session.end()
        do {
            try await builder.addMetadata([HKMetadataKeyExternalUUID: id.uuidString])
            try await builder.endCollection(at: .now)
            return try await builder.finishWorkout()?.uuid
        } catch {
            // The phone saves it instead when it gets no Health ID.
            return nil
        }
    }

    func discard() {
        session?.end()
        builder?.discardWorkout()
        clear()
    }

    private func clear() {
        session = nil
        builder = nil
        heartRate = nil
    }
}

extension WorkoutRecorder: HKLiveWorkoutBuilderDelegate {
    nonisolated func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>) {
        let type = HKQuantityType(.heartRate)
        guard collectedTypes.contains(type),
              let value = workoutBuilder.statistics(for: type)?.mostRecentQuantity()?
                .doubleValue(for: .count().unitDivided(by: .minute()))
        else { return }
        Task { @MainActor in heartRate = Int(value.rounded()) }
    }

    nonisolated func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}
}
