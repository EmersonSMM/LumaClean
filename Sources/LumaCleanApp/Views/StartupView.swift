import SwiftUI
import LumaCleanCore

public struct StartupView: View {
    @ObservedObject var viewModel: LumaCleanViewModel
    @ObservedObject var theme = AppTheme.shared
    
    @State private var filterCategory: String = "Todos"
    
    public init(viewModel: LumaCleanViewModel) {
        self.viewModel = viewModel
    }
    
    public var filteredItems: [LumaStartupItem] {
        switch filterCategory {
        case "Activos":
            return viewModel.startupItems.filter { $0.isEnabled }
        case "Desactivados":
            return viewModel.startupItems.filter { !$0.isEnabled }
        case "Terceros":
            return viewModel.startupItems.filter { !$0.isProtected }
        case "Sistema":
            return viewModel.startupItems.filter { $0.isProtected }
        default:
            return viewModel.startupItems
        }
    }
    
    public var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Gestor de Elementos de Inicio")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(theme.textPrimary)
                    Text("Gestiona servicios de usuario y de sistema. macOS solicita autorización para los servicios del sistema.")
                        .font(.system(size: 13))
                        .foregroundColor(theme.textSecondary)
                }
                Spacer()
                
                Button(action: {
                    viewModel.loadStartupItems()
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.clockwise")
                        Text(viewModel.isStartupLoading ? "Cargando..." : "Recargar")
                    }
                    .font(.system(size: 13, weight: .semibold))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(theme.accentViolet)
                    .foregroundColor(.white)
                    .cornerRadius(8)
                }
                .disabled(viewModel.isStartupLoading || viewModel.isStartupChanging)
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 24)
            .padding(.top, 20)
            .padding(.bottom, 12)
            
            // Barra de filtros
            HStack(spacing: 12) {
                Picker("Filtro", selection: $filterCategory) {
                    Text("Todos (\(viewModel.startupItems.count))").tag("Todos")
                    Text("Habilitados (\(viewModel.startupItems.filter { $0.isEnabled }.count))").tag("Activos")
                    Text("Desactivados (\(viewModel.startupItems.filter { !$0.isEnabled }.count))").tag("Desactivados")
                    Text("Terceros (\(viewModel.startupItems.filter { !$0.isProtected }.count))").tag("Terceros")
                    Text("Sistema Apple (\(viewModel.startupItems.filter { $0.isProtected }.count))").tag("Sistema")
                }
                .pickerStyle(.segmented)
                
                Spacer()
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 12)
            
            Divider()
                .background(theme.borderSubtle)
            
            if viewModel.isStartupLoading && viewModel.startupItems.isEmpty {
                VStack(spacing: 16) {
                    Spacer()
                    ProgressView()
                        .scaleEffect(1.2)
                        .tint(theme.accentLilac)
                    Text("Examinando LaunchAgents y LaunchDaemons del sistema...")
                        .font(.system(size: 13))
                        .foregroundColor(theme.textSecondary)
                    Spacer()
                }
            } else if filteredItems.isEmpty {
                VStack(spacing: 16) {
                    Spacer()
                    Image(systemName: "gearshape.circle.fill")
                        .font(.system(size: 54))
                        .foregroundColor(theme.accentLilac.opacity(0.6))
                    Text("No hay elementos para el filtro seleccionado")
                        .font(.system(size: 15))
                        .foregroundColor(theme.textSecondary)
                    Button("Recargar Elementos") {
                        viewModel.loadStartupItems()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(theme.accentViolet)
                    Spacer()
                }
            } else {
                List {
                    ForEach(filteredItems) { item in
                        HStack(spacing: 12) {
                            Image(systemName: item.itemType.iconName)
                                .font(.system(size: 16))
                                .foregroundColor(item.isProtected ? theme.textMuted : theme.accentLilac)
                                .frame(width: 24)
                            
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(item.name)
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundColor(theme.textPrimary)
                                    
                                    if item.isProtected {
                                        Text("APPLE / SISTEMA")
                                            .font(.system(size: 8, weight: .bold))
                                            .padding(.horizontal, 5)
                                            .padding(.vertical, 2)
                                            .background(Color.blue.opacity(0.18))
                                            .foregroundColor(.blue)
                                            .cornerRadius(4)
                                    } else if item.requiresAdmin {
                                        Text("ADMIN")
                                            .font(.system(size: 8, weight: .bold))
                                            .padding(.horizontal, 4)
                                            .padding(.vertical, 2)
                                            .background(theme.statusWarning.opacity(0.2))
                                            .foregroundColor(theme.statusWarning)
                                            .cornerRadius(4)
                                    }
                                }
                                
                                HStack(spacing: 8) {
                                    Text(item.developer)
                                        .font(.system(size: 10, weight: .medium))
                                        .foregroundColor(theme.textSecondary)
                                    
                                    Text("•")
                                        .font(.system(size: 10))
                                        .foregroundColor(theme.textMuted)
                                    
                                    Text(item.plistURL.path)
                                        .font(.system(size: 10))
                                        .foregroundColor(theme.textMuted)
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                }
                            }
                            
                            Spacer()
                            
                            Text(item.itemType.rawValue)
                                .font(.system(size: 10, weight: .medium))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                                .background(theme.backgroundCard)
                                .cornerRadius(4)
                                .foregroundColor(theme.textSecondary)
                            
                            if !item.isStateKnown {
                                Text("Estado sin verificar").font(.caption).foregroundColor(theme.statusWarning)
                            }
                            // Conmutador Activar / Desactivar (Reversible)
                            Toggle("", isOn: Binding(
                                get: { item.isEnabled },
                                set: { _ in viewModel.toggleStartupItem(item) }
                            ))
                            .toggleStyle(.switch)
                            .disabled(item.isProtected || !item.isStateKnown || viewModel.isStartupChanging)
                            
                            // Botón Eliminar / Purgar definitivo para ítems no del sistema
                            if !item.isProtected {
                                Button(action: {
                                    viewModel.deleteStartupItem(item)
                                }) {
                                    Image(systemName: "trash")
                                        .font(.system(size: 11))
                                        .foregroundColor(theme.statusDanger)
                                        .padding(6)
                                        .background(theme.statusDanger.opacity(0.12))
                                        .cornerRadius(6)
                                }
                                .buttonStyle(.plain)
                                .disabled(viewModel.isStartupChanging)
                                .help(item.itemType == .systemDaemon ? "Eliminar permanentemente con autorización de administrador" : "Eliminar según el destino configurado")
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
                .listStyle(.inset)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.backgroundPrimary)
        .onAppear {
            if viewModel.startupItems.isEmpty {
                viewModel.loadStartupItems()
            }
        }
    }
}
