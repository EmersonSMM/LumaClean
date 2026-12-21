import SwiftUI
import AppKit

public struct FDAOnboardingBanner: View {
    @ObservedObject var viewModel: LumaCleanViewModel
    @ObservedObject var theme = AppTheme.shared
    
    public init(viewModel: LumaCleanViewModel) {
        self.viewModel = viewModel
    }
    
    public var body: some View {
        if let need = viewModel.missingPermissions.first, !viewModel.dismissedPermissionBanners.contains(viewModel.selectedTab) {
            HStack(spacing: 12) {
                Image(systemName: "lock.shield.fill")
                    .foregroundColor(theme.statusWarning)
                    .font(.system(size: 18))

                VStack(alignment: .leading, spacing: 1) {
                    Text("Falta un permiso opcional")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(theme.textPrimary)
                    Text(need.withoutIt + (viewModel.isInstalledInApplications ? "" : " Esta copia no está en /Applications; macOS puede no conservar el permiso entre aperturas."))
                        .font(.system(size: 11))
                        .foregroundColor(theme.textMuted)
                        .lineLimit(2)
                }

                Spacer(minLength: 12)

                Button("Conceder acceso") {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") {
                        NSWorkspace.shared.open(url)
                    }
                }
                .buttonStyle(LumaPrimaryButtonStyle(tint: theme.accentViolet))
                .fixedSize()

                Menu {
                    Button("Ya lo concedí: comprobar") { viewModel.refreshPermissions() }
                    Button("Ver diagnóstico") { viewModel.showDiskAccessDetails() }
                    Divider()
                    Button("Continuar sin él") { viewModel.dismissedPermissionBanners.insert(viewModel.selectedTab) }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.system(size: 16))
                        .foregroundColor(theme.textSecondary)
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .accessibilityLabel("Más opciones de permisos")
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(theme.statusWarning.opacity(0.12))
            .overlay(
                Rectangle()
                    .frame(height: 1)
                    .foregroundColor(theme.statusWarning.opacity(0.3)),
                alignment: .bottom
            )
        }
    }
}

public struct ConfirmationModalView: View {
    @ObservedObject var viewModel: LumaCleanViewModel
    @ObservedObject var theme = AppTheme.shared
    
    public init(viewModel: LumaCleanViewModel) {
        self.viewModel = viewModel
    }
    
    public var body: some View {
        VStack(spacing: 20) {
            HStack {
                Image(systemName: viewModel.dryRunMode ? "play.circle.fill" : "exclamationmark.triangle.fill")
                    .font(.system(size: 28))
                    .foregroundColor(viewModel.dryRunMode ? theme.accentLilac : theme.statusWarning)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(viewModel.confirmActionTitle)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(theme.textPrimary)
                    Text(viewModel.dryRunMode ? "Modo Simulación activo: No se alterarán archivos" : "Por favor, confirma la siguiente operación:")
                        .font(.system(size: 12))
                        .foregroundColor(theme.textSecondary)
                }
                Spacer()
            }
            
            VStack(spacing: 8) {
                Text("\(viewModel.confirmItemCount) elementos · \(ByteCountFormatter.string(fromByteCount: viewModel.confirmSizeBytes, countStyle: .file))")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundColor(theme.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.bottom, 4)
                HStack {
                    Text("Elementos a procesar:")
                        .font(.system(size: 13))
                        .foregroundColor(theme.textSecondary)
                    Spacer()
                    Text("\(viewModel.confirmItemCount) archivos")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(theme.textPrimary)
                }
                
                HStack {
                    Text("Espacio total:")
                        .font(.system(size: 13))
                        .foregroundColor(theme.textSecondary)
                    Spacer()
                    Text(ByteCountFormatter.string(fromByteCount: viewModel.confirmSizeBytes, countStyle: .file))
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(theme.accentLilac)
                }
                
                HStack {
                    Text("Destino:")
                        .font(.system(size: 13))
                        .foregroundColor(theme.textSecondary)
                    Spacer()
                    Text(viewModel.dryRunMode ? "Simulado (Registro local)" : (viewModel.confirmPermanentOverride ? "Borrado permanente (no pasa por la Papelera)" : (viewModel.useTrash ? "Papelera de macOS" : "Borrado Inmediato y Permanente")))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(viewModel.dryRunMode ? theme.accentLilac : (viewModel.useTrash ? theme.accentLilac : theme.statusDanger))
                }
            }
            .padding(14)
            .background(theme.backgroundCard)
            .cornerRadius(8)
            
            if !viewModel.confirmPaths.isEmpty {
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(viewModel.confirmPaths.prefix(5), id: \.self) { path in
                        Text(path).lineLimit(1).truncationMode(.middle)
                    }
                    if viewModel.confirmPaths.count > 5 { Text("… y \(viewModel.confirmPaths.count - 5) más") }
                }
                .font(.system(size: 10, design: .monospaced))
                .foregroundColor(theme.textMuted)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            if (!viewModel.useTrash || viewModel.confirmPermanentOverride) && !viewModel.dryRunMode {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.octagon.fill")
                        .foregroundColor(theme.statusDanger)
                        .font(.system(size: 14))
                    Text("Acción irreversible: Los elementos serán purgados directamente del sistema de archivos sin posibilidad de recuperación.")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(theme.statusDanger)
                }
                .padding(10)
                .background(theme.statusDanger.opacity(0.12))
                .cornerRadius(6)
            }
            
