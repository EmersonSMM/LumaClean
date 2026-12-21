import Foundation
import ServiceManagement

/// Servicio nativo de gestión de arranque automático con el sistema usando SMAppService (macOS 13+)
public final class LoginItemService {
    public static let shared = LoginItemService()
    
    public init() {}
    
    /// Comprueba el estado real registrado en el sistema operativo
    public var isEnabledInSystem: Bool {
        if #available(macOS 13.0, *) {
            let status = SMAppService.mainApp.status
            return status == .enabled
        } else {
            return false
        }
    }
    
    /// Habilita el inicio con el sistema
    public func enable() -> (success: Bool, message: String) {
        if #available(macOS 13.0, *) {
            do {
                if SMAppService.mainApp.status == .enabled {
                    return (true, "Ya está configurado para iniciar con el sistema.")
                }
                try SMAppService.mainApp.register()
                guard SMAppService.mainApp.status == .enabled else {
                    return (false, "El registro necesita aprobación en Ajustes del Sistema > General > Ítems de inicio.")
                }
                return (true, "Inicio con el sistema activado correctamente.")
            } catch {
                return (false, "Error al registrar servicio de inicio: \(error.localizedDescription)")
            }
        } else {
            return (false, "Requiere macOS 13.0 o superior")
        }
    }
    
    /// Deshabilita el inicio con el sistema
    public func disable() -> (success: Bool, message: String) {
        if #available(macOS 13.0, *) {
            do {
                try SMAppService.mainApp.unregister()
                guard SMAppService.mainApp.status != .enabled else { return (false, "macOS no confirmó la desactivación") }
                return (true, "Inicio con el sistema desactivado correctamente.")
            } catch {
                return (false, "Error al desregistrar servicio de inicio: \(error.localizedDescription)")
            }
        } else {
            return (false, "Requiere macOS 13.0 o superior")
        }
    }
}
