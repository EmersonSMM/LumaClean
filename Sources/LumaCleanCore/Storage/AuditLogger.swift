import Foundation

/// Entrada individual de archivo registrado en la auditoría
public struct AuditLogEntry: Identifiable, Codable {
    public let id: UUID
    public let timestamp: Date
    public let module: String
    public let filePath: String
    public let sizeBytes: Int64
    public let action: String
    public let success: Bool
    public let message: String?
    
    public init(
        module: String,
        filePath: String,
        sizeBytes: Int64,
        action: String,
        success: Bool,
        message: String? = nil,
        timestamp: Date = Date()
    ) {
        self.id = UUID()
        self.timestamp = timestamp
        self.module = module
        self.filePath = filePath
        self.sizeBytes = sizeBytes
        self.action = action
        self.success = success
        self.message = message
    }
    
    public var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: sizeBytes, countStyle: .file)
    }
    
    public var formattedDate: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .short
        formatter.timeStyle = .medium
        return formatter.string(from: timestamp)
    }
}

/// Sesión agrupada de una operación de limpieza (Versión 2 - Historial Agrupado)
public struct AuditSession: Identifiable, Codable {
    public let id: UUID
    public let timestamp: Date
    public let title: String
    public let module: String
    public let totalSizeBytes: Int64
    public let fileCount: Int
    public let action: String
    public let categoryBreakdown: [String: Int64]
    public let items: [AuditLogEntry]
    public let errors: [String]
    
    public init(
        module: String,
        action: String,
        totalSizeBytes: Int64,
        fileCount: Int,
        categoryBreakdown: [String: Int64] = [:],
        items: [AuditLogEntry] = [],
        errors: [String] = [],
        timestamp: Date = Date()
    ) {
        self.id = UUID()
        self.timestamp = timestamp
        self.module = module
        self.action = action
        self.totalSizeBytes = totalSizeBytes
        self.fileCount = fileCount
        self.categoryBreakdown = categoryBreakdown
        self.items = items
        self.errors = errors
        
        let f = DateFormatter()
        f.locale = Locale(identifier: "es_ES")
        f.dateFormat = "d 'de' MMM yyyy, HH:mm"
        let dateStr = f.string(from: timestamp)
        let formattedSize = ByteCountFormatter.string(fromByteCount: totalSizeBytes, countStyle: .file)
        self.title = "\(action) (\(module)) – \(dateStr) – \(formattedSize), \(fileCount) archivos"
    }
    
    public var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: totalSizeBytes, countStyle: .file)
    }
    
    public var formattedDate: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "es_ES")
        f.dateStyle = .medium
        f.timeStyle = .short
        return f.string(from: timestamp)
    }
    
    public var dayString: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "es_ES")
        f.dateStyle = .full
        f.timeStyle = .none
        return f.string(from: timestamp)
    }
}

/// Gestor central de auditoría con agrupación inteligente por operación y día
public final class AuditLogger {
    public static let shared = AuditLogger()
    
    private let fileManager = FileManager.default
    private let logURL: URL
    private let sessionsURL: URL
    private let lock = NSLock()
    
    public private(set) var entries: [AuditLogEntry] = []
    public private(set) var sessions: [AuditSession] = []
    
    private init() {
        let appSupport = ProcessInfo.processInfo.environment["LUMACLEAN_DATA_DIRECTORY"]
            .map { URL(fileURLWithPath: $0, isDirectory: true) }
            ?? fileManager.homeDirectoryForCurrentUser
                .appendingPathComponent("Library/Application Support/LumaClean", isDirectory: true)
        
        try? fileManager.createDirectory(at: appSupport, withIntermediateDirectories: true)
        self.logURL = appSupport.appendingPathComponent("audit_log.json")
        self.sessionsURL = appSupport.appendingPathComponent("audit_sessions.json")
        load()
    }
    
