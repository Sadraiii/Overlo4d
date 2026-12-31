import Foundation
import HealthKit
import Observation
import Overlo4dCore

/// Reads activity from Apple Health and saves finished workouts to it.
@MainActor
@Observable
final class HealthManager {
    struct Today: Equatable {
        var steps: Double?
        var activeEnergy: Double?
        var exerciseMinutes: Double?
    }

    /// Health data recorded during a workout (for example by an Apple Watch).
    struct WorkoutHealth: Equatable, Sendable {
        var activeEnergy: Double?
        var averageHeartRate: Double?
        var maxHeartRate: Double?

        var isEmpty: Bool { activeEnergy == nil && averageHeartRate == nil }
    }

    struct Weight: Identifiable, Equatable, Sendable {
        var id: Date { date }
        let date: Date
        let kg: Double
    }

    /// Body fat or waist from Apple Health (a smart scale, for example).
    struct BodyReading: Equatable, Sendable {
        let measure: BodyMeasure
        let date: Date
        let value: Double
    }

    let isAvailable = HKHealthStore.isHealthDataAvailable()

    /// Whether the permission prompt has been shown. Read access itself can't be checked (by design of HealthKit).
    private(set) var isConnected = UserDefaults.standard.bool(forKey: "healthConnected")

    var savesWorkouts = UserDefaults.standard.object(forKey: "healthSavesWorkouts") as? Bool ?? true {
        didSet { UserDefaults.standard.set(savesWorkouts, forKey: "healthSavesWorkouts") }
    }

    private(set) var today = Today()
    /// Body weight over the last 180 days, oldest first.
    private(set) var weights: [Weight] = []
    /// Body fat and waist over the last two years from other apps, oldest first.
    private(set) var bodyReadings: [BodyReading] = []
    private var workoutHealth: [UUID: WorkoutHealth] = [:]
    /// Asked once per launch so types added in an update (e.g. distance) get their permission prompt.
    private var askedForNewTypes = false

    private let store = HKHealthStore()

    private static let readTypes: Set<HKObjectType> = [
        HKObjectType.workoutType(),
        HKQuantityType(.stepCount),
        HKQuantityType(.activeEnergyBurned),
        HKQuantityType(.appleExerciseTime),
        HKQuantityType(.heartRate),
        HKQuantityType(.bodyMass),
        HKQuantityType(.bodyFatPercentage),
        HKQuantityType(.waistCircumference),
        HKQuantityType(.distanceWalkingRunning),
        HKQuantityType(.distanceCycling),
        HKQuantityType(.distanceSwimming),
        HKCategoryType(.sleepAnalysis),
        // To see food saved by the app before a restore, so it isn't saved twice.
        HKQuantityType(.dietaryEnergyConsumed),
        HKQuantityType(.dietaryCarbohydrates),
        HKQuantityType(.dietaryProtein),
        HKQuantityType(.dietaryFatTotal),
    ]

    private static let shareTypes: Set<HKSampleType> = [
        HKObjectType.workoutType(),
        HKQuantityType(.activeEnergyBurned),
        HKQuantityType(.bodyMass),
        HKQuantityType(.bodyFatPercentage),
        HKQuantityType(.waistCircumference),
        // Distance of cardio logged by hand.
        HKQuantityType(.distanceWalkingRunning),
        HKQuantityType(.distanceCycling),
        HKQuantityType(.distanceSwimming),
        HKQuantityType(.dietaryEnergyConsumed),
        HKQuantityType(.dietaryCarbohydrates),
        HKQuantityType(.dietaryProtein),
        HKQuantityType(.dietaryFatTotal),
    ]

    func connect() async {
        guard isAvailable else { return }
        do {
            try await store.requestAuthorization(toShare: Self.shareTypes, read: Self.readTypes)
            isConnected = true
            UserDefaults.standard.set(true, forKey: "healthConnected")
            await refresh()
        } catch {
            // The user can retry from Settings.
        }
    }

