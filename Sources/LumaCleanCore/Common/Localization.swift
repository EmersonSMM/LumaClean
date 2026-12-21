import Foundation

/// Sistema de internacionalización bilingüe (Español / Inglés)
public enum LumaStrings {
    private static var currentLang: String {
        SettingsManager.shared.settings.language
    }
    
    public static func tr(_ key: String) -> String {
        let isEs = currentLang == "es"
        switch key {
        // Pestañas y Navegación
        case "tab_smart_scan": return isEs ? "Smart Scan" : "Smart Scan"
        case "tab_flash_clean": return isEs ? "Limpieza Rápida" : "Flash Clean"
        case "tab_uninstaller": return isEs ? "Desinstalador" : "App Uninstaller"
        case "tab_large_files": return isEs ? "Archivos Grandes" : "Large Files"
        case "tab_duplicates": return isEs ? "Duplicados" : "Duplicates"
        case "tab_startup": return isEs ? "Inicio" : "Startup Items"
        case "tab_disk_analyzer": return isEs ? "Analizador de Disco" : "Disk Analyzer"
        case "tab_privacy": return isEs ? "Privacidad Web" : "Web Privacy"
        case "tab_shredder": return isEs ? "Triturador" : "File Shredder"
        case "tab_toolkit": return isEs ? "Herramientas" : "Toolkit"
        case "tab_history": return isEs ? "Historial de Limpieza" : "Cleaning History"
        case "tab_settings": return isEs ? "Ajustes y Auditoría" : "Settings & Logs"
            
        // Botones Comunes
        case "btn_scan": return isEs ? "Escanear" : "Scan"
        case "btn_rescan": return isEs ? "Re-escanear" : "Re-scan"
        case "btn_clean_now": return isEs ? "Limpiar Ahora" : "Clean Now"
        case "btn_delete_selected": return isEs ? "Eliminar Seleccionados" : "Delete Selected"
        case "btn_cancel": return isEs ? "Cancelar" : "Cancel"
        case "btn_reveal": return isEs ? "Mostrar en Finder" : "Reveal in Finder"
        case "btn_uninstall": return isEs ? "Desinstalar Completamente" : "Uninstall Completely"
        case "btn_clean_cache_only": return isEs ? "Limpiar solo Caché" : "Clean Cache Only"
        case "btn_empty_trash": return isEs ? "Vaciar Papelera" : "Empty Trash"
        case "btn_free_ram": return isEs ? "Liberar Memoria RAM" : "Free RAM Memory"
        case "btn_export_csv": return isEs ? "Exportar a CSV" : "Export to CSV"
        case "btn_open_app": return isEs ? "Abrir LumaClean" : "Open LumaClean"
        case "btn_quit": return isEs ? "Salir por Completo" : "Quit Completely"
            
        // Modos y Avisos
        case "dry_run_badge": return isEs ? "MODO SIMULACIÓN ACTIVO" : "SIMULATION MODE ACTIVE"
        case "dry_run_desc": return isEs ? "No se modificarán archivos reales en disco" : "No real files will be changed on disk"
        case "fda_banner_title": return isEs ? "Acceso Total al Disco no otorgado" : "Full Disk Access not granted"
        case "fda_banner_desc": return isEs ? "Otorga el permiso en Ajustes de macOS para limpiar correo y cachés protegidas." : "Grant permission in macOS Settings to clean mail and protected caches."
        case "fda_btn": return isEs ? "Abrir Ajustes" : "Open Settings"
        case "trash_notice": return isEs ? "Los archivos se enviaron a la Papelera. El espacio se liberará al vaciarla." : "Files were moved to Trash. Space will be reclaimed upon emptying it."
            
        // RAM y Procesos
        case "ram_report_title": return isEs ? "Reporte de Optimización de Memoria" : "Memory Optimization Report"
        case "ram_freed_total": return isEs ? "RAM Total Liberada" : "Total RAM Freed"
        case "ram_before_after": return isEs ? "Memoria usada antes vs después" : "Memory used before vs after"
        case "processes_closed": return isEs ? "Procesos Cerrados" : "Closed Processes"
        case "processes_failed": return isEs ? "Procesos Protegidos (no cerrados)" : "Protected Processes (not closed)"
            
        // Duplicados
        case "dup_strategy": return isEs ? "Sugerencia Inteligente:" : "Smart Suggestion:"
        case "dup_hash": return isEs ? "Huella de Contenido:" : "Content Fingerprint:"
            
        default: return key
        }
    }
}
