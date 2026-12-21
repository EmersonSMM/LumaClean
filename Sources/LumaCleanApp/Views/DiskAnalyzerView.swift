import SwiftUI
import LumaCleanCore

public struct DiskAnalyzerView: View {
    @ObservedObject var viewModel: LumaCleanViewModel
    @ObservedObject var theme = AppTheme.shared
    
    public init(viewModel: LumaCleanViewModel) {
        self.viewModel = viewModel
    }
    
    public var body: some View {
        VStack(spacing: 0) {
            // Cabecera y controles
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                if viewModel.diskRootNode != nil {
                    Button(action: {
                        viewModel.resetDiskAnalyzerToIdle()
                    }) {
                        HStack(spacing: 5) {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 11, weight: .bold))
                            Text("Nuevo análisis")
                                .font(.system(size: 12, weight: .semibold))
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(theme.backgroundCard)
                        .foregroundColor(theme.accentLilac)
                        .cornerRadius(6)
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(theme.borderSubtle, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
                
                VStack(alignment: .leading, spacing: 3) {
                    Text("Analizador de Espacio en Disco")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(theme.textPrimary)
                    Text("Análisis completo de todo el volumen, bibliotecas, cachés y carpetas del sistema")
                        .font(.system(size: 12))
                        .foregroundColor(theme.textSecondary)
                }
                
                Spacer()
                
                }
                HStack(spacing: 12) {
                // Selector de Punto de Partida
                Picker("Punto de Partida", selection: $viewModel.selectedDiskPreset) {
                    ForEach(DiskAnalysisPreset.allCases) { preset in
                        Text(preset.rawValue).tag(preset)
                    }
                }
                .frame(width: 230)
                .disabled(viewModel.isDiskAnalyzing)
                
                // Selector Treemap vs Lista
                Picker("", selection: $viewModel.isTreemapView) {
                    Label("Bloques", systemImage: "square.grid.2x2").tag(true)
                    Label("Lista", systemImage: "list.bullet").tag(false)
                }
                .pickerStyle(.segmented)
                .frame(width: 170)
                
                Button(action: {
                    viewModel.startDiskAnalysis()
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.clockwise")
                        Text(viewModel.isDiskAnalyzing ? "Analizando..." : "Analizar")
                    }
                    .font(.system(size: 12, weight: .semibold))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(theme.accentViolet)
                    .foregroundColor(.white)
                    .cornerRadius(8)
                }
                .disabled(viewModel.isDiskAnalyzing)
                .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 18)
            .padding(.bottom, 10)
            
            // Aviso de carpetas protegidas sin Acceso Total al Disco (FDA)
            if !viewModel.analyzerUnreadablePaths.isEmpty {
                HStack(spacing: 12) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(theme.statusWarning)
                    Text("Se detectaron \(viewModel.analyzerUnreadablePaths.count) carpetas protegidas del sistema que no se pudieron leer por permisos.")
                        .font(.system(size: 11))
                        .foregroundColor(theme.textPrimary)
                    Spacer()
                    Button("Abrir Ajustes de Privacidad") {
                        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                    .buttonStyle(LumaSecondaryButtonStyle())
                    .tint(theme.accentLilac)
                    .font(.system(size: 11))
                }
                .padding(10)
                .background(theme.statusWarning.opacity(0.12))
                .cornerRadius(8)
                .padding(.horizontal, 24)
                .padding(.bottom, 8)
            }
            
            Divider()
                .background(theme.borderSubtle)
            
            // Barra de migas de pan (Breadcrumbs)
            if !viewModel.currentDiskBreadcrumbs.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(Array(viewModel.currentDiskBreadcrumbs.enumerated()), id: \.offset) { index, crumb in
                            Button(action: {
                                viewModel.navigateBreadcrumb(to: index)
                            }) {
                                HStack(spacing: 4) {
                                    if index == 0 {
                                        Image(systemName: "house.fill")
                                            .font(.system(size: 11))
                                    }
                                    Text(crumb.name)
                                        .font(.system(size: 12, weight: index == viewModel.currentDiskBreadcrumbs.count - 1 ? .bold : .regular))
                                    if index < viewModel.currentDiskBreadcrumbs.count - 1 {
                                        Image(systemName: "chevron.right")
                                            .font(.system(size: 9))
                                            .foregroundColor(theme.textMuted)
                                    }
                                }
                                .foregroundColor(index == viewModel.currentDiskBreadcrumbs.count - 1 ? theme.accentLilac : theme.textSecondary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.vertical, 8)
                }
                .background(theme.backgroundSecondary.opacity(0.5))
            }
            
            // Contenido principal
            if viewModel.isDiskAnalyzing {
                VStack(spacing: 16) {
                    Spacer()
                    ProgressView()
                        .scaleEffect(1.2)
                        .tint(theme.accentLilac)
                    Text(viewModel.junkProgressText)
                        .font(.system(size: 13))
                        .foregroundColor(theme.textSecondary)
                    Button("Cancelar") {
                        viewModel.resetDiskAnalyzerToIdle()
                    }
                    .buttonStyle(LumaSecondaryButtonStyle())
                    .tint(theme.accentLilac)
                    Spacer()
                }
            } else if let activeNode = viewModel.currentFolderNode {
                if viewModel.isTreemapView {
                    treemapContainerView(activeNode: activeNode)
                } else {
                    listView(activeNode: activeNode)
                }
            } else {
                VStack(spacing: 16) {
                    Spacer()
                    Image(systemName: "chart.pie.fill")
                        .font(.system(size: 54))
                        .foregroundColor(theme.accentLilac.opacity(0.6))
                    Text("Inicia un análisis para examinar la jerarquía completa del volumen")
                        .font(.system(size: 15))
                        .foregroundColor(theme.textSecondary)
                    Button("Iniciar Análisis de Almacenamiento") {
                        viewModel.startDiskAnalysis()
                    }
                    .buttonStyle(LumaPrimaryButtonStyle(tint: theme.accentViolet))
                    Spacer()
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.backgroundPrimary)
    }
    
    // MARK: - Vista Mapa Treemap (Sin solapamientos en ninguna resolución)
    private func treemapContainerView(activeNode: LumaDiskNode) -> some View {
        VStack(spacing: 10) {
            // Resumen de la carpeta actual
            HStack {
                HStack(spacing: 8) {
                    Image(systemName: "folder.fill")
                        .foregroundColor(theme.accentLilac)
                    Text(activeNode.name)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(theme.textPrimary)
                }
                
                Spacer()
                
                Button(action: {
                    viewModel.revealInFinder(url: activeNode.url)
                }) {
                    Label("Mostrar en Finder", systemImage: "arrow.up.right.square")
                        .font(.system(size: 11))
                        .foregroundColor(theme.accentLilac)
                }
                .buttonStyle(.plain)
                
                Text("Total: \(activeNode.formattedSize)")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(theme.accentLilac)
                    .padding(.leading, 8)
            }
            .padding(.horizontal, 24)
            .padding(.top, 10)
            
            // Grid de bloques interactivos del Treemap
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 180, maximum: 280), spacing: 12)], spacing: 12) {
                    ForEach(activeNode.children) { child in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Image(systemName: child.isDirectory ? "folder.fill" : "doc.fill")
                                    .font(.system(size: 14))
                                    .foregroundColor(child.isCriticalFolder ? theme.statusWarning : theme.accentLilac)
                                
                                Text(child.formattedPercentage)
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(theme.accentLilac)
                                
                                Spacer()
                                
                                Button(action: {
                                    viewModel.revealInFinder(url: child.url)
                                }) {
                                    Image(systemName: "arrow.up.right.square")
                                        .font(.system(size: 11))
                                        .foregroundColor(theme.textMuted)
                                }
                                .buttonStyle(.plain)
                                .help("Mostrar en Finder")
                                
                                Button(action: {
                                    viewModel.deleteDiskNode(child)
                                }) {
                                    Image(systemName: "trash")
                                        .font(.system(size: 11))
                                        .foregroundColor(theme.statusDanger)
                                        .padding(4)
                                        .background(theme.statusDanger.opacity(0.12))
                                        .clipShape(Circle())
                                }
                                .buttonStyle(.plain)
                                .disabled(!DeletionScope.userFiles().allows(child.url))
                                .help("Eliminar este elemento. Las carpetas del sistema y de apps están protegidas.")
                            }
                            
                            Text(child.name)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(theme.textPrimary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                            
                            Text(child.formattedSize)
                                .font(.system(size: 11))
                                .foregroundColor(theme.textMuted)
                            
                            // Barra visual de proporción estable
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(theme.borderSubtle)
                                    .frame(height: 4)
                                
                                Capsule()
                                    .fill(theme.accentGradient)
                                    .frame(width: max(4, CGFloat(min(1.0, max(0.04, child.percentage))) * 140), height: 4)
                            }
                            .frame(height: 4)
                        }
                        .padding(12)
                        .frame(minHeight: 110)
                        .background(theme.backgroundCard)
                        .cornerRadius(10)
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(child.isCriticalFolder ? theme.statusWarning.opacity(0.4) : theme.borderSubtle, lineWidth: 1)
                        )
                        .contentShape(Rectangle())
                        .onTapGesture {
                            viewModel.drillDown(into: child)
                        }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 20)
            }
        }
    }
    
    // MARK: - Vista Lista
    private func listView(activeNode: LumaDiskNode) -> some View {
        List {
            ForEach(activeNode.children) { child in
                HStack(spacing: 12) {
                    Image(systemName: child.isDirectory ? "folder.fill" : "doc.fill")
                        .foregroundColor(child.isCriticalFolder ? theme.statusWarning : theme.accentLilac)
                    
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(child.name)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(theme.textPrimary)
                            if child.isCriticalFolder {
                                Text("CARPETA DE USUARIO")
                                    .font(.system(size: 8, weight: .bold))
                                    .padding(.horizontal, 4)
                                    .padding(.vertical, 2)
                                    .background(theme.statusWarning.opacity(0.2))
                                    .foregroundColor(theme.statusWarning)
                                    .cornerRadius(4)
                            }
                        }
                        Text(child.url.path)
                            .font(.system(size: 10))
                            .foregroundColor(theme.textMuted)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    
                    Spacer()
                    
                    Text(child.formattedPercentage)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(theme.accentLilac)
                        .frame(width: 50, alignment: .trailing)
                    
                    Text(child.formattedSize)
                        .font(.system(size: 12))
                        .foregroundColor(theme.textSecondary)
                        .frame(width: 80, alignment: .trailing)
                    
                    Button(action: {
                        viewModel.revealInFinder(url: child.url)
                    }) {
                        Image(systemName: "arrow.up.right.square")
                            .font(.system(size: 12))
                            .foregroundColor(theme.textSecondary)
                            .padding(6)
                            .background(theme.backgroundCard)
                            .cornerRadius(6)
                    }
                    .buttonStyle(.plain)
                    .help("Mostrar en Finder")
                    
                    Button(action: {
                        viewModel.deleteDiskNode(child)
                    }) {
                        Image(systemName: "trash")
                            .font(.system(size: 12))
                            .foregroundColor(theme.statusDanger)
                            .padding(6)
                            .background(theme.statusDanger.opacity(0.12))
                            .cornerRadius(6)
                    }
                    .buttonStyle(.plain)
                    .disabled(!DeletionScope.userFiles().allows(child.url))
                                .help("Eliminar este elemento. Las carpetas del sistema y de apps están protegidas.")
                    
                    if child.isDirectory && !child.isPermissionDenied && child.sizeBytes > 0 {
                        Button(action: {
                            viewModel.drillDown(into: child)
                        }) {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 11))
                                .foregroundColor(theme.textMuted)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 4)
            }
        }
        .listStyle(.inset)
    }
}
