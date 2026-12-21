import SwiftUI
import LumaCleanCore

public struct ToolkitView: View {
    @ObservedObject var viewModel: LumaCleanViewModel
    @ObservedObject var theme = AppTheme.shared
    
    public init(viewModel: LumaCleanViewModel) {
        self.viewModel = viewModel
    }
    
    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // Header
                VStack(alignment: .leading, spacing: 4) {
                    Text("Kit de Herramientas del Sistema")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(theme.textPrimary)
                    Text("Mantenimiento y diagnóstico de bajo nivel para acelerar y optimizar macOS")
                        .font(.system(size: 13))
                        .foregroundColor(theme.textSecondary)
                }
                .padding(.top, 20)
                
                Divider()
                    .background(theme.borderSubtle)
                
                // Cuadrícula de Herramientas
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 330), spacing: 16)], spacing: 16) {
                    // 1. Liberador Inteligente de RAM (Un Clic)
                    ramToolkitCard
                    
                    // 2. Gestor de Elementos de Inicio
                    startupToolkitCard
                    
                    // 3. Vaciador de Caché DNS
                    toolkitCard(
                        title: "Vaciar Caché DNS",
                        description: "Purga registros locales de nombres de dominio con dscacheutil y reinicia mDNSResponder.",
                        icon: "network",
                        actionTitle: "Vaciar DNS"
                    ) {
                        viewModel.flushDNS()
                    }
                    
                    // 4. Monitor de Métricas en Vivo con espaciado auditado
                    liveMetricsCard
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 28)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.backgroundPrimary)
        .onAppear {
            viewModel.updateHardwareMetrics()
        }
        .sheet(isPresented: $viewModel.showStartupSheet) {
            StartupModalWrapper(viewModel: viewModel)
        }
    }
    
    private var ramToolkitCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(theme.accentViolet.opacity(0.18))
                        .frame(width: 40, height: 40)
                    Image(systemName: "memorychip")
                        .font(.system(size: 18))
                        .foregroundColor(theme.accentLilac)
                }
                
                VStack(alignment: .leading, spacing: 2) {
                    Text("Liberar Memoria RAM")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(theme.textPrimary)
                    Text("Uso actual: \(viewModel.memoryStats?.formattedUsed ?? "--")")
                        .font(.system(size: 11))
                        .foregroundColor(theme.textMuted)
                }
                Spacer()
            }
            
            Text("Inspecciona tareas en segundo plano, helpers y actualizadores prescindibles y purga memoria inactiva.")
                .font(.system(size: 12))
                .foregroundColor(theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            
            Spacer()
            
            HStack(spacing: 10) {
                Button(action: {
                    viewModel.purgeRAMSmart()
                }) {
                    HStack {
                        Spacer()
                        Image(systemName: "bolt.fill")
                        Text(viewModel.isOptimizingRAM ? "Optimizando..." : "Purgar RAM (1 Clic)")
                            .font(.system(size: 12, weight: .bold))
                        Spacer()
                    }
                    .padding(.vertical, 8)
                    .background(theme.accentViolet)
                    .foregroundColor(.white)
                    .cornerRadius(6)
                }
                .disabled(viewModel.isOptimizingRAM)
                .buttonStyle(.plain)
                
                Button(action: {
                    viewModel.prepareRAMOptimization()
                }) {
                    Text("Ver Procesos")
                        .font(.system(size: 11, weight: .medium))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(theme.backgroundSecondary)
                        .foregroundColor(theme.accentLilac)
                        .cornerRadius(6)
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(theme.borderSubtle, lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
            }
            .padding(.bottom, 2)
        }
        .padding(16)
        .frame(minHeight: 180)
        .background(theme.backgroundCard)
        .cornerRadius(10)
    }
    
    private var startupToolkitCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(theme.accentLilac.opacity(0.18))
                        .frame(width: 40, height: 40)
                    Image(systemName: "gearshape.circle.fill")
                        .font(.system(size: 18))
                        .foregroundColor(theme.accentLilac)
                }
                
                VStack(alignment: .leading, spacing: 2) {
                    Text("Gestión de Elementos de Inicio")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(theme.textPrimary)
                    Text("\(viewModel.startupItems.filter { $0.isEnabled }.count) servicios activos")
                        .font(.system(size: 11))
                        .foregroundColor(theme.textMuted)
                }
                Spacer()
            }
            
            Text("Controla LaunchAgents, LaunchDaemons y Login Items que arrancan automáticamente con el equipo.")
                .font(.system(size: 12))
                .foregroundColor(theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            
            Spacer()
            
            Button(action: {
                viewModel.showStartupSheet = true
            }) {
                HStack {
                    Spacer()
                    Text("Administrar Servicios de Arranque")
                        .font(.system(size: 12, weight: .semibold))
                    Spacer()
                }
                .padding(.vertical, 8)
                .background(theme.accentViolet)
                .foregroundColor(.white)
                .cornerRadius(6)
            }
            .buttonStyle(.plain)
            .padding(.bottom, 2)
        }
        .padding(16)
        .frame(minHeight: 180)
        .background(theme.backgroundCard)
        .cornerRadius(10)
    }
    
    private func toolkitCard(
        title: String,
        description: String,
        icon: String,
        actionTitle: String,
        action: @escaping () -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(theme.accentViolet.opacity(0.18))
                        .frame(width: 40, height: 40)
                    Image(systemName: icon)
                        .font(.system(size: 18))
                        .foregroundColor(theme.accentLilac)
                }
                
                Text(title)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(theme.textPrimary)
            }
            
            Text(description)
                .font(.system(size: 12))
                .foregroundColor(theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            
            Spacer()
            
            Button(action: action) {
                HStack {
                    Spacer()
                    Text(actionTitle)
                        .font(.system(size: 12, weight: .semibold))
                    Spacer()
                }
                .padding(.vertical, 8)
                .background(theme.accentViolet)
                .foregroundColor(.white)
                .cornerRadius(6)
            }
            .buttonStyle(.plain)
            .padding(.bottom, 2)
        }
        .padding(16)
        .frame(minHeight: 180)
        .background(theme.backgroundCard)
        .cornerRadius(10)
    }
    
    private var liveMetricsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(theme.accentLilac.opacity(0.18))
                        .frame(width: 40, height: 40)
                    Image(systemName: "gauge.with.needle.fill")
                        .font(.system(size: 18))
                        .foregroundColor(theme.accentLilac)
                }
                
                Text("Diagnóstico de Hardware en Vivo")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(theme.textPrimary)
            }
            
            VStack(spacing: 6) {
                HStack {
                    Text("Carga CPU:")
                        .font(.system(size: 12))
                        .foregroundColor(theme.textMuted)
                    Spacer()
                    Text(String(format: "%.1f%%", viewModel.cpuLoadPercent))
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(theme.textPrimary)
                }
                
                HStack {
                    Text("Velocidad de Red:")
                        .font(.system(size: 12))
                        .foregroundColor(theme.textMuted)
                    Spacer()
                    Text("↓ \(viewModel.downloadSpeedText)  ↑ \(viewModel.uploadSpeedText)")
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundColor(theme.accentLilac)
                }
                
                HStack {
                    Text("Temperatura CPU:")
                        .font(.system(size: 12))
                        .foregroundColor(theme.textMuted)
                    Spacer()
                    Text(viewModel.cpuTempText)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(theme.textPrimary)
                }
                
                HStack {
                    Text("Ventilador:")
                        .font(.system(size: 12))
                        .foregroundColor(theme.textMuted)
                    Spacer()
                    Text(viewModel.fanSpeedText)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(theme.textPrimary)
                }
            }
            
            Spacer()
            
            // Botón con espaciado correcto respecto al margen (Auditado Sección 10)
            HStack {
                Spacer()
                Button(action: {
                    viewModel.updateHardwareMetrics()
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.clockwise")
                        Text("Actualizar Sensores")
                    }
                    .font(.system(size: 11, weight: .semibold))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(theme.backgroundSecondary)
                    .foregroundColor(theme.accentLilac)
                    .cornerRadius(6)
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(theme.borderSubtle, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
                Spacer()
            }
            .padding(.top, 4)
            .padding(.bottom, 4)
        }
        .padding(16)
        .frame(minHeight: 180)
        .background(theme.backgroundCard)
        .cornerRadius(10)
    }
}
