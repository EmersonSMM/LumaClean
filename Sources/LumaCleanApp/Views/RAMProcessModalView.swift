import SwiftUI
import LumaCleanCore

public struct RAMProcessModalView: View {
    @ObservedObject var viewModel: LumaCleanViewModel
    @ObservedObject var theme = AppTheme.shared
    
    public init(viewModel: LumaCleanViewModel) {
        self.viewModel = viewModel
    }
    
    public var body: some View {
        VStack(spacing: 16) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Optimización de Memoria RAM")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(theme.textPrimary)
                    Text("Marca las aplicaciones que quieres cerrar. Se pide un cierre normal, nunca forzado.")
                        .font(.system(size: 12))
                        .foregroundColor(theme.textSecondary)
                }
                Spacer()
                Button(action: {
                    viewModel.showRAMProcessModal = false
                }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 18))
                        .foregroundColor(theme.textMuted)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 20)
            .padding(.top, 18)
            
            Divider()
                .background(theme.borderSubtle)
            
            // Lista de procesos
            List {
                ForEach($viewModel.runningProcesses) { $proc in
                    HStack(spacing: 10) {
                        if proc.isSystemCritical {
                            Image(systemName: "lock.shield.fill")
                                .font(.system(size: 14))
                                .foregroundColor(theme.statusSuccess)
                                .help("Proceso del sistema crítico protegido")
                        } else {
                            Toggle("", isOn: $proc.isSelected)
                                .toggleStyle(.checkbox)
                        }
                        
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(proc.name)
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundColor(theme.textPrimary)
                                if proc.isSystemCritical {
                                    Text("SISTEMA")
                                        .font(.system(size: 8, weight: .bold))
                                        .padding(.horizontal, 4)
                                        .padding(.vertical, 2)
                                        .background(theme.statusSuccess.opacity(0.2))
                                        .foregroundColor(theme.statusSuccess)
                                        .cornerRadius(4)
                                }
                            }
                            Text("PID: \(proc.id)")
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundColor(theme.textMuted)
                        }
                        
                        Spacer()
                        
                        Text(proc.formattedMemory)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(theme.accentLilac)
                    }
                    .padding(.vertical, 2)
                }
            }
            .listStyle(.inset)
            
            Divider()
                .background(theme.borderSubtle)
            
            // Footer con botones
            HStack {
                Button("Cancelar") {
                    viewModel.showRAMProcessModal = false
                }
                .buttonStyle(LumaSecondaryButtonStyle())
                
                Spacer()
                
                Button(action: {
                    viewModel.executeRAMOptimization()
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: "bolt.fill")
                        Text(viewModel.dryRunMode ? "Simular cierre" : "Cerrar Seleccionadas")
                    }
                    .font(.system(size: 13, weight: .bold))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(theme.accentViolet)
                    .foregroundColor(.white)
                    .cornerRadius(7)
                }
                .buttonStyle(.plain)
                .disabled(!viewModel.runningProcesses.contains { $0.isSelected })
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 16)
        }
        .frame(width: 520, height: 460)
        .background(theme.backgroundSecondary)
        .cornerRadius(12)
    }
}
