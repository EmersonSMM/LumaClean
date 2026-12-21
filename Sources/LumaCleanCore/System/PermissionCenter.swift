import Foundation

public enum PermissionState: Equatable {
    case granted, denied, notDetermined, notRequired
    /// macOS no permite saberlo sin intentar la operación.
    case unknown
}

public enum AppPermission: String, CaseIterable {
    case fullDiskAccess, appManagement, administrator
}

/// Funciones de la app, para pedir a cada una solo lo suyo.
public enum AppFeature: CaseIterable {
    case dashboard, smartScan, uninstaller, largeFiles, duplicates, diskAnalyzer,
         privacy, shredder, emptyTrash, toolkit, history, settings
}

public struct PermissionNeed: Equatable {
    public let permission: AppPermission
    /// Qué se pierde sin el permiso; la función sigue operando en modo parcial.
    public let withoutIt: String
}

/// Matriz función → permiso. No consulta nada protegido: recibe el estado ya comprobado.
public enum PermissionCenter {
    public static func needs(for feature: AppFeature) -> [PermissionNeed] {
        func disk(_ text: String) -> [PermissionNeed] { [PermissionNeed(permission: .fullDiskAccess, withoutIt: text)] }
        switch feature {
        case .smartScan: return disk("Sin Acceso total al disco no se incluyen la Papelera, los adjuntos de Mail ni la caché de Safari.")
        case .privacy: return disk("Sin Acceso total al disco no se pueden revisar las cookies ni el historial de Safari. Los demás navegadores sí.")
        case .uninstaller: return disk("Sin Acceso total al disco pueden quedar sin detectar datos de la app en Contenedores.")
        case .diskAnalyzer: return disk("Sin Acceso total al disco algunas carpetas protegidas aparecen sin tamaño.")
        case .emptyTrash: return disk("macOS no permite leer ni vaciar la Papelera sin Acceso total al disco.")
        // Para Escritorio, Documentos, Descargas y discos externos macOS pregunta al usarlos.
        case .dashboard, .largeFiles, .duplicates, .shredder, .toolkit, .history, .settings: return []
        }
    }

    public static func diskState(_ report: DiskAccessReport.State) -> PermissionState {
        switch report {
        case .available: return .granted
        case .partial: return .denied
        case .unknown: return .unknown
        }
    }

    /// Permisos que la función aprovecharía y no constan como concedidos.
    public static func missing(for feature: AppFeature, disk: PermissionState) -> [PermissionNeed] {
        needs(for: feature).filter { $0.permission == .fullDiskAccess && disk != .granted && disk != .notRequired }
    }

    /// Leer las papeleras sin que el usuario lo pida puede abrir diálogos sin contexto.
    public static func mayReadTrashInBackground(onboardingDone: Bool, disk: PermissionState) -> Bool {
        onboardingDone && disk == .granted
    }
}