    func refresh() async {
        // A restore writes this setting while the app is running.
        if let saves = UserDefaults.standard.object(forKey: "healthSavesWorkouts") as? Bool, saves != savesWorkouts {
            savesWorkouts = saves
        }
        guard isAvailable, isConnected else { return }
        if !askedForNewTypes {
            askedForNewTypes = true
            // HealthKit only shows the sheet for types it hasn't asked about before.
            try? await store.requestAuthorization(toShare: Self.shareTypes, read: Self.readTypes)
        }
        let start = Calendar.current.startOfDay(for: .now)
        async let steps = Self.sum(.stepCount, unit: .count(), from: start, to: .now, store: store)
        async let energy = Self.sum(.activeEnergyBurned, unit: .kilocalorie(), from: start, to: .now, store: store)
        async let exercise = Self.sum(.appleExerciseTime, unit: .minute(), from: start, to: .now, store: store)
        async let weights = Self.weights(store: store)
        async let body = Self.bodyReadings(store: store)
        today = Today(steps: await steps, activeEnergy: await energy, exerciseMinutes: await exercise)
        self.weights = await weights
        bodyReadings = await body
    }

    /// Steps and active energy for each of the last `days` days, today included. Empty when Health
    /// isn't connected.
    func activity(days: Int) async -> [DayKey: DailyMetrics.Activity] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        guard isAvailable, isConnected, let start = calendar.date(byAdding: .day, value: 1 - days, to: today) else { return [:] }
        async let steps = Self.dailySums(.stepCount, unit: .count(), since: start, store: store)
        async let energy = Self.dailySums(.activeEnergyBurned, unit: .kilocalorie(), since: start, store: store)
        var result: [DayKey: DailyMetrics.Activity] = [:]
        for (day, value) in await steps { result[day, default: .init()].steps = value }
        for (day, value) in await energy { result[day, default: .init()].activeEnergy = value }
        return result
    }

    private nonisolated static func dailySums(
        _ id: HKQuantityTypeIdentifier, unit: HKUnit, since start: Date, store: HKHealthStore
    ) async -> [DayKey: Double] {
        let descriptor = HKStatisticsCollectionQueryDescriptor(
            predicate: .quantitySample(type: HKQuantityType(id), predicate: HKQuery.predicateForSamples(withStart: start, end: nil)),
            options: .cumulativeSum, anchorDate: start, intervalComponents: DateComponents(day: 1)
        )
        // No permission or no data both mean nothing to show.
        guard let collection = try? await descriptor.result(for: store) else { return [:] }
        var sums: [DayKey: Double] = [:]
        for statistics in collection.statistics() {
            if let sum = statistics.sumQuantity() { sums[DayKey(statistics.startDate)] = sum.doubleValue(for: unit) }
        }
        return sums
    }

    /// Energy and heart rate recorded between `start` and `end`, if Health has any. Cached by `key`.
    func health(from start: Date, to end: Date, key: UUID) async -> WorkoutHealth? {
        guard isAvailable, isConnected else { return nil }
        if let cached = workoutHealth[key] { return cached }
        let bpm = HKUnit.count().unitDivided(by: .minute())
        async let energy = Self.sum(.activeEnergyBurned, unit: .kilocalorie(), from: start, to: end, store: store)
        async let average = Self.statistic(.heartRate, option: .discreteAverage, unit: bpm, from: start, to: end, store: store)
        async let max = Self.statistic(.heartRate, option: .discreteMax, unit: bpm, from: start, to: end, store: store)
        let result = WorkoutHealth(activeEnergy: await energy, averageHeartRate: await average, maxHeartRate: await max)
        // Nothing yet isn't cached: a Watch may still be syncing.
        if !result.isEmpty { workoutHealth[key] = result }
        return result
    }

    /// Energy and heart rate recorded between the workout's start and end, if Health has any.
    func health(for workout: Workout) async -> WorkoutHealth? {
        await health(from: workout.startedAt, to: workout.endedAt ?? .now, key: workout.id)
    }

    /// Workouts in Health since `start` that other apps (e.g. the Watch Workout app) recorded, newest first.
    func workouts(since start: Date) async -> [HealthWorkout] {
        guard isAvailable, isConnected else { return [] }
        return await Self.workouts(since: start, store: store)
    }

    /// Deletes a workout Overlo4d saved, with the energy sample Overlo4d added to it. True when it's gone.
    func deleteWorkout(_ id: UUID) async -> Bool {
        guard isAvailable, isConnected else { return false }
        return await Self.deleteWorkout(id: id, store: store)
    }

    /// Saves a finished workout to Health as strength training. Returns the saved workout's UUID.
    func save(_ workout: Workout) async -> UUID? {
        guard isAvailable, isConnected, savesWorkouts, workout.endedAt != nil else { return nil }
        if weights.isEmpty { weights = await Self.weights(store: store) }
        let id = await Self.saveWorkout(workout, bodyMass: weights.last?.kg, store: store)
        workoutHealth[workout.id] = nil
        return id
    }

    /// Sleep samples from every source (Watch, iPhone, other apps) since `start`.
    func sleepSegments(since start: Date) async -> [SleepSegment] {
        guard isAvailable, isConnected else { return [] }
        return await Self.sleepSegments(since: start, store: store)
    }

    /// Saves each entry's calories and macros, tagged with the entry's ID so they can be removed later.
    func saveFood(_ entries: [FoodEntry]) async {
        guard isAvailable, isConnected, !entries.isEmpty else { return }
        let items = entries.map { FoodSample(id: $0.id.uuidString, name: $0.food.name, date: $0.healthDate, nutrients: $0.nutrients) }
        await Self.saveFood(items, store: store)
    }

    /// Removes what `saveFood` saved for these entries.
    func deleteFood(_ ids: [UUID]) async {
        guard isAvailable, isConnected, !ids.isEmpty else { return }
        await Self.deleteFood(ids.map(\.uuidString), store: store)
    }

    /// Saves a body weight reading and adds it to `weights`.
    func saveWeight(_ kg: Double, date: Date) async {
        guard isAvailable, isConnected, await Self.saveWeight(kg, date: date, store: store) else { return }
        weights = (weights + [Weight(date: date, kg: kg)]).sorted { $0.date < $1.date }
    }

    // MARK: Queries

    /// Saves body fat and waist to Apple Health. Other measurements have no Health type.
    func saveBody(_ values: [BodyMeasure: Double], date: Date) async {
        guard isAvailable, isConnected else { return }
        await Self.saveBody(values, date: date, store: store)
    }

    private nonisolated static func sum(
        _ id: HKQuantityTypeIdentifier, unit: HKUnit, from start: Date, to end: Date, store: HKHealthStore
    ) async -> Double? {
        await statistic(id, option: .cumulativeSum, unit: unit, from: start, to: end, store: store)
    }

    private nonisolated static func statistic(
        _ id: HKQuantityTypeIdentifier, option: HKStatisticsOptions, unit: HKUnit,
        from start: Date, to end: Date, store: HKHealthStore
    ) async -> Double? {
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end)
        let descriptor = HKStatisticsQueryDescriptor(
            predicate: .quantitySample(type: HKQuantityType(id), predicate: predicate),
            options: option
        )
        guard let statistics = try? await descriptor.result(for: store) else { return nil }
        let quantity: HKQuantity? = switch option {
        case .cumulativeSum: statistics.sumQuantity()
        case .discreteAverage: statistics.averageQuantity()
        case .discreteMax: statistics.maximumQuantity()
        default: nil
        }
        return quantity?.doubleValue(for: unit)
    }

    private nonisolated static func workouts(since start: Date, store: HKHealthStore) async -> [HealthWorkout] {
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.workout(HKQuery.predicateForSamples(withStart: start, end: nil))],
            sortDescriptors: [SortDescriptor(\.startDate, order: .reverse)]
        )
        let own = HKSource.default()
        let samples = (try? await descriptor.result(for: store)) ?? []
        return samples.filter { $0.sourceRevision.source != own }.map(HealthWorkout.init)
    }

    private nonisolated static func weights(store: HKHealthStore) async -> [Weight] {
        let since = Calendar.current.date(byAdding: .day, value: -180, to: .now)
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.quantitySample(
                type: HKQuantityType(.bodyMass),
                predicate: HKQuery.predicateForSamples(withStart: since, end: nil)
            )],
            sortDescriptors: [SortDescriptor(\.endDate, order: .forward)]
        )
        let samples = (try? await descriptor.result(for: store)) ?? []
        return samples.map { Weight(date: $0.endDate, kg: $0.quantity.doubleValue(for: .gramUnit(with: .kilo))) }
    }

    /// HealthKit stores body fat as a fraction (0.18); the app uses percent (18).
    private nonisolated static var bodyTypes: [(BodyMeasure, HKQuantityTypeIdentifier, HKUnit, Double)] {
        [
            (.bodyFat, .bodyFatPercentage, .percent(), 100),
            (.waist, .waistCircumference, .meterUnit(with: .centi), 1),
        ]
    }

    private nonisolated static func bodyReadings(store: HKHealthStore) async -> [BodyReading] {
        let since = Calendar.current.date(byAdding: .year, value: -2, to: .now)
        let own = HKSource.default()
        var readings: [BodyReading] = []
        for (measure, identifier, unit, scale) in bodyTypes {
            let descriptor = HKSampleQueryDescriptor(
                predicates: [.quantitySample(
                    type: HKQuantityType(identifier),
                    predicate: HKQuery.predicateForSamples(withStart: since, end: nil)
                )],
                sortDescriptors: [SortDescriptor(\.endDate, order: .forward)]
            )
            let samples = (try? await descriptor.result(for: store)) ?? []
            // Readings saved by this app are already in body.json; skipping them lets deletes here stick.
            readings += samples.filter { $0.sourceRevision.source != own }.map {
                BodyReading(measure: measure, date: $0.endDate, value: $0.quantity.doubleValue(for: unit) * scale)
            }
        }
        return readings.sorted { $0.date < $1.date }
    }

    private nonisolated static func saveBody(_ values: [BodyMeasure: Double], date: Date, store: HKHealthStore) async {
        var samples: [HKQuantitySample] = []
        for (measure, identifier, unit, scale) in bodyTypes {
            guard let value = values[measure] else { continue }
            samples.append(HKQuantitySample(
                type: HKQuantityType(identifier),
                quantity: HKQuantity(unit: unit, doubleValue: value / scale),
                start: date,
                end: date
            ))
        }
        guard !samples.isEmpty else { return }
        try? await store.save(samples)
    }

    private nonisolated static func sleepSegments(since start: Date, store: HKHealthStore) async -> [SleepSegment] {
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.categorySample(
                type: HKCategoryType(.sleepAnalysis),
                predicate: HKQuery.predicateForSamples(withStart: start, end: nil)
            )],
            sortDescriptors: [SortDescriptor(\.startDate, order: .forward)]
        )
        let samples = (try? await descriptor.result(for: store)) ?? []
        return samples.compactMap { sample in
            let stage: SleepStage? = switch HKCategoryValueSleepAnalysis(rawValue: sample.value) {
            case .inBed: .inBed
            case .awake: .awake
            case .asleepCore: .core
            case .asleepDeep: .deep
            case .asleepREM: .rem
            case .asleepUnspecified: .asleep
            default: nil
            }
            return stage.map { SleepSegment(start: sample.startDate, end: sample.endDate, stage: $0) }
        }
    }

    struct FoodSample: Sendable {
        let id: String
        let name: String
        let date: Date
        let nutrients: Nutrients
    }

    /// Food is saved as one sample per nutrient: energy, carbs, protein and fat.
    private nonisolated static func foodQuantities(_ nutrients: Nutrients) -> [(HKQuantityTypeIdentifier, HKUnit, Double)] {
        [
            (.dietaryEnergyConsumed, .kilocalorie(), nutrients.kcal),
            (.dietaryCarbohydrates, .gram(), nutrients.carbs),
            (.dietaryProtein, .gram(), nutrients.protein),
            (.dietaryFatTotal, .gram(), nutrients.fat),
        ]
    }

    private nonisolated static func saveFood(_ items: [FoodSample], store: HKHealthStore) async {
        // Entries another app already saved (this app under its old bundle ID) can't be replaced,
        // so saving them again would double the day's totals.
        let elsewhere = await foodSavedElsewhere(items.map(\.id), store: store)
        var samples: [HKQuantitySample] = []
        for item in items where !elsewhere.contains(item.id) {
            let metadata: [String: Any] = [HKMetadataKeyExternalUUID: item.id, HKMetadataKeyFoodType: item.name]
            for (id, unit, value) in foodQuantities(item.nutrients) where value > 0 {
                samples.append(HKQuantitySample(
                    type: HKQuantityType(id),
                    quantity: HKQuantity(unit: unit, doubleValue: value),
                    start: item.date,
                    end: item.date,
                    metadata: metadata
                ))
            }
        }
        guard !samples.isEmpty else { return }
        try? await store.save(samples)
    }

    private nonisolated static func foodSavedElsewhere(_ ids: [String], store: HKHealthStore) async -> Set<String> {
        let own = HKSource.default()
        let predicate = HKQuery.predicateForObjects(withMetadataKey: HKMetadataKeyExternalUUID, allowedValues: ids)
        var found: Set<String> = []
        for (id, _, _) in foodQuantities(.zero) {
            let descriptor = HKSampleQueryDescriptor(
                predicates: [.quantitySample(type: HKQuantityType(id), predicate: predicate)],
                sortDescriptors: []
            )
            for sample in (try? await descriptor.result(for: store)) ?? [] where sample.sourceRevision.source != own {
                if let id = sample.metadata?[HKMetadataKeyExternalUUID] as? String { found.insert(id) }
            }
        }
        return found
    }

    private nonisolated static func deleteFood(_ ids: [String], store: HKHealthStore) async {
        let predicate = HKQuery.predicateForObjects(withMetadataKey: HKMetadataKeyExternalUUID, allowedValues: ids)
        for (id, _, _) in foodQuantities(.zero) {
            // Fails with "no data" when nothing was saved for these entries, which is fine.
            _ = try? await store.deleteObjects(of: HKQuantityType(id), predicate: predicate)
        }
    }

    private nonisolated static func saveWeight(_ kg: Double, date: Date, store: HKHealthStore) async -> Bool {
        let sample = HKQuantitySample(
            type: HKQuantityType(.bodyMass),
            quantity: HKQuantity(unit: .gramUnit(with: .kilo), doubleValue: kg),
            start: date,
            end: date
        )
        return (try? await store.save(sample)) != nil
    }

    private nonisolated static func deleteWorkout(id: UUID, store: HKHealthStore) async -> Bool {
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.workout(HKQuery.predicateForObject(with: id))],
            sortDescriptors: []
        )
        guard let samples = try? await descriptor.result(for: store) else { return false }
        guard let workout = samples.first else { return true }
        do {
            // Fails with "no data" when Overlo4d added no energy (the Watch measured it), which is fine.
            _ = try? await store.deleteObjects(
                of: HKQuantityType(.activeEnergyBurned),
                predicate: HKQuery.predicateForObjects(from: workout)
            )
            try await store.delete(workout)
            return true
        } catch {
            return false
        }
    }

    private nonisolated static func saveWorkout(_ workout: Workout, bodyMass: Double?, store: HKHealthStore) async -> UUID? {
        guard let end = workout.endedAt else { return nil }
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .traditionalStrengthTraining
        configuration.locationType = .indoor
        let builder = HKWorkoutBuilder(healthStore: store, configuration: configuration, device: .local())
        do {
            try await builder.beginCollection(at: workout.startedAt)
            // Only estimate energy when nothing else (e.g. an Apple Watch) measured it, so rings aren't counted twice.
            let measured = await sum(.activeEnergyBurned, unit: .kilocalorie(), from: workout.startedAt, to: end, store: store) ?? 0
            if measured < 1, let bodyMass {
                // MET 5.0 for vigorous strength training: kcal = MET × kg × hours.
                let kcal = 5.0 * bodyMass * workout.duration / 3600
                let sample = HKQuantitySample(
                    type: HKQuantityType(.activeEnergyBurned),
                    quantity: HKQuantity(unit: .kilocalorie(), doubleValue: kcal),
                    start: workout.startedAt,
                    end: end
                )
                try await builder.addSamples([sample])
            }
            try await builder.addMetadata([
                HKMetadataKeyExternalUUID: workout.id.uuidString,
                HKMetadataKeyWorkoutBrandName: "Overlo4d",
            ])
            try await builder.endCollection(at: end)
            return try await builder.finishWorkout()?.uuid
        } catch {
            builder.discardWorkout()
            return nil
        }
    }
}

