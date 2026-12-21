import SwiftUI
import AppKit
import BuhoClonerCore

public struct DuplicatesView: View {
    @ObservedObject var viewModel: AppViewModel
    
    public init(viewModel: AppViewModel) {
        self.viewModel = viewModel
    }
    
    public var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Archivos Duplicados")
                        .font(.system(size: 24, weight: .bold))
                    Text("Detecta copias idénticas comparando contenido bit a bit con SHA-256")
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                }
                Spacer()
                
                Button(action: {
                    viewModel.startDuplicateScan()
                }) {
                    Label(viewModel.duplicateGroups.isEmpty ? "Buscar Duplicados" : "Escanear", systemImage: "arrow.clockwise")
                        .font(.system(size: 12))
                }
                .buttonStyle(.bordered)
            }
            .padding(.horizontal, 28)
            .padding(.top, 24)
            .padding(.bottom, 16)
            
            Divider()
            
            if viewModel.isDuplicateScanning {
                VStack(spacing: 16) {
                    Spacer()
                    ProgressView()
                        .scaleEffect(1.2)
                    Text(viewModel.junkProgressText)
                        .font(.system(size: 14))
                        .foregroundColor(.secondary)
                    Spacer()
                }
            } else if viewModel.duplicateGroups.isEmpty {
                VStack(spacing: 16) {
                    Spacer()
                    Image(systemName: "square.on.square.dashed")
                        .font(.system(size: 52))
                        .foregroundColor(.secondary)
                    Text("Libera espacio eliminando copias duplicadas")
                        .font(.system(size: 16, weight: .semibold))
                    Text("Escanea tu carpeta de Descargas o Documentos en busca de archivos repetidos.")
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                    Button("Escanear Duplicados") {
                        viewModel.startDuplicateScan()
                    }
                    .buttonStyle(.borderedProminent)
                    Spacer()
                }
            } else {
                VStack(spacing: 0) {
                    // Barra de resumen y acción
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(viewModel.duplicateGroups.count) Grupos de Archivos Idénticos")
                                .font(.system(size: 15, weight: .bold))
                            Text("Espacio recuperable: \(ByteCountFormatter.string(fromByteCount: viewModel.totalDuplicateWastedSize, countStyle: .file))")
                                .font(.system(size: 12))
                                .foregroundColor(.secondary)
                        }
                        
                        Spacer()
                        
                        Button(role: .destructive, action: {
                            viewModel.deleteDuplicates()
                        }) {
                            Label("Eliminar Copias Seleccionadas", systemImage: "trash.fill")
                                .font(.system(size: 13, weight: .bold))
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.red)
                    }
                    .padding(.horizontal, 28)
                    .padding(.vertical, 14)
                    .background(Color(nsColor: .controlBackgroundColor).opacity(0.4))
                    
                    Divider()
                    
                    // Lista de Grupos
                    ScrollView {
                        VStack(spacing: 16) {
                            ForEach($viewModel.duplicateGroups) { $group in
                                DuplicateGroupCard(group: $group)
                            }
                        }
                        .padding(24)
                    }
                }
            }
        }
    }
}

struct DuplicateGroupCard: View {
    @Binding var group: DuplicateGroup
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Image(systemName: "doc.on.doc.fill")
                    .foregroundColor(.accentColor)
                Text(group.fileName)
                    .font(.system(size: 14, weight: .bold))
                
                Spacer()
                
                Text("Tamaño por copia: \(ByteCountFormatter.string(fromByteCount: group.fileSize, countStyle: .file))")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
            }
            .padding(12)
            .background(Color(nsColor: .controlBackgroundColor))
            
            Divider()
            
            VStack(spacing: 0) {
                ForEach($group.items) { $item in
                    HStack(spacing: 12) {
                        Toggle("", isOn: $item.isSelected)
                            .toggleStyle(.checkbox)
                            .disabled(item.isOriginal)
                        
                        if item.isOriginal {
                            Text("ORIGINAL")
                                .font(.system(size: 9, weight: .bold))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.green.opacity(0.2))
                                .foregroundColor(.green)
                                .cornerRadius(4)
                        } else {
                            Text("COPIA")
                                .font(.system(size: 9, weight: .bold))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.orange.opacity(0.2))
                                .foregroundColor(.orange)
                                .cornerRadius(4)
                        }
                        
                        Text(item.path)
                            .font(.system(size: 11))
                            .lineLimit(1)
                        
                        Spacer()
                        
                        Button(action: {
                            NSWorkspace.shared.activateFileViewerSelecting([item.url])
                        }) {
                            Image(systemName: "magnifyingglass.circle")
                                .font(.system(size: 14))
                                .foregroundColor(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    
                    Divider()
                        .padding(.leading, 32)
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color.secondary.opacity(0.15), lineWidth: 1)
        )
    }
}
