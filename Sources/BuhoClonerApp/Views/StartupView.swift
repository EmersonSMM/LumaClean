import SwiftUI
import BuhoClonerCore

public struct StartupView: View {
    @ObservedObject var viewModel: AppViewModel
    
    public init(viewModel: AppViewModel) {
        self.viewModel = viewModel
    }
    
    public var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Elementos de Inicio")
                        .font(.system(size: 24, weight: .bold))
                    Text("Administra aplicaciones y servicios que se inician automáticamente al encender tu Mac")
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                }
                Spacer()
                
                Button(action: {
                    viewModel.loadStartupItems()
                }) {
                    Label("Recargar", systemImage: "arrow.clockwise")
                        .font(.system(size: 12))
                }
                .buttonStyle(.bordered)
            }
            .padding(.horizontal, 28)
            .padding(.top, 24)
            .padding(.bottom, 16)
            
            Divider()
            
            if viewModel.startupItems.isEmpty {
                VStack(spacing: 16) {
                    Spacer()
                    Image(systemName: "gearshape.circle")
                        .font(.system(size: 52))
                        .foregroundColor(.secondary)
                    Text("Controla el arranque de tu Mac")
                        .font(.system(size: 16, weight: .semibold))
                    Text("Haz clic en 'Cargar Elementos' para inspeccionar LaunchAgents y Daemons.")
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                    Button("Cargar Elementos de Inicio") {
                        viewModel.loadStartupItems()
                    }
                    .buttonStyle(.borderedProminent)
                    Spacer()
                }
            } else {
                List {
                    ForEach(viewModel.startupItems) { item in
                        HStack(spacing: 14) {
                            Image(systemName: item.itemType.iconName)
                                .font(.system(size: 18))
                                .foregroundColor(.accentColor)
                                .frame(width: 24)
                            
                            VStack(alignment: .leading, spacing: 3) {
                                Text(item.name)
                                    .font(.system(size: 13, weight: .semibold))
                                Text(item.id)
                                    .font(.system(size: 11))
                                    .foregroundColor(.secondary)
                                    .lineLimit(1)
                                
                                if let exec = item.executablePath {
                                    Text(exec)
                                        .font(.system(size: 10, design: .monospaced))
                                        .foregroundColor(.secondary.opacity(0.8))
                                        .lineLimit(1)
                                }
                            }
                            
                            Spacer()
                            
                            Text(item.itemType.rawValue)
                                .font(.system(size: 10))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Color.secondary.opacity(0.12))
                                .cornerRadius(6)
                            
                            Toggle("", isOn: Binding(
                                get: { item.isEnabled },
                                set: { _ in viewModel.toggleStartupItem(item) }
                            ))
                            .toggleStyle(.switch)
                        }
                        .padding(.vertical, 6)
                    }
                }
            }
        }
        .onAppear {
            if viewModel.startupItems.isEmpty {
                viewModel.loadStartupItems()
            }
        }
    }
}
