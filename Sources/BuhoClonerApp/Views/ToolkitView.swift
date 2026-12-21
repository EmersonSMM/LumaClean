import SwiftUI
import AppKit
import BuhoClonerCore

public struct ToolkitView: View {
    @ObservedObject var viewModel: AppViewModel
    @State private var shredderFileURL: URL?
    @State private var isShredding: Bool = false
    
    public init(viewModel: AppViewModel) {
        self.viewModel = viewModel
    }
    
    public var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Kit de Herramientas")
                        .font(.system(size: 24, weight: .bold))
                    Text("Herramientas de diagnóstico, optimización de memoria y mantenimiento del sistema")
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                }
                Spacer()
                
                Button(action: {
                    viewModel.refreshSystemStats()
                }) {
                    Label("Actualizar Métricas", systemImage: "arrow.clockwise")
                        .font(.system(size: 12))
                }
                .buttonStyle(.bordered)
            }
            .padding(.horizontal, 28)
            .padding(.top, 24)
            .padding(.bottom, 16)
            
            Divider()
            
            ScrollView {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 18), GridItem(.flexible(), spacing: 18)], spacing: 18) {
                    
                    // Tarjeta 1: Liberar Memoria RAM
                    ToolkitCard(
                        icon: "memorychip",
                        iconColor: .purple,
                        title: "Liberar Memoria RAM",
                        description: "Desaloja páginas de memoria inactivas y fuerza la compresión para acelerar el sistema."
                    ) {
                        if let mem = viewModel.memoryInfo {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text("En uso: \(mem.formattedUsed)")
                                        .font(.system(size: 12, weight: .semibold))
                                    Spacer()
                                    Text("Libre: \(mem.formattedFree)")
                                        .font(.system(size: 12))
                                        .foregroundColor(.secondary)
                                }
                                
                                ProgressView(value: mem.usagePercentage)
                                    .tint(.purple)
                            }
                            .padding(.vertical, 4)
                        }
                        
                        Button(action: {
                            viewModel.freeUpRAM()
                        }) {
                            Label("Liberar RAM Ahora", systemImage: "bolt.fill")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.purple)
                    }
                    
                    // Tarjeta 2: Vaciar Caché DNS
                    ToolkitCard(
                        icon: "network",
                        iconColor: .blue,
                        title: "Vaciar Caché DNS",
                        description: "Resuelve problemas de conectividad o dominios no actualizados limpiando dscacheutil."
                    ) {
                        Spacer()
                        Button(action: {
                            viewModel.flushDNS()
                        }) {
                            Label("Vaciar Caché DNS", systemImage: "arrow.triangle.2.circlepath")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.blue)
                    }
                    
                    // Tarjeta 3: Almacenamiento Local
                    ToolkitCard(
                        icon: "internaldrive.fill",
                        iconColor: .teal,
                        title: "Almacenamiento de Disco",
                        description: "Métricas de capacidad total, espacio ocupado y disponible en el disco principal."
                    ) {
                        if let disk = viewModel.diskInfo {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text("Ocupado: \(disk.formattedUsed)")
                                        .font(.system(size: 12, weight: .semibold))
                                    Spacer()
                                    Text("Libre: \(disk.formattedFree)")
                                        .font(.system(size: 12))
                                        .foregroundColor(.secondary)
                                }
                                
                                ProgressView(value: disk.usagePercentage)
                                    .tint(.teal)
                                
                                Text("Total: \(disk.formattedTotal)")
                                    .font(.system(size: 11))
                                    .foregroundColor(.secondary)
                            }
                            .padding(.vertical, 4)
                        }
                        
                        Button(action: {
                            viewModel.selectedTab = .flashClean
                        }) {
                            Text("Limpiar Disco")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                    }
                    
                    // Tarjeta 4: Triturador de Archivos (File Shredder)
                    ToolkitCard(
                        icon: "doc.badge.gearshape",
                        iconColor: .red,
                        title: "Triturador de Archivos",
                        description: "Sobrescribe archivos con datos nulos antes de borrarlos para evitar su recuperación."
                    ) {
                        VStack(spacing: 8) {
                            if let url = shredderFileURL {
                                HStack {
                                    Image(systemName: "doc")
                                    Text(url.lastPathComponent)
                                        .font(.system(size: 11, weight: .semibold))
                                        .lineLimit(1)
                                    Spacer()
                                    Button("Cambiar") {
                                        selectFileToShred()
                                    }
                                    .buttonStyle(.plain)
                                    .font(.system(size: 11))
                                    .foregroundColor(.accentColor)
                                }
                                .padding(8)
                                .background(Color.secondary.opacity(0.1))
                                .cornerRadius(6)
                                
                                Button(role: .destructive, action: {
                                    shredFile()
                                }) {
                                    Label("Triturar Irrecuperable", systemImage: "flame.fill")
                                        .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(.red)
                            } else {
                                Button(action: {
                                    selectFileToShred()
                                }) {
                                    Label("Seleccionar Archivo...", systemImage: "doc.badge.plus")
                                        .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(.bordered)
                            }
                        }
                    }
                }
                .padding(24)
            }
        }
        .alert(isPresented: $viewModel.showAlert) {
            Alert(
                title: Text("BuhoCloner"),
                message: Text(viewModel.toolkitAlertMessage ?? ""),
                dismissButton: .default(Text("Aceptar"))
            )
        }
    }
    
    private func selectFileToShred() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK {
            shredderFileURL = panel.url
        }
    }
    
    private func shredFile() {
        guard let url = shredderFileURL else { return }
        let toolkit = SystemToolkit()
        let result = toolkit.shredFile(at: url, passes: 1)
        shredderFileURL = nil
        viewModel.toolkitAlertMessage = result.message
        viewModel.showAlert = true
        viewModel.refreshSystemStats()
    }
}

struct ToolkitCard<Content: View>: View {
    let icon: String
    let iconColor: Color
    let title: String
    let description: String
    @ViewBuilder let content: () -> Content
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(iconColor.opacity(0.15))
                        .frame(width: 36, height: 36)
                    
                    Image(systemName: icon)
                        .font(.system(size: 18))
                        .foregroundColor(iconColor)
                }
                
                Text(title)
                    .font(.system(size: 15, weight: .bold))
            }
            
            Text(description)
                .font(.system(size: 12))
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(minHeight: 32)
            
            Divider()
            
            content()
        }
        .padding(18)
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.secondary.opacity(0.12), lineWidth: 1)
        )
    }
}