// MARK: Cardio

extension CardioActivity {
    var healthType: HKWorkoutActivityType {
        switch self {
        case .run: .running
        case .walk: .walking
        case .cycle: .cycling
        case .row: .rowing
        case .swim: .swimming
        case .elliptical: .elliptical
        case .stairs: .stairClimbing
        case .hike: .hiking
        case .hiit: .highIntensityIntervalTraining
        case .jumpRope: .jumpRope
        case .other: .mixedCardio
        }
    }

    /// The Health distance type that goes with the activity, if there is one.
    var healthDistance: HKQuantityTypeIdentifier? {
        switch self {
        case .run, .walk, .hike, .elliptical: .distanceWalkingRunning
        case .cycle: .distanceCycling
        case .swim: .distanceSwimming
        default: nil
        }
    }
}

extension HealthManager {
    /// Saves a cardio session logged by hand to Health, with its distance and energy. Returns the
    /// saved workout's UUID.
    func save(_ session: CardioSession) async -> UUID? {
        guard isAvailable, isConnected, savesWorkouts, session.seconds > 0 else { return nil }
        let bodyMass = weights.last?.kg
        return await Self.saveCardio(session, bodyMass: bodyMass, store: store)
    }

    private nonisolated static func saveCardio(_ session: CardioSession, bodyMass: Double?, store: HKHealthStore) async -> UUID? {
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = session.activity.healthType
        let builder = HKWorkoutBuilder(healthStore: store, configuration: configuration, device: .local())
        do {
            try await builder.beginCollection(at: session.start)
            // Like strength workouts: only add energy when nothing else measured it.
            let measured = await sum(.activeEnergyBurned, unit: .kilocalorie(), from: session.start, to: session.end, store: store) ?? 0
            if measured < 1, let kcal = session.energy(bodyMass: bodyMass), kcal > 0 {
                let sample = HKQuantitySample(
                    type: HKQuantityType(.activeEnergyBurned),
                    quantity: HKQuantity(unit: .kilocalorie(), doubleValue: kcal),
                    start: session.start,
                    end: session.end
                )
                try await builder.addSamples([sample])
            }
            if let meters = session.meters, meters > 0, let type = session.activity.healthDistance {
                let sample = HKQuantitySample(
                    type: HKQuantityType(type),
                    quantity: HKQuantity(unit: .meter(), doubleValue: meters),
                    start: session.start,
                    end: session.end
                )
                // Without permission for distance the workout is still worth saving.
                try? await builder.addSamples([sample])
            }
            try await builder.addMetadata([
                HKMetadataKeyExternalUUID: session.id.uuidString,
                HKMetadataKeyWorkoutBrandName: "Overlo4d",
            ])
            try await builder.endCollection(at: session.end)
            return try await builder.finishWorkout()?.uuid
        } catch {
            builder.discardWorkout()
            return nil
        }
    }
}
