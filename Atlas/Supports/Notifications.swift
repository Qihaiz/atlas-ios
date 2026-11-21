import Foundation
import UserNotifications

/// 到期提醒：只调度本地通知（免费签名即可用，不需要 APNs）。
enum NotificationScheduler {
    private static var requested = false

    static func sync(entities: [Entity]) {
        let expiring = entities.filter { entity in
            guard entity.expiryEnabled, let date = entity.expiry else { return false }
            return date > Date().addingTimeInterval(-86_400)
        }

        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()

        guard !expiring.isEmpty else { return }

        center.getNotificationSettings { settings in
            guard settings.authorizationStatus == .authorized
                    || settings.authorizationStatus == .provisional else {
                if !requested {
                    requested = true
                    center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
                        if granted { schedule(expiring) }
                    }
                }
                return
            }
            schedule(expiring)
        }
    }

    private static func schedule(_ entities: [Entity]) {
        let center = UNUserNotificationCenter.current()
        for entity in entities {
            guard let date = entity.expiry else { continue }
            // 到期前 3 天上午 10 点提醒
            var components = Calendar.current.dateComponents([.year, .month, .day], from: date)
            components.hour = 10
            components.minute = 0
            guard let fireDate = Calendar.current.date(from: components)?
                .addingTimeInterval(-3 * 86_400), fireDate > Date() else { continue }

            let content = UNMutableNotificationContent()
            content.title = entity.name
            content.body = "\(entity.kind.expiryLabel)：\(date.formatted(date: .abbreviated, time: .omitted))"
            content.sound = .default

            let trigger = UNCalendarNotificationTrigger(
                dateMatching: Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate),
                repeats: false
            )
            let request = UNNotificationRequest(
                identifier: "atlas-expiry-\(entity.id.uuidString)",
                content: content,
                trigger: trigger
            )
            center.add(request, withCompletionHandler: nil)
        }
    }
}
