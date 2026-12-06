import XCTest
import UserNotifications
@testable import Atlas

final class AtlasReminderTests: XCTestCase {
    private func calendar(_ zone: String = "UTC") -> Calendar {
        var value = Calendar(identifier: .gregorian)
        value.timeZone = TimeZone(identifier: zone)!
        value.locale = Locale(identifier: "en_US_POSIX")
        return value
    }

    private func date(_ year: Int = 2035, _ month: Int = 6, _ day: Int, _ hour: Int = 0, _ minute: Int = 0, in calendar: Calendar? = nil) -> Date {
        (calendar ?? self.calendar()).date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    private func asset(expiry: Date?, kind: EntityKind = .server) -> Entity {
        var value = Entity(kind: kind)
        value.name = "Private Asset"
        value.expiry = expiry
        return value
    }

    private func defaults() throws -> UserDefaults {
        let suite = "AtlasReminderTests." + UUID().uuidString
        let value = try XCTUnwrap(UserDefaults(suiteName: suite))
        addTeardownBlock { value.removePersistentDomain(forName: suite) }
        return value
    }

    private func request(_ identifier: String, fireDate: Date) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = "Fixture"
        var components = calendar().dateComponents([.year, .month, .day, .hour, .minute, .second], from: fireDate)
        components.timeZone = calendar().timeZone
        return UNNotificationRequest(identifier: identifier, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: false))
    }

    func testThreeDayReminderUsesLocalTenInMorning() throws {
        let now = date(2035, 6, 10, 9)
        let item = asset(expiry: date(2035, 6, 13))
        let events = ReminderPlanner.events(entities: [item], now: now, calendar: calendar())
        XCTAssertEqual(try XCTUnwrap(events.first).fireDate, date(2035, 6, 10, 10))
        XCTAssertEqual(events.first?.assetID, item.id)
    }

    func testTodayAndWithinThreeDaysUseOneSoonReminder() throws {
        let now = date(2035, 6, 10, 11)
        for day in [10, 11, 12, 13] {
            let item = asset(expiry: date(2035, 6, day))
            let event = try XCTUnwrap(ReminderPlanner.events(entities: [item], now: now, calendar: calendar()).first)
            XCTAssertEqual(event.fireDate, now.addingTimeInterval(60))
        }
    }

    func testPastDisabledInactiveNoteMissingAndInvalidDatesExcluded() {
        let now = date(2035, 6, 10, 11)
        var disabled = asset(expiry: date(2035, 6, 12)); disabled.expiryEnabled = false
        var inactive = asset(expiry: date(2035, 6, 12)); inactive.status = .closed
        let items = [
            asset(expiry: date(2035, 6, 9, 23)), disabled, inactive,
            asset(expiry: date(2035, 6, 12), kind: .note), asset(expiry: nil),
            asset(expiry: Date(timeIntervalSince1970: .nan)),
            asset(expiry: Date(timeIntervalSince1970: .infinity)),
            asset(expiry: Date(timeIntervalSince1970: 1e100))
        ]
        XCTAssertTrue(ReminderPlanner.events(entities: items, now: now, calendar: calendar()).isEmpty)
        XCTAssertNil(ReminderPlanner.identifier(for: items.last!))
    }

    func testTimeZoneAndDaylightSavingUseCalendarDays() throws {
        let shanghai = calendar("Asia/Shanghai")
        let expiry = date(2035, 6, 11, 0, in: shanghai)
        let item = asset(expiry: expiry)
        let now = date(2035, 6, 1)
        let localEvent = try XCTUnwrap(ReminderPlanner.events(entities: [item], now: now, calendar: shanghai).first)
        let utcEvent = try XCTUnwrap(ReminderPlanner.events(entities: [item], now: now, calendar: calendar()).first)
        XCTAssertEqual(localEvent.fireDate, date(2035, 6, 8, 10, in: shanghai))
        XCTAssertEqual(utcEvent.fireDate, date(2035, 6, 7, 10))
        XCTAssertNotEqual(localEvent.fireDate, utcEvent.fireDate)

        let losAngeles = calendar("America/Los_Angeles")
        let dstItem = asset(expiry: date(2026, 3, 10, 0, in: losAngeles))
        let dstEvent = try XCTUnwrap(ReminderPlanner.events(entities: [dstItem], now: date(2026, 3, 6, 12, in: losAngeles), calendar: losAngeles).first)
        XCTAssertEqual(dstEvent.fireDate, date(2026, 3, 7, 10, in: losAngeles))
        XCTAssertEqual(losAngeles.component(.hour, from: dstEvent.fireDate), 10)
    }

    func testForegroundRefreshDoesNotMoveOrRepeatAcceptedEvent() throws {
        let now = date(2035, 6, 10, 11)
        let item = asset(expiry: date(2035, 6, 11))
        let first = try XCTUnwrap(ReminderPlanner.events(entities: [item], now: now, calendar: calendar()).first)
        let history = [first.identifier: first.fireDate]
        let pending = ReminderPlanner.events(entities: [item], now: now.addingTimeInterval(20), calendar: calendar(), accepted: history)
        XCTAssertEqual(pending, [first])
        let handled = ReminderPlanner.events(entities: [item], now: first.fireDate.addingTimeInterval(1), calendar: calendar(), accepted: history)
        XCTAssertTrue(handled.isEmpty)
    }

    func testChangingDateCreatesNewEventAndPrunesOldHistory() throws {
        let now = date(2035, 6, 10, 11)
        var item = asset(expiry: date(2035, 6, 11))
        let oldID = try XCTUnwrap(ReminderPlanner.identifier(for: item))
        let history = [oldID: now.addingTimeInterval(-60)]
        item.expiry = date(2035, 6, 12)
        let newEvent = try XCTUnwrap(ReminderPlanner.events(entities: [item], now: now, calendar: calendar(), accepted: history).first)
        XCTAssertNotEqual(newEvent.identifier, oldID)
        XCTAssertTrue(ReminderPlanner.retainedHistory(history, entities: [item], now: now, calendar: calendar()).isEmpty)
    }

    func testHistoryRetainsMoreThan2048CurrentHandledEvents() throws {
        let now = date(2035, 6, 10, 11)
        let items = (0..<3000).map { _ in asset(expiry: date(2035, 6, 12)) }
        var history = Dictionary(uniqueKeysWithValues: items.map { (ReminderPlanner.identifier(for: $0)!, now.addingTimeInterval(-60)) })
        let expired = asset(expiry: date(2035, 6, 9))
        history[ReminderPlanner.identifier(for: expired)!] = now.addingTimeInterval(-60)
        history["atlas-expiry-deleted-record"] = now.addingTimeInterval(-60)
        let retained = ReminderPlanner.retainedHistory(history, entities: items + [expired], now: now, calendar: calendar())
        XCTAssertEqual(retained.count, 3000)
        XCTAssertTrue(ReminderPlanner.events(entities: items, now: now, calendar: calendar(), accepted: retained).isEmpty)
    }

    func testTemporarilyDisabledHandledEventDoesNotRepeatOnReenable() throws {
        let now = date(2035, 6, 10, 11)
        var item = asset(expiry: date(2035, 6, 12))
        let identifier = try XCTUnwrap(ReminderPlanner.identifier(for: item))
        let history = [identifier: now.addingTimeInterval(-60)]
        item.expiryEnabled = false
        let retained = ReminderPlanner.retainedHistory(history, entities: [item], now: now, calendar: calendar())
        XCTAssertEqual(retained.count, 1)
        item.expiryEnabled = true
        XCTAssertTrue(ReminderPlanner.events(entities: [item], now: now, calendar: calendar(), accepted: retained).isEmpty)
    }

    func testNearestSixtyFourEventsAndZeroCapacity() {
        let now = date(2035, 6, 10)
        let items = (0..<80).map { day in asset(expiry: calendar().date(byAdding: .day, value: day + 5, to: now)!) }
        let events = ReminderPlanner.events(entities: Array(items.reversed()), now: now, calendar: calendar())
        XCTAssertEqual(events.count, 64)
        XCTAssertEqual(events.map(\.assetID), Array(items.prefix(64)).map(\.id))
        XCTAssertTrue(ReminderPlanner.events(entities: items, now: now, calendar: calendar(), limit: 0).isEmpty)
        XCTAssertTrue(ReminderPlanner.events(entities: items, now: now, calendar: calendar(), limit: -1).isEmpty)
    }

    func testPermissionDemandMergesRefreshAndConsumesOnce() {
        var demand = ReminderPermissionDemand()
        demand.merge(true)
        demand.merge(false)
        demand.merge(false)
        XCTAssertTrue(demand.consume(status: .notDetermined, hasEligibleEvents: true))
        XCTAssertFalse(demand.consume(status: .notDetermined, hasEligibleEvents: true))
    }

    func testPermissionDemandDropsObsoleteAndAlreadyDecidedRequests() {
        var demand = ReminderPermissionDemand()
        demand.merge(true)
        XCTAssertFalse(demand.consume(status: .notDetermined, hasEligibleEvents: false))
        XCTAssertFalse(demand.pending)
        demand.merge(true)
        XCTAssertFalse(demand.consume(status: .denied, hasEligibleEvents: true))
        XCTAssertFalse(demand.pending)
        demand.merge(true)
        XCTAssertFalse(demand.consume(status: .authorized, hasEligibleEvents: true))
    }

    @MainActor func testCancelledSettingsReadDoesNotPromptForDeletedReminder() async throws {
        let client = FakeReminderNotificationCenter()
        client.authorization = .notDetermined
        client.holdNextStatus = true
        let paused = expectation(description: "settings read paused")
        client.onStatusPaused = { paused.fulfill() }
        let now = date(2035, 6, 10)
        let scheduler = NotificationScheduler(center: client, defaults: try defaults(), now: { now }, calendar: { self.calendar() })
        scheduler.enqueue([asset(expiry: date(2035, 6, 20))], requestPermission: true)
        await fulfillment(of: [paused], timeout: 2)
        scheduler.enqueue([])
        client.resumeStatus()
        await scheduler.waitForScheduledWorkForTesting()
        XCTAssertEqual(client.authorizationRequests, 0)
        XCTAssertTrue(client.added.isEmpty)
        XCTAssertFalse(scheduler.authorized)
    }

    @MainActor func testRefreshDuringSettingsReadPreservesPermissionDemand() async throws {
        let client = FakeReminderNotificationCenter()
        client.authorization = .notDetermined
        client.holdNextStatus = true
        let paused = expectation(description: "settings read paused")
        client.onStatusPaused = { paused.fulfill() }
        let now = date(2035, 6, 10)
        let item = asset(expiry: date(2035, 6, 20))
        let scheduler = NotificationScheduler(center: client, defaults: try defaults(), now: { now }, calendar: { self.calendar() })
        scheduler.enqueue([item], requestPermission: true)
        await fulfillment(of: [paused], timeout: 2)
        scheduler.enqueue([item])
        client.resumeStatus()
        await scheduler.waitForScheduledWorkForTesting()
        XCTAssertEqual(client.authorizationRequests, 1)
        XCTAssertEqual(client.added.count, 1)
        XCTAssertTrue(scheduler.authorized)
    }

    @MainActor func testInFlightAcceptedAddIsRemovedAfterDeletion() async throws {
        let client = FakeReminderNotificationCenter()
        client.holdNextAdd = true
        let paused = expectation(description: "OS add paused")
        client.onAddPaused = { paused.fulfill() }
        let now = date(2035, 6, 10)
        let item = asset(expiry: date(2035, 6, 20))
        let preferences = try defaults()
        let scheduler = NotificationScheduler(center: client, defaults: preferences, now: { now }, calendar: { self.calendar() })
        scheduler.enqueue([item])
        await fulfillment(of: [paused], timeout: 2)
        scheduler.enqueue([])
        client.resumeAdd()
        await scheduler.waitForScheduledWorkForTesting()
        XCTAssertEqual(client.added.count, 1)
        XCTAssertTrue(client.pending.isEmpty)
        XCTAssertTrue(client.removed.contains(try XCTUnwrap(ReminderPlanner.identifier(for: item))))
        XCTAssertTrue(preferences.dictionary(forKey: NotificationScheduler.historyKey)?.isEmpty ?? true)
    }

    @MainActor func testDeniedPermissionCancelsOnlyAtlasRequests() async throws {
        let client = FakeReminderNotificationCenter()
        client.authorization = .denied
        let now = date(2035, 6, 10)
        let item = asset(expiry: date(2035, 6, 20))
        let identifier = try XCTUnwrap(ReminderPlanner.identifier(for: item))
        client.pending = [request(identifier, fireDate: date(2035, 6, 17, 10)), request("unrelated", fireDate: date(2035, 6, 18))]
        let preferences = try defaults()
        preferences.set([identifier: date(2035, 6, 17, 10).timeIntervalSince1970], forKey: NotificationScheduler.historyKey)
        let scheduler = NotificationScheduler(center: client, defaults: preferences, now: { now }, calendar: { self.calendar() })
        scheduler.enqueue([item], requestPermission: true)
        await scheduler.waitForScheduledWorkForTesting()
        XCTAssertEqual(client.authorizationRequests, 0)
        XCTAssertEqual(client.pending.map(\.identifier), ["unrelated"])
        XCTAssertFalse(client.removed.contains("unrelated"))
        XCTAssertTrue(client.added.isEmpty)
        XCTAssertTrue(preferences.dictionary(forKey: NotificationScheduler.historyKey)?.isEmpty ?? true)
        XCTAssertTrue(scheduler.status.contains("系统通知未允许"))
    }

    @MainActor func testFailedAddDoesNotRecordSuccessAndCanRetry() async throws {
        let client = FakeReminderNotificationCenter()
        client.failAdds = true
        let now = date(2035, 6, 10)
        let item = asset(expiry: date(2035, 6, 20))
        let preferences = try defaults()
        let scheduler = NotificationScheduler(center: client, defaults: preferences, now: { now }, calendar: { self.calendar() })
        scheduler.enqueue([item])
        await scheduler.waitForScheduledWorkForTesting()
        XCTAssertTrue(preferences.dictionary(forKey: NotificationScheduler.historyKey)?.isEmpty ?? true)
        XCTAssertTrue(scheduler.status.contains("未能安排"))
        client.failAdds = false
        scheduler.enqueue([item])
        await scheduler.waitForScheduledWorkForTesting()
        XCTAssertEqual(client.added.count, 1)
        XCTAssertEqual(preferences.dictionary(forKey: NotificationScheduler.historyKey)?.count, 1)
        XCTAssertFalse(client.added[0].content.body.contains(item.name))
    }

    @MainActor func testSchedulerRepeatedForegroundDoesNotAddAgain() async throws {
        let client = FakeReminderNotificationCenter()
        var clock = date(2035, 6, 10, 11)
        let item = asset(expiry: date(2035, 6, 11))
        let scheduler = NotificationScheduler(center: client, defaults: try defaults(), now: { clock }, calendar: { self.calendar() })
        scheduler.enqueue([item])
        await scheduler.waitForScheduledWorkForTesting()
        scheduler.enqueue([item])
        await scheduler.waitForScheduledWorkForTesting()
        XCTAssertEqual(client.added.count, 1)
        clock = clock.addingTimeInterval(61)
        client.pending = [] // Simulate OS removal after the one-shot request's fire time.
        scheduler.enqueue([item])
        await scheduler.waitForScheduledWorkForTesting()
        XCTAssertEqual(client.added.count, 1)
        XCTAssertTrue(client.pending.isEmpty)
    }

    @MainActor func testSchedulerDateChangeAndDisableCancelOldRequests() async throws {
        let client = FakeReminderNotificationCenter()
        let now = date(2035, 6, 10)
        var item = asset(expiry: date(2035, 6, 20))
        let oldID = try XCTUnwrap(ReminderPlanner.identifier(for: item))
        let scheduler = NotificationScheduler(center: client, defaults: try defaults(), now: { now }, calendar: { self.calendar() })
        scheduler.enqueue([item])
        await scheduler.waitForScheduledWorkForTesting()
        item.expiry = date(2035, 6, 21)
        let newID = try XCTUnwrap(ReminderPlanner.identifier(for: item))
        scheduler.enqueue([item])
        await scheduler.waitForScheduledWorkForTesting()
        XCTAssertEqual(client.pending.map(\.identifier), [newID])
        XCTAssertTrue(client.removed.contains(oldID))
        item.expiryEnabled = false
        scheduler.enqueue([item])
        await scheduler.waitForScheduledWorkForTesting()
        XCTAssertTrue(client.pending.isEmpty)
        XCTAssertTrue(client.removed.contains(newID))
    }

    @MainActor func testSchedulerPreservesNonGregorianCalendarInTrigger() async throws {
        let client = FakeReminderNotificationCenter()
        let now = date(2035, 6, 10)
        var buddhist = Calendar(identifier: .buddhist)
        buddhist.timeZone = TimeZone(identifier: "UTC")!
        let scheduler = NotificationScheduler(center: client, defaults: try defaults(), now: { now }, calendar: { buddhist })
        scheduler.enqueue([asset(expiry: date(2035, 6, 20))])
        await scheduler.waitForScheduledWorkForTesting()
        let trigger = try XCTUnwrap(client.added.first?.trigger as? UNCalendarNotificationTrigger)
        XCTAssertEqual(trigger.dateComponents.calendar?.identifier, .buddhist)
        XCTAssertEqual(buddhist.date(from: trigger.dateComponents), date(2035, 6, 17, 10))
    }

    @MainActor func testSchedulerCapacityPreservesUnrelatedRequests() async throws {
        let client = FakeReminderNotificationCenter()
        let now = date(2035, 6, 10)
        client.pending = [request("other-a", fireDate: date(2035, 7, 1)), request("other-b", fireDate: date(2035, 7, 2))]
        let items = (0..<70).map { day in asset(expiry: calendar().date(byAdding: .day, value: day + 5, to: now)!) }
        let scheduler = NotificationScheduler(center: client, defaults: try defaults(), now: { now }, calendar: { self.calendar() })
        scheduler.enqueue(Array(items.reversed()))
        await scheduler.waitForScheduledWorkForTesting()
        XCTAssertEqual(client.pending.count, 64)
        XCTAssertEqual(client.added.count, 62)
        XCTAssertEqual(client.added.map(\.identifier), items.prefix(62).compactMap { ReminderPlanner.identifier(for: $0) })
        XCTAssertFalse(client.removed.contains("other-a"))
        XCTAssertFalse(client.removed.contains("other-b"))
    }

    @MainActor func testExplicitPermissionRequestWithoutEventsExplainsWhyItDidNotPrompt() async throws {
        let client = FakeReminderNotificationCenter()
        client.authorization = .notDetermined
        let now = date(2035, 6, 10)
        let scheduler = NotificationScheduler(center: client, defaults: try defaults(), now: { now }, calendar: { self.calendar() })
        scheduler.enqueue([], requestPermission: true)
        await scheduler.waitForScheduledWorkForTesting()
        XCTAssertEqual(client.authorizationRequests, 0)
        XCTAssertTrue(scheduler.status.contains("暂无可提醒的到期记录"))
    }

    @MainActor func testPermissionFailureIsVisibleWithoutSuccessHistory() async throws {
        let client = FakeReminderNotificationCenter()
        client.authorization = .notDetermined
        client.failAuthorization = true
        let now = date(2035, 6, 10)
        let preferences = try defaults()
        let scheduler = NotificationScheduler(center: client, defaults: preferences, now: { now }, calendar: { self.calendar() })
        scheduler.enqueue([asset(expiry: date(2035, 6, 20))], requestPermission: true)
        await scheduler.waitForScheduledWorkForTesting()
        XCTAssertEqual(client.authorizationRequests, 1)
        XCTAssertTrue(client.added.isEmpty)
        XCTAssertTrue(preferences.dictionary(forKey: NotificationScheduler.historyKey)?.isEmpty ?? true)
        XCTAssertTrue(scheduler.status.contains("无法请求通知权限"))
    }
}

