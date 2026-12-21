import Foundation

/// Representa una categoría de archivo o elemento analizado
public enum CleanerCategory: String, CaseIterable, Identifiable, Codable {
    case userCaches = "Cachés de Usuario"
    case systemLogs = "Registros del Sistema"
    case trash = "Papelera"
    case xcodeJunk = "Basura de Xcode"
    case mailDownloads = "Descargas de Correo"
    case browserCaches = "Cachés de Navegadores"
    
    public var id: String { rawValue }
    
    public var iconName: String {
        switch self {
        case .userCaches: return "externaldrive.badge.timemachine"
        case .systemLogs: return "doc.text.magnifyingglass"
        case .trash: return "trash"
        case .xcodeJunk: return "hammer"
        case .mailDownloads: return "envelope.open"
        case .browserCaches: return "globe"
        }
    }
    
    public var description: String {
        switch self {
        case .userCaches:
            return "Archivos temporales generados por tus aplicaciones para acelerar su carga."
        case .systemLogs:
            return "Archivos de registro y reportes de diagnóstico antiguos que consumen espacio."
        case .trash:
            return "Archivos eliminados que aún residen en la papelera ocupando almacenamiento."
        case .xcodeJunk:
            return "Datos derivados (DerivedData), archivos de compilación y soporte de simuladores."
        case .mailDownloads:
            return "Archivos adjuntos descargados localmente por clientes de correo electrónico."
        case .browserCaches:
            return "Cachés e historiales web temporales de navegadores como Safari y Chrome."
        }
    }
}

/// Representa un archivo individual encontrado en el escaneo
public struct ScannedFileItem: Identifiable, Hashable {
    public let id: UUID
    public let url: URL
    public let name: String
    public let size: Int64
    public let category: CleanerCategory
    public var isSelected: Bool
    
    public init(url: URL, size: Int64, category: CleanerCategory, isSelected: Bool = true) {
        self.id = UUID()
        self.url = url
        self.name = url.lastPathComponent
        self.size = size
        self.category = category
        self.isSelected = isSelected
    }
    
    public var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
    }
}

/// Grupo de elementos dentro de una categoría de escaneo
public struct ScannedCategoryGroup: Identifiable {
    public let category: CleanerCategory
    public var items: [ScannedFileItem]
    public var isSelected: Bool
    
    public var id: String { category.rawValue }
    
    public init(category: CleanerCategory, items: [ScannedFileItem], isSelected: Bool = true) {
        self.category = category
        self.items = items
        self.isSelected = isSelected
    }
    
    public var totalSize: Int64 {
        items.reduce(0) { $0 + $1.size }
    }
    
    public var selectedSize: Int64 {
        items.filter { $0.isSelected }.reduce(0) { $0 + $1.size }
    }
    
    public var formattedTotalSize: String {
        ByteCountFormatter.string(fromByteCount: totalSize, countStyle: .file)
    }
}

/// Utilidades de formateo para toda la aplicación
public enum FormatUtils {
    public static func formatBytes(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}
