import Foundation
import Combine
import UserNotifications

struct ReminderEvent: Equatable {
    let identifier: String
    let assetID: UUID
    let fireDate: Date
}

/// Accepted means the OS accepted a request, never proof of delivery.
enum ReminderPlanner {
    static let prefix = "atlas-expiry-"

    private static func eventIdentifier(for item: Entity) -> String? {
        guard item.kind.hasExpiry, let expiry = item.expiry, ArchivePolicy.validDate(expiry) else { return nil }
        return prefix + item.id.uuidString + "-" + String(Int64(expiry.timeIntervalSince1970.rounded()))
    }

    static func identifier(for item: Entity) -> String? {
        guard item.status == .active, item.expiryEnabled else { return nil }
        return eventIdentifier(for: item)
    }

    /// Keep handled events until their asset expires, even while temporarily disabled.
    /// A fixed count limit could discard a still-current event and make it fire again.
    static func retainedHistory(_ accepted: [String: Date], entities: [Entity], now: Date, calendar: Calendar) -> [String: Date] {
        let today = calendar.startOfDay(for: now)
        let currentIDs = Set(entities.compactMap { item -> String? in
            guard let identifier = eventIdentifier(for: item), let expiry = item.expiry,
                  calendar.startOfDay(for: expiry) >= today else { return nil }
            return identifier
        })
        return accepted.filter { currentIDs.contains($0.key) && ArchivePolicy.validDate($0.value) }
    }

    static func events(entities: [Entity], now: Date, calendar: Calendar, accepted: [String: Date] = [:], limit: Int = 64) -> [ReminderEvent] {
        entities.compactMap { item -> ReminderEvent? in
            guard let identifier = identifier(for: item), let expiry = item.expiry,
                  calendar.startOfDay(for: expiry) >= calendar.startOfDay(for: now) else { return nil }
            // A handled event must not become another now+60 reminder on every foreground.
            let prior = accepted[identifier].flatMap { ArchivePolicy.validDate($0) ? $0 : nil }
            if let prior, prior <= now { return nil }
            let day = calendar.startOfDay(for: expiry)
            let target = calendar.date(byAdding: .day, value: -3, to: day) ?? day
            let planned = calendar.date(bySettingHour: 10, minute: 0, second: 0, of: target) ?? target
            let fireDate = planned > now ? planned : (prior ?? now.addingTimeInterval(60))
            return ReminderEvent(identifier: identifier, assetID: item.id, fireDate: fireDate)
        }.sorted {
            $0.fireDate == $1.fireDate ? $0.identifier < $1.identifier : $0.fireDate < $1.fireDate
        }.prefix(max(0, limit)).map { $0 }
    }
}

/// A refresh without a permission request must not erase a pending user request.
struct ReminderPermissionDemand {
    private(set) var pending = false

    mutating func merge(_ request: Bool) { pending = pending || request }

    mutating func consume(status: UNAuthorizationStatus, hasEligibleEvents: Bool) -> Bool {
        defer { pending = false }
        return pending && status == .notDetermined && hasEligibleEvents
    }
}

/// Small boundary around OS side effects; tests use the same scheduler with a fake client.
@MainActor
protocol ReminderNotificationCenter {
    func authorizationStatus() async -> UNAuthorizationStatus
    func requestAuthorization() async throws
    func pendingRequests() async -> [UNNotificationRequest]
    func add(_ request: UNNotificationRequest) async throws
    func removePending(identifiers: [String])
}

@MainActor
private struct SystemReminderNotificationCenter: ReminderNotificationCenter {
    private let center = UNUserNotificationCenter.current()

    func authorizationStatus() async -> UNAuthorizationStatus {
        (await center.notificationSettings()).authorizationStatus
    }
    func requestAuthorization() async throws {
        _ = try await center.requestAuthorization(options: [.alert, .sound])
    }
    func pendingRequests() async -> [UNNotificationRequest] {
        await center.pendingNotificationRequests()
    }
    func add(_ request: UNNotificationRequest) async throws { try await center.add(request) }
    func removePending(identifiers: [String]) {
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
    }
}

@MainActor
final class NotificationScheduler: ObservableObject {
    static let shared = NotificationScheduler()
    static let historyKey = "atlas.reminders.accepted.v2"
    @Published private(set) var status = "尚未检查系统通知权限"
    @Published private(set) var authorized = false
    private var task: Task<Void, Never>?
    private var permissionDemand = ReminderPermissionDemand()
    private let center: ReminderNotificationCenter
    private let defaults: UserDefaults
    private let now: () -> Date
    private let calendar: () -> Calendar

    private convenience init() {
        self.init(center: SystemReminderNotificationCenter(), defaults: .standard)
    }

    init(center: ReminderNotificationCenter, defaults: UserDefaults,
         now: @escaping () -> Date = Date.init, calendar: @escaping () -> Calendar = { .current }) {
        self.center = center
        self.defaults = defaults
        self.now = now
        self.calendar = calendar
    }

