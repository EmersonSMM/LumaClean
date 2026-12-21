import SwiftUI
import BuhoClonerCore

public struct FlashCleanView: View {
    @ObservedObject var viewModel: AppViewModel
    @State private var selectedCategoryForDetail: ScannedCategoryGroup?
    
    public init(viewModel: AppViewModel) {
        self.viewModel = viewModel
    }
    
    public var body: some View {
        VStack(spacing: 0) {
            // Top Bar
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Flash Clean")
                        .font(.system(size: 24, weight: .bold))
                    Text("Escaneo rápido y limpieza segura de elementos residuales del sistema")
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                }
                Spacer()
                
                if !viewModel.junkGroups.isEmpty && !viewModel.isJunkScanning && !viewModel.isJunkCleaning {
                    Button(action: {
                        viewModel.startJunkScan()
                    }) {
                        Label("Re-escanear", systemImage: "arrow.clockwise")
                            .font(.system(size: 12))
                    }
                    .buttonStyle(.bordered)
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 24)
            .padding(.bottom, 16)
            
            Divider()
            
            // Contenido dinámico según el estado
            if viewModel.showCleanCompleted {
                completedView
            } else if viewModel.isJunkScanning || viewModel.isJunkCleaning {
                scanningView
            } else if viewModel.junkGroups.isEmpty {
                initialScanPromptView
            } else {
                resultsView
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .textBackgroundColor).opacity(0.3))
    }
    
    // MARK: - Estado Inicial
    private var initialScanPromptView: some View {
        VStack(spacing: 24) {
            Spacer()
            
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color.blue.opacity(0.15), Color.cyan.opacity(0.08)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 220, height: 220)
                
                Circle()
                    .stroke(Color.blue.opacity(0.3), lineWidth: 2)
                    .frame(width: 200, height: 200)
                
                Button(action: {
                    viewModel.startJunkScan()
                }) {
                    ZStack {
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [Color.blue, Color.cyan],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 160, height: 160)
                            .shadow(color: Color.blue.opacity(0.35), radius: 12, x: 0, y: 6)
                        
                        VStack(spacing: 8) {
                            Image(systemName: "bolt.fill")
                                .font(.system(size: 38))
                                .foregroundColor(.white)
                            
                            Text("Escanear")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundColor(.white)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
            
            VStack(spacing: 6) {
                Text("Optimiza tu Mac en un solo clic")
                    .font(.system(size: 18, weight: .semibold))
                Text("Analiza cachés de apps, registros viejos, descargas y basura de desarrollo.")
                    .font(.system(size: 13))
                    .foregroundColor(.secondary)
            }
            
            Spacer()
        }
    }
    
    // MARK: - Estado de Escaneo en Progreso
    private var scanningView: some View {
        VStack(spacing: 28) {
            Spacer()
            
            ZStack {
                Circle()
                    .stroke(Color.secondary.opacity(0.2), lineWidth: 8)
                    .frame(width: 180, height: 180)
                
                Circle()
                    .trim(from: 0, to: CGFloat(viewModel.junkProgressValue))
                    .stroke(
                        AngularGradient(
                            colors: [Color.blue, Color.cyan, Color.blue],
                            center: .center
                        ),
                        style: StrokeStyle(lineWidth: 8, lineCap: .round)
                    )
                    .frame(width: 180, height: 180)
                    .rotationEffect(.degrees(-90))
                    .animation(.easeInOut, value: viewModel.junkProgressValue)
                
                VStack(spacing: 6) {
                    Image(systemName: viewModel.isJunkCleaning ? "trash.fill" : "magnifyingglass")
                        .font(.system(size: 32))
                        .foregroundColor(.accentColor)
                    
                    Text("\(Int(viewModel.junkProgressValue * 100))%")
                        .font(.system(size: 20, weight: .bold))
                }
            }
            
            VStack(spacing: 6) {
                Text(viewModel.junkProgressText)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(.primary)
                Text(viewModel.isJunkCleaning ? "Eliminando archivos de forma segura..." : "Buscando archivos temporales prescindibles...")
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
            }
            
            Spacer()
        }
    }
    
    // MARK: - Estado de Resultados
    private var resultsView: some View {
        VStack(spacing: 0) {
            // Resumen superior
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Total Seleccionado: \(ByteCountFormatter.string(fromByteCount: viewModel.selectedJunkSize, countStyle: .file))")
                        .font(.system(size: 18, weight: .bold))
                    Text("De \(ByteCountFormatter.string(fromByteCount: viewModel.totalJunkSize, countStyle: .file)) detectados en tu equipo")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                Button(action: {
                    viewModel.cleanSelectedJunk()
                }) {
                    HStack(spacing: 8) {
                        Image(systemName: "sparkles")
                        Text("Limpiar Ahora")
                            .font(.system(size: 14, weight: .bold))
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                    .foregroundColor(.white)
                    .background(
                        LinearGradient(
                            colors: [Color.blue, Color.cyan],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .shadow(color: Color.blue.opacity(0.3), radius: 6, x: 0, y: 3)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 16)
            .background(Color(nsColor: .controlBackgroundColor).opacity(0.4))
            
            Divider()
            
            // Lista de Categorías
            ScrollView {
                VStack(spacing: 12) {
                    ForEach($viewModel.junkGroups) { $group in
                        CategoryCardView(group: $group)
                    }
                }
                .padding(24)
            }
        }
    }
    
    // MARK: - Estado Completado
    private var completedView: some View {
        VStack(spacing: 20) {
            Spacer()
            
            ZStack {
                Circle()
                    .fill(Color.green.opacity(0.15))
                    .frame(width: 140, height: 140)
                
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 64))
                    .foregroundColor(.green)
            }
            
            VStack(spacing: 8) {
                Text("¡Limpieza Completada con Éxito!")
                    .font(.system(size: 22, weight: .bold))
                
                Text("Se han liberado \(ByteCountFormatter.string(fromByteCount: viewModel.totalCleanedBytes, countStyle: .file)) de almacenamiento en tu Mac.")
                    .font(.system(size: 14))
                    .foregroundColor(.secondary)
            }
            
            Button(action: {
                viewModel.showCleanCompleted = false
            }) {
                Text("Volver al Inicio")
                    .font(.system(size: 14, weight: .medium))
                    .padding(.horizontal, 24)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .padding(.top, 10)
            
            Spacer()
        }
    }
}

// Subvista: Tarjeta de Categoría
struct CategoryCardView: View {
    @Binding var group: ScannedCategoryGroup
    @State private var isExpanded: Bool = false
    
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                Toggle("", isOn: Binding(
                    get: { group.items.allSatisfy { $0.isSelected } },
                    set: { newValue in
                        for i in 0..<group.items.count {
                            group.items[i].isSelected = newValue
                        }
                    }
                ))
                .toggleStyle(.checkbox)
                
                Image(systemName: group.category.iconName)
                    .font(.system(size: 18))
                    .frame(width: 28)
                    .foregroundColor(.accentColor)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(group.category.rawValue)
                        .font(.system(size: 14, weight: .semibold))
                    Text(group.category.description)
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
                
                Spacer()
                
                Text(group.formattedTotalSize)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.primary)
                
                Button(action: {
                    withAnimation { isExpanded.toggle() }
                }) {
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.secondary)
                        .padding(4)
                }
                .buttonStyle(.plain)
            }
            .padding(14)
            .background(Color(nsColor: .controlBackgroundColor))
            
            if isExpanded {
                Divider()
                
                VStack(spacing: 0) {
                    ForEach($group.items) { $item in
                        HStack {
                            Toggle("", isOn: $item.isSelected)
                                .toggleStyle(.checkbox)
                            
                            Image(systemName: "folder")
                                .font(.system(size: 12))
                                .foregroundColor(.secondary)
                            
                            Text(item.name)
                                .font(.system(size: 12))
                                .lineLimit(1)
                            
                            Spacer()
                            
                            Text(item.formattedSize)
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                        }
                        .padding(.horizontal, 24)
                        .padding(.vertical, 8)
                        
                        Divider()
                            .padding(.leading, 40)
                    }
                }
                .background(Color(nsColor: .windowBackgroundColor).opacity(0.5))
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color.secondary.opacity(0.15), lineWidth: 1)
        )
    }
}
