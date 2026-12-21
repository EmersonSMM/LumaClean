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
                Image(systemName: "exclamationmark.shield.fill")
                    .foregroundColor(theme.statusWarning)
                    .font(.system(size: 16))
                
                VStack(alignment: .leading, spacing: 1) {
                    Text("Resultado parcial sin un permiso opcional")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(theme.textPrimary)
                    Text(need.withoutIt + (viewModel.isInstalledInApplications ? "" : " Esta copia no está en /Applications; macOS puede no conservar el permiso entre aperturas."))
                        .font(.system(size: 11))
                        .foregroundColor(theme.textMuted)
                }
                
                Spacer()
                
                Button("Diagnóstico") { viewModel.showDiskAccessDetails() }
                Button("Continuar sin él") { viewModel.dismissedPermissionBanners.insert(viewModel.selectedTab) }
                Button(action: {
                    viewModel.refreshPermissions()
                }) {
                    Text("Comprobar")
                        .font(.system(size: 11, weight: .medium))
                }
                .buttonStyle(.bordered)
                
                Button(action: {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") {
                        NSWorkspace.shared.open(url)
                    }
                }) {
                    Text("Abrir Ajustes")
                        .font(.system(size: 11, weight: .semibold))
                }
                .buttonStyle(.borderedProminent)
                .tint(theme.accentLilac)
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
                .buttonStyle(.borderedProminent)
                .tint(viewModel.dryRunMode ? theme.accentViolet : (viewModel.useTrash ? theme.accentViolet : theme.statusDanger))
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
    @State private var expanded = false
    public var body: some View {
        if let summary = viewModel.scanSummaries[viewModel.selectedTab] {
            VStack(alignment: .leading, spacing: 6) {
                Text(summary).font(.caption).fixedSize(horizontal: false, vertical: true)
                if !viewModel.currentScanIssues.isEmpty {
                    HStack {
                        Label("Resultado parcial: \(viewModel.currentScanIssues.count) rutas omitidas", systemImage: "exclamationmark.triangle")
                        Button(expanded ? "Ocultar rutas" : "Ver rutas") { expanded.toggle() }
                        Button("Revisar permisos") { viewModel.openSystemSettings(for: "fda") }
                    }.font(.caption)
                    if expanded {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 6) {
                                ForEach(viewModel.currentScanIssues) { issue in
                                    Text("\(issue.path)\n\(issue.reason)").font(.caption).textSelection(.enabled)
                                }
                            }
                        }.frame(maxHeight: 140)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .fixedSize(horizontal: false, vertical: true)
            .background(viewModel.currentScanIssues.isEmpty ? Color.secondary.opacity(0.08) : Color.orange.opacity(0.12))
        }
    }
}
