import SwiftUI
import AppKit
import LumaCleanCore

public struct LargeFilesView: View {
    @ObservedObject var viewModel: LumaCleanViewModel
    @ObservedObject var theme = AppTheme.shared
    
    public init(viewModel: LumaCleanViewModel) {
        self.viewModel = viewModel
    }
    
    public var body: some View {
        VStack(spacing: 0) {
            FDAOnboardingBanner(viewModel: viewModel)
            
            // Header
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                if !viewModel.largeFiles.isEmpty {
                    Button(action: {
                        viewModel.resetLargeFilesToIdle()
                    }) {
                        HStack(spacing: 5) {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 11, weight: .bold))
                            Text("Inicio")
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
                    Text("Archivos Grandes y Antiguos")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(theme.textPrimary)
                    Text("Localiza ficheros pesados clasificados por tamaño y categoría en cualquier unidad")
                        .font(.system(size: 12))
                        .foregroundColor(theme.textSecondary)
                }
                Spacer()
                
                }
                HStack(spacing: 10) {
                    // Selector de Unidad (Sección 6)
                    if !viewModel.mountedVolumes.isEmpty {
                        Picker("Unidad", selection: $viewModel.selectedVolume) {
                            ForEach(viewModel.mountedVolumes) { vol in
                                Text(vol.volumeName).tag(LumaDiskStats?.some(vol))
                            }
                        }
                        .frame(width: 220)
                    }
                    
                    Picker("Mínimo", selection: $viewModel.minSizeMB) {
                        Text("> 50 MB").tag(50)
                        Text("> 100 MB").tag(100)
                        Text("> 500 MB").tag(500)
                        Text("> 1 GB").tag(1024)
                    }
                    .frame(width: 170)
                    .onChange(of: viewModel.minSizeMB) { _ in
                        viewModel.startLargeFilesScan()
                    }
                    
                    Button(action: {
                        viewModel.startLargeFilesScan()
                    }) {
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.clockwise")
                            Text(viewModel.largeFiles.isEmpty ? "Buscar" : "Escanear")
                        }
                        .font(.system(size: 12, weight: .semibold))
                    }
                    .buttonStyle(.bordered)
                    .tint(theme.accentLilac)
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 18)
            .padding(.bottom, 12)
            
            Divider()
                .background(theme.borderSubtle)
            
            // Filtros de categoría
            ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(LumaLargeFileCategory.allCases) { cat in
                    Button(action: {
                        viewModel.selectedLargeCategory = cat
                    }) {
                        HStack(spacing: 5) {
                            Image(systemName: cat.iconName)
                                .font(.system(size: 11))
                            Text(cat.rawValue)
                                .font(.system(size: 12, weight: viewModel.selectedLargeCategory == cat ? .bold : .regular))
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(viewModel.selectedLargeCategory == cat ? theme.accentViolet : theme.backgroundCard)
                        .foregroundColor(viewModel.selectedLargeCategory == cat ? .white : theme.textPrimary)
                        .cornerRadius(6)
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 8)
            }
            .frame(height: 44)
            .background(theme.backgroundSecondary.opacity(0.4))
            
            // Contenido
            if viewModel.isLargeScanning {
                VStack(spacing: 16) {
                    Spacer()
                    ProgressView()
                        .scaleEffect(1.2)
                        .tint(theme.accentLilac)
                    Text("Explorando archivos en la unidad seleccionada...")
                        .font(.system(size: 13))
                        .foregroundColor(theme.textSecondary)
                    Spacer()
                }
            } else if viewModel.largeFiles.isEmpty {
                VStack(spacing: 16) {
                    Spacer()
                    Image(systemName: "doc.badge.arrow.up.fill")
                        .font(.system(size: 54))
                        .foregroundColor(theme.accentLilac.opacity(0.6))
                    Text("No hay archivos grandes detectados o pulsa Buscar")
                        .font(.system(size: 15))
                        .foregroundColor(theme.textSecondary)
                    Button("Iniciar Búsqueda") {
                        viewModel.startLargeFilesScan()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(theme.accentViolet)
                    Spacer()
                }
            } else {
                List {
                    ForEach(viewModel.filteredLargeFiles) { item in
                        HStack(spacing: 12) {
                            Button(action: {
                                if let idx = viewModel.largeFiles.firstIndex(where: { $0.id == item.id }) {
                                    viewModel.largeFiles[idx].isSelected.toggle()
                                }
                            }) {
                                Image(systemName: item.isSelected ? "checkmark.square.fill" : "square")
                                    .foregroundColor(item.isSelected ? theme.accentLilac : theme.textMuted)
                            }
                            .buttonStyle(.plain)
                            
                            Image(systemName: item.category.iconName)
                                .foregroundColor(theme.accentLilac)
                                .frame(width: 20)
                            
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.name)
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundColor(theme.textPrimary)
                                Text(item.url.path)
                                    .font(.system(size: 10))
                                    .foregroundColor(theme.textMuted)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                            
                            Spacer()
                            
                            Button(action: {
                                viewModel.revealInFinder(url: item.url)
                            }) {
                                Image(systemName: "arrow.up.right.square")
                                    .font(.system(size: 11))
                                    .foregroundColor(theme.textSecondary)
                            }
                            .buttonStyle(.plain)
                            .help("Mostrar en Finder")
                            
                            Text(item.formattedDate)
                                .font(.system(size: 11))
                                .foregroundColor(theme.textMuted)
                                .frame(width: 90, alignment: .trailing)
                            
                            Text(item.formattedSize)
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(theme.accentLilac)
                                .frame(width: 80, alignment: .trailing)
                        }
                        .padding(.vertical, 3)
                    }
                }
                .listStyle(.inset)
                .frame(minHeight: 0, maxHeight: .infinity)
                
                // Barra inferior de acción
                HStack {
                    let sel = viewModel.largeFiles.filter { $0.isSelected }
                    let size = sel.reduce(0) { $0 + $1.size }
                    Text("Seleccionado: \(ByteCountFormatter.string(fromByteCount: size, countStyle: .file)) en \(sel.count) archivos")
                        .font(.system(size: 13))
                        .foregroundColor(theme.textSecondary)
                    
                    Spacer()
                    
                    Button("Purgar Seleccionados") {
                        viewModel.deleteLargeFiles()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(theme.statusDanger)
                    .disabled(sel.isEmpty)
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 12)
                .background(theme.backgroundSecondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.backgroundPrimary)
    }
}