            if viewModel.confirmSizeBytes >= Int64(viewModel.confirmThresholdGB) * 1_073_741_824 {
                HStack(spacing: 8) {
                    Image(systemName: "flame.fill")
                        .foregroundColor(theme.statusWarning)
                        .font(.system(size: 14))
                    Text("Advertencia: Esta operación supera el umbral configurado de \(viewModel.confirmThresholdGB) GB.")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(theme.statusWarning)
                }
                .padding(10)
                .background(theme.statusWarning.opacity(0.12))
                .cornerRadius(6)
            }
            
            HStack(spacing: 12) {
                Button("Cancelar") {
                    viewModel.showConfirmModal = false
                }
                .buttonStyle(LumaSecondaryButtonStyle())
                .keyboardShortcut(.cancelAction)
                
                Spacer()
                
                Button(action: {
                    viewModel.showConfirmModal = false
                    viewModel.onConfirmAction?()
                }) {
                    Text(viewModel.dryRunMode ? "Ejecutar Simulación" : (viewModel.confirmPermanentOverride ? "Confirmar borrado permanente" : (viewModel.useTrash ? "Mover a la Papelera" : "Purgar Definitivamente")))
                        .font(.system(size: 13, weight: .bold))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 6)
                }
                .buttonStyle(LumaPrimaryButtonStyle(tint: viewModel.dryRunMode ? theme.accentViolet : (viewModel.useTrash ? theme.accentViolet : theme.statusDanger)))
            }
        }
        .padding(24)
        .frame(width: 460)
        .background(theme.backgroundSecondary)
        .cornerRadius(12)
    }
}

public struct ScanStatusBanner: View {
    @ObservedObject var viewModel: LumaCleanViewModel
    @ObservedObject var theme = AppTheme.shared
    @State private var expanded = false

    /// Agrupa las rutas sin leer por zona (p. ej. «~/Library/Containers») para no mostrar cientos de líneas.
    private var groupedIssues: [(zone: String, count: Int)] {
        let home = NSHomeDirectory()
        var counts: [String: Int] = [:]
        for issue in viewModel.currentScanIssues {
            var path = issue.path
            if path.hasPrefix("/System/Volumes/Data") { path = String(path.dropFirst("/System/Volumes/Data".count)) }
            if path.hasPrefix(home) { path = "~" + path.dropFirst(home.count) }
            let parts = path.split(separator: "/").map(String.init)
            let depth = path.hasPrefix("~") ? (parts.count > 1 && parts[1] == "Library" ? 3 : 2) : 3
            let zone = (path.hasPrefix("~") ? "" : "/") + parts.prefix(depth).joined(separator: "/")
            counts[zone, default: 0] += 1
        }
        return counts.map { (zone: $0.key, count: $0.value) }.sorted { $0.count > $1.count }
    }

    public var body: some View {
        if let summary = viewModel.scanSummaries[viewModel.selectedTab] {
            let partial = !viewModel.currentScanIssues.isEmpty
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: partial ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                        .foregroundColor(partial ? theme.statusWarning : theme.statusSuccess)
                    Text(summary)
                        .font(.system(size: 12))
                        .foregroundColor(theme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 8)
                    if partial {
                        Button(expanded ? "Ocultar detalle" : "Ver detalle (\(viewModel.currentScanIssues.count))") { expanded.toggle() }
                            .buttonStyle(LumaSecondaryButtonStyle())
                        if viewModel.missingPermissions.isEmpty {
                            Button("Revisar permisos") { viewModel.openSystemSettings(for: "fda") }
                                .buttonStyle(LumaSecondaryButtonStyle())
                        }
                    }
                }
                if partial && expanded {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 5) {
                            ForEach(groupedIssues, id: \.zone) { group in
                                HStack(spacing: 8) {
                                    Text(group.zone)
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundColor(theme.textPrimary)
                                    Spacer()
                                    Text(group.count == 1 ? "1 carpeta" : "\(group.count) carpetas")
                                        .font(.system(size: 11))
                                        .foregroundColor(theme.textMuted)
                                }
                            }
                            Text("Las carpetas de aplicaciones (Containers) y de otros usuarios se leen al conceder Acceso total al disco. Las del sistema, protegidas por macOS, no se pueden leer nunca y no cuentan aquí.")
                                .font(.system(size: 11))
                                .foregroundColor(theme.textMuted)
                                .padding(.top, 4)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxHeight: 160)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background((partial ? theme.statusWarning : theme.statusSuccess).opacity(0.10))
        }
    }
}
