import Foundation
import Observation
import UserNotifications

enum RestNotificationScheduler {
    static func requestAuthorization() async {
        _ = try? await UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound])
    }

    static func schedule(id: UUID, after seconds: Int) async {
        let content = UNMutableNotificationContent()
        content.title = "休憩終了"
        content.body = "次のセットを始めましょう。"
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(
            timeInterval: TimeInterval(max(1, seconds)),
            repeats: false
        )
        let request = UNNotificationRequest(
            identifier: notificationID(for: id),
            content: content,
            trigger: trigger
        )
        try? await UNUserNotificationCenter.current().add(request)
    }

    static func cancel(id: UUID) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(
            withIdentifiers: [notificationID(for: id)]
        )
    }

    private static func notificationID(for id: UUID) -> String {
        "rest-\(id.uuidString)"
    }
}

@MainActor
@Observable
final class RestTimerCoordinator {
    private(set) var activeSet: SetRecord?
    private(set) var endDate: Date?
    private(set) var secondsRemaining = 0

    @ObservationIgnored
    private var ticker: Task<Void, Never>?

    var isActive: Bool { activeSet != nil && secondsRemaining > 0 }

    func start(for set: SetRecord, seconds: Int) {
        finish()

        let duration = max(1, seconds)
        let now = Date()
        set.restStartedAt = now
        set.plannedRestEndAt = now.addingTimeInterval(TimeInterval(duration))
        set.restEndedAt = nil
        set.actualRestSeconds = nil
        activeSet = set
        endDate = set.plannedRestEndAt
        secondsRemaining = duration

        Task {
            await RestNotificationScheduler.schedule(id: set.id, after: duration)
        }
        startTicker()
    }

    func recover(from set: SetRecord) {
        guard set.restEndedAt == nil,
              let plannedEnd = set.plannedRestEndAt,
              let startedAt = set.restStartedAt else { return }

        if plannedEnd <= .now {
            set.restEndedAt = plannedEnd
            set.actualRestSeconds = max(0, Int(plannedEnd.timeIntervalSince(startedAt)))
            return
        }

        activeSet = set
        endDate = plannedEnd
        updateRemaining()
        startTicker()
    }

    func extend(by seconds: Int) {
        guard let activeSet, let endDate else { return }
        let updatedEnd = endDate.addingTimeInterval(TimeInterval(seconds))
        self.endDate = updatedEnd
        activeSet.plannedRestEndAt = updatedEnd
        updateRemaining()

        if secondsRemaining <= 0 {
            finish()
        } else {
            RestNotificationScheduler.cancel(id: activeSet.id)
            Task {
                await RestNotificationScheduler.schedule(id: activeSet.id, after: secondsRemaining)
            }
        }
    }

    func finish() {
        ticker?.cancel()
        ticker = nil

        if let activeSet {
            let now = Date()
            activeSet.restEndedAt = now
            if let startedAt = activeSet.restStartedAt {
                activeSet.actualRestSeconds = max(0, Int(now.timeIntervalSince(startedAt)))
            }
            RestNotificationScheduler.cancel(id: activeSet.id)
        }

        activeSet = nil
        endDate = nil
        secondsRemaining = 0
    }

    private func startTicker() {
        ticker?.cancel()
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard let self else { return }
                self.updateRemaining()
                if self.secondsRemaining <= 0 {
                    self.finish()
                    return
                }
            }
        }
    }

    private func updateRemaining() {
        guard let endDate else {
            secondsRemaining = 0
            return
        }
        secondsRemaining = max(0, Int(endDate.timeIntervalSinceNow.rounded(.up)))
    }
}
