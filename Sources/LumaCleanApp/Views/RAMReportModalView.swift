import SwiftUI
import LumaCleanCore

public struct RAMReportModalView: View {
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
                    Text("Reporte de Liberación de Memoria")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(theme.textPrimary)
                    Text(viewModel.ramReport?.simulated == true ? "Simulación: no se cerró ninguna aplicación" : "Memoria medida antes y después, y aplicaciones cerradas")
                        .font(.system(size: 12))
                        .foregroundColor(theme.textSecondary)
                }
                Spacer()
                Button(action: {
                    viewModel.showRAMReportModal = false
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
            
            if let report = viewModel.ramReport {
                ScrollView {
                    VStack(spacing: 16) {
                        // Tarjeta Resumen Métricas
                        HStack(spacing: 16) {
                            VStack(spacing: 4) {
                                Text("Total Liberado")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(theme.textMuted)
                                Text(report.formattedTotalFreed)
                                    .font(.system(size: 22, weight: .bold, design: .rounded))
                                    .foregroundColor(theme.statusSuccess)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(12)
                            .background(theme.backgroundCard)
                            .cornerRadius(8)
                            
                            VStack(spacing: 4) {
                                Text("Antes")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(theme.textMuted)
                                Text(report.formattedBefore)
                                    .font(.system(size: 18, weight: .bold, design: .rounded))
                                    .foregroundColor(theme.textPrimary)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(12)
                            .background(theme.backgroundCard)
                            .cornerRadius(8)
                            
                            VStack(spacing: 4) {
                                Text("Después")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(theme.textMuted)
                                Text(report.formattedAfter)
                                    .font(.system(size: 18, weight: .bold, design: .rounded))
                                    .foregroundColor(theme.accentLilac)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(12)
                            .background(theme.backgroundCard)
                            .cornerRadius(8)
                        }
                        
                        // Lista de Procesos Cerrados
                        VStack(alignment: .leading, spacing: 8) {
                            Text(report.simulated ? "Se cerrarían (\(report.closedProcesses.count)):" : "Aplicaciones cerradas (\(report.closedProcesses.count)):")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(theme.textPrimary)
                            
                            if report.closedProcesses.isEmpty {
                                Text("No se cerró ninguna aplicación.")
                                    .font(.system(size: 12))
                                    .foregroundColor(theme.textMuted)
                                    .padding(.vertical, 4)
                            } else {
                                ForEach(report.closedProcesses) { proc in
                                    HStack {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundColor(theme.statusSuccess)
                                        Text(proc.name)
                                            .font(.system(size: 12, weight: .medium))
                                            .foregroundColor(theme.textPrimary)
                                        Text("(PID: \(proc.id))")
                                            .font(.system(size: 10, design: .monospaced))
                                            .foregroundColor(theme.textMuted)
                                        Spacer()
                                        Text(proc.formattedMemory)
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundColor(theme.accentLilac)
                                    }
                                    .padding(8)
                                    .background(theme.backgroundCard.opacity(0.6))
                                    .cornerRadius(6)
                                }
                            }
                        }
                        
                        // Lista de Procesos Protegidos / No Cerrados
                        if !report.failedProcesses.isEmpty {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("No se cerraron (\(report.failedProcesses.count)):")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundColor(theme.statusWarning)
                                
                                ForEach(report.failedProcesses) { proc in
                                    HStack {
                                        Image(systemName: "exclamationmark.shield.fill")
                                            .foregroundColor(theme.statusWarning)
                                        Text(proc.name)
                                            .font(.system(size: 12, weight: .medium))
                                            .foregroundColor(theme.textPrimary)
                                        Spacer()
                                        Text(proc.reason)
                                            .font(.system(size: 11))
                                            .foregroundColor(theme.textMuted)
                                    }
                                    .padding(8)
                                    .background(theme.backgroundCard.opacity(0.6))
                                    .cornerRadius(6)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                }
            }
            
            Divider()
                .background(theme.borderSubtle)
            
            HStack {
                Spacer()
                Button("Entendido") {
                    viewModel.showRAMReportModal = false
                }
                .buttonStyle(.borderedProminent)
                .tint(theme.accentViolet)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 16)
        }
        .frame(width: 520, height: 480)
        .background(theme.backgroundSecondary)
        .cornerRadius(12)
    }
}
