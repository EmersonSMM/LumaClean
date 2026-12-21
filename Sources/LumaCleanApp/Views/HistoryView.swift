import SwiftUI
import LumaCleanCore

public struct HistoryView: View {
    @ObservedObject var viewModel: LumaCleanViewModel
    @ObservedObject var theme = AppTheme.shared
    
    @State private var selectedFilterModule: String = "Todos"
    @State private var viewMode: HistoryViewMode = .sessions
    @State private var expandedSessionIDs: Set<UUID> = []
    @State private var showConfirmPurge: Bool = false
    @State private var purgeDaysTarget: Int = 30
    
    public enum HistoryViewMode: String, CaseIterable, Identifiable {
        case sessions = "Por Sesiones"
        case flatList = "Lista Detallada"
        public var id: String { rawValue }
    }
    
    public init(viewModel: LumaCleanViewModel) {
        self.viewModel = viewModel
    }
    
    public var availableModules: [String] {
        var mods = ["Todos"]
        let distinct = Set(viewModel.auditSessions.map { $0.module })
        mods.append(contentsOf: distinct.sorted())
        return mods
    }
    
    public var filteredSessions: [AuditSession] {
        viewModel.auditSessions.filter { session in
            // Filtro por módulo
            if selectedFilterModule != "Todos" && session.module != selectedFilterModule {
                return false
            }
            // Filtro por texto de búsqueda
            if !viewModel.historySearchQuery.isEmpty {
                let query = viewModel.historySearchQuery.lowercased()
                let matchTitle = session.title.lowercased().contains(query)
                let matchModule = session.module.lowercased().contains(query)
                let matchAction = session.action.lowercased().contains(query)
                let matchFiles = session.items.contains { $0.filePath.lowercased().contains(query) }
                return matchTitle || matchModule || matchAction || matchFiles
            }
            return true
        }
    }
    
    public var groupedSessionsByDay: [(day: String, sessions: [AuditSession])] {
        let sessions = filteredSessions
        var dict: [String: [AuditSession]] = [:]
        var order: [String] = []
        
        for sess in sessions {
            let day = sess.dayString
            if dict[day] == nil {
                dict[day] = []
                order.append(day)
            }
            dict[day]?.append(sess)
        }
        
        return order.map { day in
            (day: day, sessions: dict[day] ?? [])
        }
    }
    
    public var filteredFlatEntries: [AuditLogEntry] {
        viewModel.auditEntries.filter { entry in
            if selectedFilterModule != "Todos" && entry.module != selectedFilterModule {
                return false
            }
            if !viewModel.historySearchQuery.isEmpty {
                let query = viewModel.historySearchQuery.lowercased()
                return entry.filePath.lowercased().contains(query) ||
                       entry.module.lowercased().contains(query) ||
                       entry.action.lowercased().contains(query)
            }
            return true
        }
    }
    