    /// Registra una sesión de operación completa agrupada (V2)
    public func logSession(
        module: String,
        action: String,
        totalBytes: Int64,
        items: [AuditLogEntry],
        errors: [String] = [],
        categoryBreakdown: [String: Int64] = [:]
    ) {
        lock.lock()
        defer { lock.unlock() }
        
        let session = AuditSession(
            module: module,
            action: action,
            totalSizeBytes: totalBytes,
            fileCount: items.count,
            categoryBreakdown: categoryBreakdown,
            items: items,
            errors: errors
        )
        sessions.insert(session, at: 0)
        
        // También insertar en lista plana para compatibilidad
        for item in items {
            entries.insert(item, at: 0)
        }
        
        if sessions.count > 200 {
            sessions = Array(sessions.prefix(200))
        }
        if entries.count > 1000 {
            entries = Array(entries.prefix(1000))
        }
        
        save()
    }
    
    /// Registro individual para acciones unitarias
    public func log(
        module: String,
        filePath: String,
        sizeBytes: Int64,
        action: String,
        success: Bool,
        message: String? = nil
    ) {
        lock.lock()
        defer { lock.unlock() }
        
        let entry = AuditLogEntry(
            module: module,
            filePath: filePath,
            sizeBytes: sizeBytes,
            action: action,
            success: success,
            message: message
        )
        entries.insert(entry, at: 0)
        
        // Crear una sesión individual si no existe agrupación
        let session = AuditSession(
            module: module,
            action: action,
            totalSizeBytes: sizeBytes,
            fileCount: 1,
            categoryBreakdown: [module: sizeBytes],
            items: [entry],
            errors: success ? [] : [message ?? "Error"]
        )
        sessions.insert(session, at: 0)
        
        if entries.count > 1000 {
            entries = Array(entries.prefix(1000))
        }
        if sessions.count > 200 {
            sessions = Array(sessions.prefix(200))
        }
        
        save()
    }
    
    /// Elimina entradas y sesiones anteriores a N días
    public func purgeOldEntries(olderThanDays days: Int) {
        guard days > 0 else { return }
        lock.lock()
        defer { lock.unlock() }
        
        let cutoff = Date().addingTimeInterval(-Double(days * 86400))
        sessions.removeAll { $0.timestamp < cutoff }
        entries.removeAll { $0.timestamp < cutoff }
        save()
    }
    
    public func clear() {
        lock.lock()
        defer { lock.unlock() }
        entries.removeAll()
        sessions.removeAll()
        save()
    }
    
    /// Tamaño total que ocupa la base de datos de logs en disco
    public var logDatabaseSizeBytes: Int64 {
        let size1 = (try? fileManager.attributesOfItem(atPath: logURL.path)[.size] as? Int64) ?? 0
        let size2 = (try? fileManager.attributesOfItem(atPath: sessionsURL.path)[.size] as? Int64) ?? 0
        return size1 + size2
    }
    
    /// Exporta el historial de auditoría a formato CSV
    public func exportToCSV() -> String {
        lock.lock()
        defer { lock.unlock() }
        
        var csv = "ID,Fecha,Módulo,Ruta,Tamaño(Bytes),TamañoFormateado,Acción,Éxito,Mensaje\n"
        let df = ISO8601DateFormatter()
        
        for entry in entries {
            let safePath = entry.filePath.replacingOccurrences(of: "\"", with: "\"\"")
            let safeMsg = (entry.message ?? "").replacingOccurrences(of: "\"", with: "\"\"")
            let line = "\"\(entry.id.uuidString)\",\"\(df.string(from: entry.timestamp))\",\"\(entry.module)\",\"\(safePath)\",\(entry.sizeBytes),\"\(entry.formattedSize)\",\"\(entry.action)\",\(entry.success),\"\(safeMsg)\"\n"
            csv.append(line)
        }
        
        return csv
    }
    
    private func load() {
        if let data = try? Data(contentsOf: logURL),
           let loaded = try? JSONDecoder().decode([AuditLogEntry].self, from: data) {
            self.entries = loaded
        }
        if let data = try? Data(contentsOf: sessionsURL),
           let loaded = try? JSONDecoder().decode([AuditSession].self, from: data) {
            self.sessions = loaded
        }
    }
    
    private func save() {
        if let data = try? JSONEncoder().encode(entries) {
            try? data.write(to: logURL, options: .atomic)
        }
        if let data = try? JSONEncoder().encode(sessions) {
            try? data.write(to: sessionsURL, options: .atomic)
        }
    }
}
