import Foundation
import Observation
import UserNotifications

/// Shows the "Spot available" notification when a waitlist offer arrives, and remembers
/// which offer the explorer tapped so the app can open the Confirm screen.
///
/// Real push notifications need a server (Cloud Functions + APNs). Instead, `WaitlistStore`
/// listens to the explorer's waitlist entries in Firestore and posts this local notification
/// the moment one of them is offered a spot.
@MainActor
@Observable
final class WaitlistNotifier: NSObject {
    static let shared = WaitlistNotifier()

    /// The waitlist entry whose notification was tapped; `ExplorerTabs` opens its offer.
    var openedEntryId: String?

    private static let entryKey = "waitlistEntryId"

    func requestPermission() async {
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
    }

    /// "A spot opened in Glaze & Paint Night — Sat 14 Nov • 16:00. Confirm within 15 minutes."
    /// `delay` lets the demo lock the phone before the notification arrives.
    func notifySpotAvailable(_ entry: WaitlistEntry, delay: TimeInterval = 1) {
        guard let id = entry.id else { return }
        let content = UNMutableNotificationContent()
        content.title = "A spot opened up!"
        content.body = "\(entry.activityTitle) — \(ProviderDateFormat.session(entry.startDate)). "
            + "Confirm within 15 minutes or it goes to the next person."
        content.sound = .default
        content.userInfo = [Self.entryKey: id]
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, delay), repeats: false)
        let request = UNNotificationRequest(identifier: "waitlist-\(id)", content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request)
    }

    func clear(_ entry: WaitlistEntry) {
        guard let id = entry.id else { return }
        let ids = ["waitlist-\(id)"]
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: ids)
    }
}

extension WaitlistNotifier: UNUserNotificationCenterDelegate {
    /// Show the banner even while PearlHunt is open.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification)
        async -> UNNotificationPresentationOptions {
        [.banner, .sound, .list]
    }

    /// Tapping the notification opens the Confirm within 15 minutes screen.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let entryId = response.notification.request.content.userInfo[Self.entryKey] as? String
        await MainActor.run { self.openedEntryId = entryId }
    }
}
