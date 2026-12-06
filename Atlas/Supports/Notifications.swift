import Foundation
import UserNotifications

@MainActor
enum NotificationScheduler {
    private static var task: Task<Void, Never>?
    static func sync(entities: [Entity]) {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--atlas-ui-test") { return }
        #endif
        task?.cancel()
        task = Task {
            try? await Task.sleep(nanoseconds: 250_000_000)
            guard !Task.isCancelled else { return }
            let center = UNUserNotificationCenter.current()
            let settings = await center.notificationSettings()
            guard !Task.isCancelled else { return }
            let previous = await center.pendingNotificationRequests()
            guard !Task.isCancelled else { return }
            center.removePendingNotificationRequests(withIdentifiers: previous.filter { $0.identifier.hasPrefix("atlas-expiry-") }.map(\.identifier))
            let items = entities.filter { $0.status == .active && $0.expiryEnabled && $0.expiry != nil }
            guard !items.isEmpty else { return }
            let authorized: Bool
            switch settings.authorizationStatus {
            case .authorized, .provisional, .ephemeral: authorized = true
            case .notDetermined: authorized = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
            default: authorized = false
            }
            guard authorized, !Task.isCancelled else { return }
            let now = Date(), calendar = Calendar.current
            let upcoming = items.compactMap { item -> (Entity, Date)? in
                guard let expiry = item.expiry, calendar.startOfDay(for: expiry) >= calendar.startOfDay(for: now) else { return nil }
                let day = calendar.startOfDay(for: expiry)
                let target = calendar.date(byAdding: .day, value: -3, to: day) ?? day
                let planned = calendar.date(bySettingHour: 10, minute: 0, second: 0, of: target) ?? target
                return (item, max(planned, now.addingTimeInterval(60)))
            }.sorted { $0.1 < $1.1 }.prefix(max(0, 64 - previous.filter { !$0.identifier.hasPrefix("atlas-expiry-") }.count))
            for (item, fireDate) in upcoming {
                guard !Task.isCancelled else { return }
                let content = UNMutableNotificationContent()
                content.title = "Atlas · 到期提醒"
                content.body = "你有一项数字资产即将到期，请打开 Atlas 查看。"
                content.sound = .default
                let trigger = UNCalendarNotificationTrigger(dateMatching: calendar.dateComponents([.year,.month,.day,.hour,.minute,.second], from: fireDate), repeats: false)
                let request = UNNotificationRequest(identifier: "atlas-expiry-\(item.id.uuidString)", content: content, trigger: trigger)
                do { try await center.add(request) } catch { /* 系统拒绝时下次同步重试 */ }
            }
        }
    }
}