@MainActor
private final class FakeReminderNotificationCenter: ReminderNotificationCenter {
    enum Failure: Error { case unavailable }
    var authorization: UNAuthorizationStatus = .authorized
    var authorizationRequests = 0
    var pending: [UNNotificationRequest] = []
    var added: [UNNotificationRequest] = []
    var removed: [String] = []
    var failAdds = false
    var failAuthorization = false
    var holdNextStatus = false
    var holdNextAdd = false
    var onStatusPaused: (() -> Void)?
    var onAddPaused: (() -> Void)?
    private var statusContinuation: CheckedContinuation<UNAuthorizationStatus, Never>?
    private var addContinuation: CheckedContinuation<Void, Never>?

    func authorizationStatus() async -> UNAuthorizationStatus {
        if holdNextStatus {
            holdNextStatus = false
            return await withCheckedContinuation { continuation in
                statusContinuation = continuation
                onStatusPaused?()
            }
        }
        return authorization
    }

    func resumeStatus() {
        holdNextStatus = false
        statusContinuation?.resume(returning: authorization)
        statusContinuation = nil
    }

    func requestAuthorization() async throws {
        authorizationRequests += 1
        if failAuthorization { throw Failure.unavailable }
        authorization = .authorized
    }

    func pendingRequests() async -> [UNNotificationRequest] { pending }

    func add(_ request: UNNotificationRequest) async throws {
        if holdNextAdd {
            holdNextAdd = false
            await withCheckedContinuation { continuation in
                addContinuation = continuation
                onAddPaused?()
            }
        }
        if failAdds { throw Failure.unavailable }
        // Like the OS callback, this may complete successfully after task cancellation.
        added.append(request)
        pending.removeAll { $0.identifier == request.identifier }
        pending.append(request)
    }

    func resumeAdd() {
        holdNextAdd = false
        addContinuation?.resume(returning: ())
        addContinuation = nil
    }

    func removePending(identifiers: [String]) {
        removed.append(contentsOf: identifiers)
        let removedIDs = Set(identifiers)
        pending.removeAll { removedIDs.contains($0.identifier) }
    }
}