    public var body: some View {
        VStack(spacing: 0) {
            // Cabecera Principal
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Historial y Auditoría de Limpieza")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(theme.textPrimary)
                    Text("Registro estructurado por sesión y auditoría forense de operaciones en disco")
                        .font(.system(size: 13))
                        .foregroundColor(theme.textSecondary)
                }
                
                Spacer()
                
                // Menú para purgar registros antiguos
                Menu {
                    Button("Purgar registros de más de 30 días") {
                        purgeDaysTarget = 30
                        showConfirmPurge = true
                    }
                    Button("Purgar registros de más de 90 días") {
                        purgeDaysTarget = 90
                        showConfirmPurge = true
                    }
                    Divider()
                    Button("Limpiar todo el historial", role: .destructive) {
                        purgeDaysTarget = 0
                        showConfirmPurge = true
}
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "clock.badge.xmark")
                        Text("Purgar Antiguos")
                    }
                    .font(.system(size: 13, weight: .medium))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(theme.backgroundCard)
                    .foregroundColor(theme.textSecondary)
                    .cornerRadius(8)
                }
                .menuStyle(.borderlessButton)
                
                // Botón Exportar CSV
                Button(action: {
                    exportCSV()
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: "square.and.arrow.up")
                        Text("Exportar CSV")
                    }
                    .font(.system(size: 13, weight: .semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(theme.accentViolet)
                    .foregroundColor(.white)
                    .cornerRadius(8)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 24)
            .padding(.top, 20)
            
            Divider()
                .background(theme.borderSubtle)
                .padding(.top, 14)
            
            // Barra de Filtros, Búsqueda y Modo de Vista
            HStack(spacing: 12) {
                // Buscador
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(theme.textMuted)
                    TextField("Buscar por archivo, ruta o acción...", text: $viewModel.historySearchQuery)
                        .textFieldStyle(.plain)
                    if !viewModel.historySearchQuery.isEmpty {
                        Button(action: { viewModel.historySearchQuery = "" }) {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(theme.textMuted)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(8)
                .background(theme.backgroundCard)
                .cornerRadius(8)
                
                // Filtro por Módulo
                Picker("Módulo:", selection: $selectedFilterModule) {
                    ForEach(availableModules, id: \.self) { mod in
                        Text(mod).tag(mod)
                    }
                }
                .pickerStyle(.menu)
                .frame(width: 170)
                
                // Selector de Modo de Vista
                Picker("", selection: $viewMode) {
                    ForEach(HistoryViewMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 200)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
            
            // Contenido Principal
            if (viewMode == .sessions && filteredSessions.isEmpty) ||
               (viewMode == .flatList && filteredFlatEntries.isEmpty) {
                VStack(spacing: 14) {
                    Spacer()
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.system(size: 48))
                        .foregroundColor(theme.textMuted.opacity(0.6))
                    Text("No hay registros en el historial para los filtros seleccionados")
                        .font(.system(size: 14))
                        .foregroundColor(theme.textMuted)
                    Spacer()
                }
            } else if viewMode == .sessions {
                // Vista Estructurada por Sesiones Agrupadas
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 20) {
                        ForEach(groupedSessionsByDay, id: \.day) { group in
                            VStack(alignment: .leading, spacing: 10) {
                                // Separador de día
                                HStack {
                                    Text(group.day)
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundColor(theme.accentLilac)
                                    Spacer()
                                    Text("\(group.sessions.count) operaciones")
                                        .font(.system(size: 11))
                                        .foregroundColor(theme.textMuted)
                                }
                                .padding(.horizontal, 6)
                                
                                ForEach(group.sessions) { session in
                                    SessionCardView(
                                        session: session,
                                        isExpanded: expandedSessionIDs.contains(session.id),
                                        onToggleExpand: {
                                            if expandedSessionIDs.contains(session.id) {
                                                expandedSessionIDs.remove(session.id)
                                            } else {
                                                expandedSessionIDs.insert(session.id)
                                            }
                                        }
                                    )
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.bottom, 24)
                }
            } else {
                // Vista Plana Detallada
                List {
                    ForEach(filteredFlatEntries) { entry in
                        HStack(spacing: 12) {
                            Circle()
                                .fill(entry.success ? theme.statusSuccess : theme.statusDanger)
                                .frame(width: 8, height: 8)
                            
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 8) {
                                    Text(entry.module)
                                        .font(.system(size: 11, weight: .bold))
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(theme.accentViolet.opacity(0.18))
                                        .foregroundColor(theme.accentLilac)
                                        .cornerRadius(4)
                                    
                                    Text(entry.action)
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundColor(theme.textSecondary)
                                    
                                    Spacer()
                                    
                                    Text(entry.formattedDate)
                                        .font(.system(size: 10))
                                        .foregroundColor(theme.textMuted)
                                }
                                
                                Text(entry.filePath)
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundColor(theme.textPrimary)
                                    .lineLimit(1)
                                
                                if let msg = entry.message, !msg.isEmpty {
                                    Text(msg)
                                        .font(.system(size: 10))
                                        .foregroundColor(theme.textMuted)
                                }
                            }
                            
                            Spacer()
                            
                            Text(entry.formattedSize)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(theme.textSecondary)
                                .frame(width: 80, alignment: .trailing)
                        }
                        .padding(.vertical, 3)
                    }
                }
                .listStyle(.inset)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.backgroundPrimary)
        .onAppear {
            viewModel.loadAuditLogs()
        }
        .alert(isPresented: $showConfirmPurge) {
            Alert(
                title: Text("Purgar Registros Antiguos"),
                message: Text(purgeDaysTarget == 0 ? "¿Deseas eliminar TODO el historial de auditoría? Esta acción no se puede deshacer." : "¿Deseas eliminar definitivamente todos los registros de auditoría anteriores a \(purgeDaysTarget) días? Esta acción no se puede deshacer."),
                primaryButton: .destructive(Text("Purgar")) {
                    if purgeDaysTarget == 0 { viewModel.clearAuditLogs() } else { viewModel.purgeOldHistory(days: purgeDaysTarget) }
                },
                secondaryButton: .cancel(Text("Cancelar"))
            )
        }
    }
    
    private func exportCSV() {
        guard let tempURL = viewModel.exportAuditLogCSV() else { return }
        let savePanel = NSSavePanel()
        savePanel.title = "Exportar Registro de Auditoría a CSV"
        savePanel.nameFieldStringValue = "LumaClean_Audit_\(Int(Date().timeIntervalSince1970)).csv"
        savePanel.allowedContentTypes = [.commaSeparatedText]
        savePanel.canCreateDirectories = true
        
        savePanel.begin { result in
            if result == .OK, let targetURL = savePanel.url {
                try? FileManager.default.copyItem(at: tempURL, to: targetURL)
            }
        }
    }
}

/// Tarjeta individual para una sesión agrupada de limpieza
private struct SessionCardView: View {
    let session: AuditSession
    let isExpanded: Bool
    let onToggleExpand: () -> Void
    @ObservedObject var theme = AppTheme.shared
    
    var moduleIcon: String {
        switch session.module {
        case "Smart Scan": return "sparkles"
        case "Desinstalador": return "trash.circle.fill"
        case "Archivos Grandes": return "doc.badge.arrow.up.fill"
        case "Duplicados": return "square.on.square.fill"
        case "Analizador de Disco": return "chart.pie.fill"
        case "Privacidad Web": return "hand.raised.circle.fill"
        case "Triturador": return "flame.circle.fill"
        case "Optimizador de RAM": return "memorychip"
        case "Papelera": return "trash"
        default: return "cube.fill"
        }
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Cabecera de la Tarjeta (Clicable para expandir/colapsar)
            Button(action: onToggleExpand) {
                HStack(spacing: 12) {
                    Image(systemName: moduleIcon)
                        .font(.system(size: 18))
                        .foregroundColor(theme.accentLilac)
                        .frame(width: 28, height: 28)
                        .background(theme.accentViolet.opacity(0.15))
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                    
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 8) {
                            Text(session.action)
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(theme.textPrimary)
                            
                            Text(session.module)
                                .font(.system(size: 11, weight: .semibold))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(theme.accentViolet.opacity(0.18))
                                .foregroundColor(theme.accentLilac)
                                .cornerRadius(4)
                        }
                        
                        Text(session.formattedDate)
                            .font(.system(size: 11))
                            .foregroundColor(theme.textMuted)
                    }
                    
                    Spacer()
                    
                    // Resumen de la Sesión
                    HStack(spacing: 12) {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.down.circle.fill")
                                .font(.system(size: 12))
                                .foregroundColor(theme.statusSuccess)
                            Text(session.formattedSize)
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(theme.textPrimary)
                        }
                        
                        Text("•")
                            .foregroundColor(theme.textMuted)
                        
                        Text("\(session.fileCount) archivos")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(theme.textSecondary)
                        
                        if !session.errors.isEmpty {
                            Text("\(session.errors.count) omitidos")
                                .font(.system(size: 11, weight: .bold))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(theme.statusDanger.opacity(0.2))
                                .foregroundColor(theme.statusDanger)
                                .cornerRadius(4)
                        }
                    }
                    
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(theme.textMuted)
                        .padding(.leading, 6)
                }
                .padding(14)
                .background(theme.backgroundCard)
            }
            .buttonStyle(.plain)
            
            // Contenido Expandido
            if isExpanded {
                Divider()
                    .background(theme.borderSubtle)
                
                VStack(alignment: .leading, spacing: 12) {
                    // Desglose por categoría si aplica
                    if !session.categoryBreakdown.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Desglose por Categoría:")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(theme.textSecondary)
                            
                            FlowLayout(spacing: 8) {
                                ForEach(session.categoryBreakdown.sorted(by: { $0.value > $1.value }), id: \.key) { cat, size in
                                    HStack(spacing: 4) {
                                        Text(cat)
                                            .font(.system(size: 11, weight: .medium))
                                            .foregroundColor(theme.textPrimary)
                                        Text(ByteCountFormatter.string(fromByteCount: size, countStyle: .file))
                                            .font(.system(size: 11, weight: .bold))
                                            .foregroundColor(theme.accentLilac)
                                    }
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(theme.backgroundPrimary)
                                    .cornerRadius(6)
                                }
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.top, 10)
                    }
                    
                    // Avisos de errores u omisiones
                    if !session.errors.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Advertencias u Omisiones:")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(theme.statusDanger)
                            
                            ForEach(session.errors.prefix(5), id: \.self) { err in
                                Text("• \(err)")
                                    .font(.system(size: 11))
                                    .foregroundColor(theme.statusDanger.opacity(0.9))
                            }
                        }
                        .padding(10)
                        .background(theme.statusDanger.opacity(0.1))
                        .cornerRadius(6)
                        .padding(.horizontal, 14)
                    }
                    
                    // Lista de Archivos de la Sesión
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Detalle de Archivos (\(session.items.count)):")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(theme.textSecondary)
                            .padding(.horizontal, 14)
                        
                        VStack(spacing: 4) {
                            ForEach(session.items.prefix(50)) { item in
                                HStack(spacing: 8) {
                                    Circle()
                                        .fill(item.success ? theme.statusSuccess : theme.statusDanger)
                                        .frame(width: 6, height: 6)
                                    
                                    Text(item.filePath)
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundColor(theme.textPrimary)
                                        .lineLimit(1)
                                    
                                    Spacer()
                                    
                                    Text(item.formattedSize)
                                        .font(.system(size: 11))
                                        .foregroundColor(theme.textSecondary)
                                }
                                .padding(.horizontal, 14)
                                .padding(.vertical, 2)
                            }
                            
                            if session.items.count > 50 {
                                Text("... y \(session.items.count - 50) archivos más.")
                                    .font(.system(size: 11))
                                    .foregroundColor(theme.textMuted)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 4)
                            }
                        }
                    }
                    .padding(.bottom, 12)
                }
                .background(theme.backgroundCard.opacity(0.6))
            }
        }
        .background(theme.backgroundCard)
        .cornerRadius(10)
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(theme.borderSubtle, lineWidth: 1)
        )
    }
}

/// Contenedor de flujo horizontal simple para etiquetas de desglose
private struct FlowLayout: Layout {
    var spacing: CGFloat = 8
    
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 0
        var height: CGFloat = 0
        var currentX: CGFloat = 0
        var currentY: CGFloat = 0
        var maxHeightInRow: CGFloat = 0
        
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX + size.width > width && currentX > 0 {
                currentX = 0
                currentY += maxHeightInRow + spacing
                maxHeightInRow = 0
            }
            maxHeightInRow = max(maxHeightInRow, size.height)
            currentX += size.width + spacing
        }
        height = currentY + maxHeightInRow
        return CGSize(width: width, height: height)
    }
    
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var currentX = bounds.minX
        var currentY = bounds.minY
        var maxHeightInRow: CGFloat = 0
        
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX + size.width > bounds.maxX && currentX > bounds.minX {
                currentX = bounds.minX
                currentY += maxHeightInRow + spacing
                maxHeightInRow = 0
            }
            subview.place(at: CGPoint(x: currentX, y: currentY), proposal: .unspecified)
            maxHeightInRow = max(maxHeightInRow, size.height)
            currentX += size.width + spacing
        }
    }
}
