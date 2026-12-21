import Foundation
import UserNotifications
import LumaCleanCore

@MainActor
final class NotificationService: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationService()
    var onReview: (() -> Void)?
    private var episodes = AlertEpisodeGate()
    private var available: Bool { Bundle.main.bundleURL.pathExtension == "app" }
    private var center: UNUserNotificationCenter { UNUserNotificationCenter.current() }
    func status() async -> (allowed: Bool, text: String) {
        guard available else { return (false, "Requiere ejecutar LumaClean.app") }
        center.delegate = self
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional: return (true, "Permitidas por macOS")
        case .denied: return (false, "Denegadas en macOS; habilítalas en Ajustes > Notificaciones")
        case .notDetermined: return (false, "Permiso pendiente; activa el interruptor para solicitarlo")
        default: return (false, "No disponibles")
        }
    }
    func request() async throws -> Bool {
        guard available else { throw FileOperationError.rejected("Abre el bundle LumaClean.app para autorizar notificaciones") }
        center.delegate = self
        return try await center.requestAuthorization(options: [.alert, .sound])
    }
    func send(id: String, title: String, body: String, review: Bool = false) async throws {
        guard await status().allowed else { return }
        let content = UNMutableNotificationContent()
        content.title = title; content.body = body
        if review { content.userInfo = ["review": true] }
        try await center.add(UNNotificationRequest(identifier: id, content: content, trigger: nil))
    }
    func checkAlerts(memory: LumaMemoryStats, disk: LumaDiskStats, settings: LumaCleanSettings) async throws {
        guard settings.enableNotifications && settings.enableAlerts else { return }
        let lowRAM = memory.usagePercentage * 100 >= Double(settings.alertRamThreshold)
        let lowDisk = disk.freeBytes < Int64(settings.alertDiskThresholdGB) * 1024 * 1024 * 1024
        for (key, critical, title, message) in [
            ("ram", lowRAM, "Memoria RAM alta", "Uso actual: \(Int(memory.usagePercentage * 100))%. Revisa las aplicaciones abiertas."),
            ("disk", lowDisk, "Poco espacio en disco", "Espacio disponible: \(disk.formattedFree). Abre LumaClean para revisar archivos.")
        ] {
            guard episodes.shouldSend(key, critical: critical), await status().allowed else { continue }
            try await send(id: "resource-" + key, title: title, body: message)
            episodes.didSend(key)
        }
    }
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        if response.notification.request.content.userInfo["review"] as? Bool == true {
            await MainActor.run { self.onReview?() }
        }
    }
}