    private var accepted: [String: Date] {
        get { (defaults.dictionary(forKey: Self.historyKey) as? [String: Double] ?? [:]).mapValues(Date.init(timeIntervalSince1970:)) }
        set { defaults.set(newValue.mapValues(\.timeIntervalSince1970), forKey: Self.historyKey) }
    }

    static func sync(entities: [Entity], requestPermission: Bool = false) {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--atlas-ui-test") { return }
        #endif
        shared.enqueue(entities, requestPermission: requestPermission)
    }

    func enqueue(_ entities: [Entity], requestPermission: Bool = false) {
        permissionDemand.merge(requestPermission)
        let previous = task
        previous?.cancel()
        task = Task {
            // An in-flight OS add must finish before removing/replacing its result.
            await previous?.value
            guard !Task.isCancelled else { return }
            await reconcile(entities)
        }
    }

    #if DEBUG
    func waitForScheduledWorkForTesting() async { await task?.value }
    #endif

    private func reconcile(_ entities: [Entity]) async {
        var authorizationStatus = await center.authorizationStatus()
        guard !Task.isCancelled else { return }
        let initialNow = self.now(), initialCalendar = self.calendar()
        let initialHistory = ReminderPlanner.retainedHistory(accepted, entities: entities, now: initialNow, calendar: initialCalendar)
        let hasEligibleEvents = !ReminderPlanner.events(entities: entities, now: initialNow, calendar: initialCalendar, accepted: initialHistory, limit: 1).isEmpty
        let requestedWithoutEvents = permissionDemand.pending && authorizationStatus == .notDetermined && !hasEligibleEvents
        if permissionDemand.consume(status: authorizationStatus, hasEligibleEvents: hasEligibleEvents) {
            // No suspension occurs between consuming the demand and making the OS request.
            do { try await center.requestAuthorization() }
            catch {
                guard !Task.isCancelled else { return }
                status = "无法请求通知权限：\(error.localizedDescription)"
                return
            }
            guard !Task.isCancelled else { return }
            authorizationStatus = await center.authorizationStatus()
            guard !Task.isCancelled else { return }
        }
        authorized = [.authorized, .provisional, .ephemeral].contains(authorizationStatus)
        let previous = await center.pendingRequests()
        guard !Task.isCancelled else { return }
        let atlasPending = previous.filter { $0.identifier.hasPrefix(ReminderPlanner.prefix) }
        let now = self.now(), calendar = self.calendar()
        var history = ReminderPlanner.retainedHistory(accepted, entities: entities, now: now, calendar: calendar)
        if !authorized {
            center.removePending(identifiers: atlasPending.map(\.identifier))
            // Cancelled future requests can be retried after permission is restored.
            history = history.filter { $0.value <= now }
            accepted = history
            status = authorizationStatus == .notDetermined
                ? (requestedWithoutEvents ? "暂无可提醒的到期记录，添加到期日后可开启" : "开启后，系统会在到期前提醒你")
                : "系统通知未允许，可在 iOS 设置中开启"
            return
        }
        let otherCount = previous.count - atlasPending.count
        let events = ReminderPlanner.events(entities: entities, now: now, calendar: calendar, accepted: history, limit: 64 - otherCount)
        let wanted = Set(events.map(\.identifier))
        let stale = atlasPending.filter { !wanted.contains($0.identifier) }.map(\.identifier)
        center.removePending(identifiers: stale)
        for identifier in stale where (history[identifier] ?? .distantPast) > now { history.removeValue(forKey: identifier) }
        var failures = 0
        for event in events {
            guard !Task.isCancelled else { accepted = history; return }
            if let existing = atlasPending.first(where: { $0.identifier == event.identifier }),
               let trigger = existing.trigger as? UNCalendarNotificationTrigger,
               let next = calendar.date(from: trigger.dateComponents),
               !trigger.repeats, abs(next.timeIntervalSince(event.fireDate)) < 2 {
                history[event.identifier] = next
                continue
            }
            let content = UNMutableNotificationContent()
            content.title = "Atlas · 到期提醒"
            content.body = "你有一项数字资产即将到期，请打开 Atlas 查看。"
            content.sound = .default
            var components = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: event.fireDate)
            components.calendar = calendar
            components.timeZone = calendar.timeZone
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            do {
                try await center.add(UNNotificationRequest(identifier: event.identifier, content: content, trigger: trigger))
                // Persist a genuinely accepted event even if cancellation arrived during add.
                history[event.identifier] = event.fireDate
            } catch { failures += 1 }
        }
        accepted = history
        guard !Task.isCancelled else { return }
        status = failures == 0
            ? "已向系统安排 \(events.count) 项提醒，实际递送由系统决定"
            : "\(failures) 项提醒未能安排，请稍后重试"
    }
}
