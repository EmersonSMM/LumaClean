import SwiftUI
import LumaCleanCore

public struct UninstallerView: View {
    @ObservedObject var viewModel: LumaCleanViewModel
    @ObservedObject var theme = AppTheme.shared
    
    public init(viewModel: LumaCleanViewModel) {
        self.viewModel = viewModel
    }
    
    public var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Button(action: {
                    viewModel.selectTab(.dashboard)
                }) {
                    HStack(spacing: 5) {
                        Image(systemName: "chevron.left")
                        Text("Inicio")
                    }
                    .font(.system(size: 13, weight: .semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(theme.backgroundCard)
                    .foregroundColor(theme.textPrimary)
                    .cornerRadius(8)
                }
                .buttonStyle(.plain)
                
                VStack(alignment: .leading, spacing: 4) {
                    Text("Desinstalador de Aplicaciones")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(theme.textPrimary)
                    Text("Eliminación completa de binarios, cachés y restos dispersos en el sistema")
                        .font(.system(size: 13))
                        .foregroundColor(theme.textSecondary)
                }
                
                Spacer()
                
                Button(action: {
                    viewModel.startAppScan()
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.clockwise")
                        Text(viewModel.isAppScanning ? "Analizando..." : "Buscar Apps")
                    }
                    .font(.system(size: 13, weight: .semibold))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(theme.accentViolet)
                    .foregroundColor(.white)
                    .cornerRadius(8)
                }
                .disabled(viewModel.isAppScanning)
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 24)
            .padding(.top, 20)
            
            Divider()
                .background(theme.borderSubtle)
                .padding(.top, 14)
            
            // Contenido en 2 paneles (Master-Detail)
            if viewModel.isAppScanning {
                VStack(spacing: 16) {
                    Spacer()
                    ProgressView()
                        .scaleEffect(1.2)
                    Text(viewModel.junkProgressText)
                        .font(.system(size: 14))
                        .foregroundColor(theme.textSecondary)
                    Spacer()
                }
            } else if viewModel.installedApps.isEmpty {
                VStack(spacing: 16) {
                    Spacer()
                    Image(systemName: "trash.circle.fill")
                        .font(.system(size: 54))
                        .foregroundColor(theme.accentLilac.opacity(0.6))
                    Text("Haz clic en 'Buscar Apps' para descubrir aplicaciones y sus residuos")
                        .font(.system(size: 15))
                        .foregroundColor(theme.textSecondary)
                    Button("Escanear Aplicaciones") {
                        viewModel.startAppScan()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(theme.accentViolet)
                    Spacer()
                }
            } else {
                HSplitView {
                    // Panel Izquierdo: Lista de Aplicaciones con Buscador
                    VStack(spacing: 8) {
                        HStack {
                            Image(systemName: "magnifyingglass")
                                .foregroundColor(theme.textMuted)
                            TextField("Filtrar aplicaciones...", text: $viewModel.appSearchQuery)
                                .textFieldStyle(.plain)
                        }
                        .padding(8)
                        .background(theme.backgroundCard)
                        .cornerRadius(6)
                        .padding(.horizontal, 12)
                        .padding(.top, 10)
                        
                        List(selection: $viewModel.selectedApp) {
                            ForEach(viewModel.filteredApps) { app in
                                HStack(spacing: 10) {
                                    Image(nsImage: NSWorkspace.shared.icon(forFile: app.bundleURL.path))
                                        .resizable()
                                        .frame(width: 28, height: 28)
                                    
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(app.name)
                                            .font(.system(size: 13, weight: .semibold))
                                            .foregroundColor(theme.textPrimary)
                                        Text(app.version)
                                            .font(.system(size: 11))
                                            .foregroundColor(theme.textMuted)
                                    }
                                    
                                    Spacer()
                                    
                                    Text(app.formattedTotalSize)
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundColor(theme.textSecondary)
                                }
                                .tag(app)
                                .padding(.vertical, 4)
                            }
                        }
                        .listStyle(.sidebar)
                    }
                    .frame(minWidth: 260, maxWidth: 320)
                    
                    // Panel Derecho: Detalle de Residuos de la App Seleccionada
                    if let selected = viewModel.selectedApp {
                        VStack(alignment: .leading, spacing: 14) {
                            // Cabecera de la app seleccionada
                            HStack(spacing: 14) {
                                Image(nsImage: NSWorkspace.shared.icon(forFile: selected.bundleURL.path))
                                    .resizable()
                                    .frame(width: 48, height: 48)
                                
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(selected.name)
                                        .font(.system(size: 18, weight: .bold))
                                        .foregroundColor(theme.textPrimary)
                                    Text(selected.id)
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundColor(theme.textMuted)
                                }
                                
                                Spacer()
                                
                                // Botón: Limpiar solo Caché
                                if selected.cacheOnlySize > 0 {
                                    Button(action: {
                                        viewModel.cleanAppCacheOnly(app: selected)
                                    }) {
                                        HStack(spacing: 4) {
                                            Image(systemName: "bolt.horizontal.circle")
                                            Text("Limpiar solo Caché (\(selected.formattedCacheOnlySize))")
                                        }
                                        .font(.system(size: 12, weight: .semibold))
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(theme.accentLilac.opacity(0.18))
                                        .foregroundColor(theme.accentLilac)
                                        .cornerRadius(6)
                                    }
                                    .buttonStyle(.plain)
                                }
                                
                                // Botón: Desinstalar Todo
                                Button(action: {
                                    viewModel.requestUninstallConfirmation(app: selected)
                                }) {
                                    HStack(spacing: 6) {
                                        Image(systemName: "trash")
                                        Text("Desinstalar (\(selected.formattedTotalSize))")
                                    }
                                    .font(.system(size: 12, weight: .bold))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(theme.statusDanger)
                                    .foregroundColor(.white)
                                    .cornerRadius(6)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 20)
                            .padding(.top, 16)
                            
                            Divider()
                                .background(theme.borderSubtle)
                            
                            let hasDaemons = selected.relatedFiles.contains { $0.type == .launchAgents || $0.type == .launchDaemons }
                            let hasPrivileged = selected.relatedFiles.contains { $0.type == .privilegedHelpers }
                            if hasDaemons || hasPrivileged {
                                HStack(spacing: 8) {
                                    if hasDaemons {
                                        HStack(spacing: 4) {
                                            Image(systemName: "cpu")
                                            Text("Servicios en Segundo Plano (LaunchAgents/Daemons)")
                                        }
                                        .font(.system(size: 11, weight: .bold))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(theme.statusWarning.opacity(0.18))
                                        .foregroundColor(theme.statusWarning)
                                        .cornerRadius(6)
                                    }
                                    if hasPrivileged {
                                        HStack(spacing: 4) {
                                            Image(systemName: "lock.shield")
                                            Text("Herramienta Privilegiada")
                                        }
                                        .font(.system(size: 11, weight: .bold))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(theme.statusDanger.opacity(0.18))
                                        .foregroundColor(theme.statusDanger)
                                        .cornerRadius(6)
                                    }
                                }
                                .padding(.horizontal, 20)
                            }
                            
                            Text("Archivos y Componentes Residuales:")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(theme.textSecondary)
                                .padding(.horizontal, 20)
                            
                            // Lista de archivos residuales
                            List {
                                ForEach(selected.relatedFiles) { file in
                                    HStack(spacing: 10) {
                                        Image(systemName: file.type.iconName)
                                            .font(.system(size: 14))
                                            .foregroundColor(theme.accentLilac)
                                            .frame(width: 20)
                                        
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(file.type.rawValue)
                                                .font(.system(size: 12, weight: .medium))
                                                .foregroundColor(theme.textPrimary)
                                            Text(file.url.path)
                                                .font(.system(size: 10))
                                                .foregroundColor(theme.textMuted)
                                                .lineLimit(1)
                                        }
                                        
                                        Spacer()
                                        
                                        Text(file.formattedSize)
                                            .font(.system(size: 12))
                                            .foregroundColor(theme.textSecondary)
                                        
                                        Button(action: {
                                            NSWorkspace.shared.selectFile(file.url.path, inFileViewerRootedAtPath: "")
                                        }) {
                                            Image(systemName: "magnifyingglass")
                                                .font(.system(size: 12))
                                                .foregroundColor(theme.accentLilac)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                    .padding(.vertical, 3)
                                }
                            }
                            .listStyle(.inset)
                        }
                    } else {
                        VStack {
                            Spacer()
                            Text("Selecciona una aplicación de la izquierda")
                                .font(.system(size: 14))
                                .foregroundColor(theme.textMuted)
                            Spacer()
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.backgroundPrimary)
    }
}
