import SwiftUI
import BuhoClonerCore

public struct UninstallerView: View {
    @ObservedObject var viewModel: AppViewModel
    
    public init(viewModel: AppViewModel) {
        self.viewModel = viewModel
    }
    
    public var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Desinstalador de Aplicaciones")
                        .font(.system(size: 24, weight: .bold))
                    Text("Elimina aplicaciones y todos sus archivos huérfanos, contenedores y cachés")
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                }
                Spacer()
                
                Button(action: {
                    viewModel.startAppScan()
                }) {
                    Label(viewModel.installedApps.isEmpty ? "Escanear Apps" : "Refrescar", systemImage: "arrow.clockwise")
                        .font(.system(size: 12))
                }
                .buttonStyle(.bordered)
            }
            .padding(.horizontal, 28)
            .padding(.top, 24)
            .padding(.bottom, 16)
            
            Divider()
            
            if viewModel.isAppScanning {
                VStack(spacing: 16) {
                    Spacer()
                    ProgressView()
                        .scaleEffect(1.2)
                    Text(viewModel.junkProgressText)
                        .font(.system(size: 14))
                        .foregroundColor(.secondary)
                    Spacer()
                }
            } else if viewModel.installedApps.isEmpty {
                VStack(spacing: 16) {
                    Spacer()
                    Image(systemName: "trash.circle")
                        .font(.system(size: 54))
                        .foregroundColor(.secondary)
                    Text("Descubre aplicaciones instaladas")
                        .font(.system(size: 16, weight: .semibold))
                    Text("Haz clic en 'Escanear Apps' para rastrear tus aplicaciones y sus archivos residuales.")
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                    Button("Escanear Aplicaciones") {
                        viewModel.startAppScan()
                    }
                    .buttonStyle(.borderedProminent)
                    Spacer()
                }
            } else {
                // Layout Master-Detail
                HSplitView {
                    // Columna Izquierda: Lista de Apps
                    VStack(spacing: 0) {
                        // Barra de búsqueda
                        HStack {
                            Image(systemName: "magnifyingglass")
                                .foregroundColor(.secondary)
                            TextField("Buscar aplicación...", text: $viewModel.appSearchQuery)
                                .textFieldStyle(.plain)
                        }
                        .padding(8)
                        .background(Color(nsColor: .controlBackgroundColor))
                        .cornerRadius(8)
                        .padding(12)
                        
                        List(viewModel.filteredApps, selection: $viewModel.selectedApp) { app in
                            HStack(spacing: 12) {
                                Image(nsImage: NSWorkspace.shared.icon(forFile: app.bundleURL.path))
                                    .resizable()
                                    .frame(width: 32, height: 32)
                                
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(app.name)
                                        .font(.system(size: 13, weight: .semibold))
                                        .lineLimit(1)
                                    Text("v\(app.version)")
                                        .font(.system(size: 11))
                                        .foregroundColor(.secondary)
                                }
                                
                                Spacer()
                                
                                Text(app.formattedTotalSize)
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundColor(.secondary)
                            }
                            .padding(.vertical, 4)
                            .tag(app)
                        }
                    }
                    .frame(minWidth: 280, idealWidth: 320)
                    
                    // Columna Derecha: Detalle de Archivos Residuales
                    if let selected = viewModel.selectedApp {
                        VStack(alignment: .leading, spacing: 0) {
                            HStack(spacing: 16) {
                                Image(nsImage: NSWorkspace.shared.icon(forFile: selected.bundleURL.path))
                                    .resizable()
                                    .frame(width: 48, height: 48)
                                
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(selected.name)
                                        .font(.system(size: 18, weight: .bold))
                                    Text(selected.id)
                                        .font(.system(size: 11))
                                        .foregroundColor(.secondary)
                                }
                                
                                Spacer()
                                
                                Button(role: .destructive, action: {
                                    viewModel.uninstallSelectedApp()
                                }) {
                                    Label("Desinstalar Todo", systemImage: "trash.fill")
                                        .font(.system(size: 13, weight: .bold))
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 8)
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(.red)
                            }
                            .padding(20)
                            .background(Color(nsColor: .controlBackgroundColor).opacity(0.5))
                            
                            Divider()
                            
                            Text("Archivos y Componentes Asociados")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(.secondary)
                                .padding(.horizontal, 20)
                                .padding(.top, 14)
                                .padding(.bottom, 6)
                            
                            List(selected.relatedFiles) { file in
                                HStack(spacing: 12) {
                                    Image(systemName: file.type.iconName)
                                        .font(.system(size: 14))
                                        .frame(width: 20)
                                        .foregroundColor(.accentColor)
                                    
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(file.name)
                                            .font(.system(size: 12, weight: .medium))
                                            .lineLimit(1)
                                        Text(file.url.path)
                                            .font(.system(size: 10))
                                            .foregroundColor(.secondary)
                                            .lineLimit(1)
                                    }
                                    
                                    Spacer()
                                    
                                    Text(file.formattedSize)
                                        .font(.system(size: 11))
                                        .foregroundColor(.secondary)
                                }
                                .padding(.vertical, 2)
                            }
                        }
                    } else {
                        VStack {
                            Spacer()
                            Text("Selecciona una aplicación para ver sus archivos residuales")
                                .foregroundColor(.secondary)
                            Spacer()
                        }
                    }
                }
            }
        }
        .onAppear {
            if viewModel.installedApps.isEmpty {
                viewModel.startAppScan()
            }
        }
    }
}
