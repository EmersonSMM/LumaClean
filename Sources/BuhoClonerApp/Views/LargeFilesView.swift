import SwiftUI
import AppKit
import BuhoClonerCore

public struct LargeFilesView: View {
    @ObservedObject var viewModel: AppViewModel
    
    public init(viewModel: AppViewModel) {
        self.viewModel = viewModel
    }
    
    public var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Archivos Grandes")
                        .font(.system(size: 24, weight: .bold))
                    Text("Localiza y elimina archivos pesados que ocupan espacio innecesario")
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                }
                Spacer()
                
                HStack(spacing: 12) {
                    Picker("Mínimo", selection: $viewModel.minSizeMB) {
                        Text("> 50 MB").tag(50)
                        Text("> 100 MB").tag(100)
                        Text("> 500 MB").tag(500)
                        Text("> 1 GB").tag(1024)
                    }
                    .frame(width: 110)
                    .onChange(of: viewModel.minSizeMB) { _, _ in
                        viewModel.startLargeFilesScan()
                    }
                    
                    Button(action: {
                        viewModel.startLargeFilesScan()
                    }) {
                        Label(viewModel.largeFiles.isEmpty ? "Buscar" : "Escanear", systemImage: "arrow.clockwise")
                            .font(.system(size: 12))
                    }
                    .buttonStyle(.bordered)
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 24)
            .padding(.bottom, 16)
            
            Divider()
            
            // Filtros de Categorías
            HStack(spacing: 8) {
                ForEach(LargeFileCategory.allCases) { cat in
                    Button(action: {
                        viewModel.selectedLargeCategory = cat
                    }) {
                        HStack(spacing: 6) {
                            Image(systemName: cat.iconName)
                                .font(.system(size: 11))
                            Text(cat.rawValue)
                                .font(.system(size: 12, weight: viewModel.selectedLargeCategory == cat ? .semibold : .regular))
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(
                            Capsule()
                                .fill(viewModel.selectedLargeCategory == cat ? Color.accentColor : Color(nsColor: .controlBackgroundColor))
                        )
                        .foregroundColor(viewModel.selectedLargeCategory == cat ? .white : .primary)
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
                
                if !viewModel.largeFiles.isEmpty {
                    let selectedCount = viewModel.largeFiles.filter { $0.isSelected }.count
                    if selectedCount > 0 {
                        Button(role: .destructive, action: {
                            viewModel.deleteSelectedLargeFiles()
                        }) {
                            Label("Eliminar (\(selectedCount))", systemImage: "trash")
                                .font(.system(size: 12, weight: .bold))
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.red)
                    }
                }
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 12)
            .background(Color(nsColor: .windowBackgroundColor).opacity(0.4))
            
            Divider()
            
            if viewModel.isLargeScanning {
                VStack(spacing: 16) {
                    Spacer()
                    ProgressView()
                        .scaleEffect(1.2)
                    Text(viewModel.junkProgressText)
                        .font(.system(size: 14))
                        .foregroundColor(.secondary)
                    Spacer()
                }
            } else if viewModel.largeFiles.isEmpty {
                VStack(spacing: 16) {
                    Spacer()
                    Image(systemName: "doc.badge.arrow.up")
                        .font(.system(size: 52))
                        .foregroundColor(.secondary)
                    Text("Encuentra archivos que devoran tu disco")
                        .font(.system(size: 16, weight: .semibold))
                    Text("Haz clic en 'Buscar' para listar archivos por encima del umbral seleccionado.")
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                    Button("Escanear Archivos Grandes") {
                        viewModel.startLargeFilesScan()
                    }
                    .buttonStyle(.borderedProminent)
                    Spacer()
                }
            } else {
                List {
                    ForEach($viewModel.largeFiles) { $item in
                        if viewModel.selectedLargeCategory == .all || item.category == viewModel.selectedLargeCategory {
                            HStack(spacing: 14) {
                                Toggle("", isOn: $item.isSelected)
                                    .toggleStyle(.checkbox)
                                
                                Image(systemName: item.category.iconName)
                                    .font(.system(size: 16))
                                    .foregroundColor(.accentColor)
                                    .frame(width: 24)
                                
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.name)
                                        .font(.system(size: 13, weight: .medium))
                                        .lineLimit(1)
                                    Text(item.url.path)
                                        .font(.system(size: 11))
                                        .foregroundColor(.secondary)
                                        .lineLimit(1)
                                }
                                
                                Spacer()
                                
                                Button(action: {
                                    NSWorkspace.shared.activateFileViewerSelecting([item.url])
                                }) {
                                    Image(systemName: "magnifyingglass.circle")
                                        .font(.system(size: 15))
                                        .foregroundColor(.secondary)
                                }
                                .buttonStyle(.plain)
                                .help("Mostrar en Finder")
                                
                                Text(item.formattedSize)
                                    .font(.system(size: 13, weight: .bold))
                                    .frame(width: 80, alignment: .trailing)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }
            }
        }
    }
}
