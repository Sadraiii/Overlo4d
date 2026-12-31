import Foundation
import Observation
import Overlo4dCore
import WatchConnectivity
import WatchKit
import WidgetKit

/// The plans received from the phone and the workout being done on the Watch. Both are kept on the
/// Watch, so a workout works without the phone nearby and survives the app being closed.
@MainActor
@Observable
final class WatchModel: NSObject {
    private(set) var state: WatchState
    private(set) var session: WatchSession?
    private(set) var restEnds: Date?
    let recorder = WorkoutRecorder()

    @ObservationIgnored private var restTask: Task<Void, Never>?

    private enum Keys {
        static let state = "watch.state"
        static let session = "watch.session"
        /// A finished workout not yet handed to the system for delivery.
        static let pending = "watch.pending"
    }

    override init() {
        state = Self.load(Keys.state) ?? WatchState()
        session = Self.load(Keys.session)
        super.init()
        WCSession.default.delegate = self
        WCSession.default.activate()
        if session != nil { recorder.start() }
    }

    func start(_ plan: WatchPlan) {
        session = WatchSession(plan: plan, startedAt: .now)
        saveSession()
        recorder.start()
    }

    func tick() {
        guard var current = session else { return }
        let rest = current.tickNext()
        session = current
        saveSession()
        WKInterfaceDevice.current().play(.success)
        startRest(seconds: rest ?? 0)
    }

    func undo() {
        session?.undoLast()
        saveSession()
        startRest(seconds: 0)
    }

    func adjust(weight: Double? = nil, reps: Int? = nil) {
        session?.adjustNext(weight: weight, reps: reps)
        saveSession()
    }

    func startRest(seconds: Int) {
        restTask?.cancel()
        guard seconds > 0 else { restEnds = nil; return }
        let end = Date.now.addingTimeInterval(TimeInterval(seconds))
        restEnds = end
        // The running workout session keeps the app awake, so the tap arrives with the wrist down.
        restTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled, let self, self.restEnds == end else { return }
            self.restEnds = nil
            WKInterfaceDevice.current().play(.notification)
        }
    }

    /// Ends the workout and queues it for the phone. A workout with nothing ticked is dropped.
    func finish() async {
        guard var finished = session else { return }
        finished.endedAt = .now
        startRest(seconds: 0)
        // Kept until it is queued, so closing the app while Health saves can't lose it.
        if finished.setsDone > 0 { save(finished, Keys.pending) }
        session = nil
        saveSession()
        guard finished.setsDone > 0 else {
            recorder.discard()
            return
        }
        finished.healthID = await recorder.finish(id: finished.id)
        send(finished)
    }

    /// Queued by the system and delivered even if the phone is out of reach now.
    private func send(_ finished: WatchSession) {
        WCSession.default.transferUserInfo(WatchMessage.encode(finished))
        UserDefaults.standard.removeObject(forKey: Keys.pending)
    }

    private func sendPending() {
        if let pending: WatchSession = Self.load(Keys.pending) { send(pending) }
    }

    func discard() {
        startRest(seconds: 0)
        session = nil
        saveSession()
        recorder.discard()
    }

    private func receive(_ newState: WatchState) {
        state = newState
        save(newState, Keys.state)
        // For the watch face complication.
        let upNext = newState.orderedPlans.first?.name
        UserDefaults(suiteName: "group.com.mahmud.plusultra")?.set(upNext, forKey: "watch.upNext")
        WidgetCenter.shared.reloadAllTimelines()
    }

    private func saveSession() {
        save(session, Keys.session)
    }

    private func save<Value: Encodable>(_ value: Value?, _ key: String) {
        let data = value.flatMap { try? JSONEncoder().encode($0) }
        UserDefaults.standard.set(data, forKey: key)
    }

    private static func load<Value: Decodable>(_ key: String) -> Value? {
        UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(Value.self, from: $0) }
    }
}

extension WatchModel: WCSessionDelegate {
    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        let state = WatchMessage.state(from: session.receivedApplicationContext)
        Task { @MainActor in
            sendPending()
            if let state { receive(state) }
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        guard let state = WatchMessage.state(from: applicationContext) else { return }
        Task { @MainActor in receive(state) }
    }
}
