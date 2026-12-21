import SwiftUI
import LumaCleanCore

public struct DashboardView: View {
    @ObservedObject var viewModel: LumaCleanViewModel
    @ObservedObject var theme = AppTheme.shared
    
    public init(viewModel: LumaCleanViewModel) {
        self.viewModel = viewModel
    }
    
    public var body: some View {
        VStack(spacing: 0) {
            if !viewModel.hasFDA {
                FDAOnboardingBanner(viewModel: viewModel)
            }
            
            ScrollView {
                VStack(spacing: 24) {
                    // Header de Bienvenida
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Panel de Inicio")
                                .font(.system(size: 26, weight: .bold))
                                .foregroundColor(theme.textPrimary)
                            Text("Diagnóstico instantáneo, salud del sistema y optimización general de tu Mac")
                                .font(.system(size: 13))
                                .foregroundColor(theme.textSecondary)
                        }
                        Spacer()
                        
                        // Botón de Purga Rápida de RAM inteligente con un clic
                        Button(action: {
                            viewModel.purgeRAMSmart()
                        }) {
                            HStack(spacing: 6) {
                                Image(systemName: "bolt.fill")
                                Text(viewModel.isOptimizingRAM ? "Optimizando..." : "Purgar RAM (1-Clic)")
                            }
                            .font(.system(size: 12, weight: .bold))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(theme.accentViolet)
                            .foregroundColor(.white)
                            .cornerRadius(8)
                        }
                        .disabled(viewModel.isOptimizingRAM)
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 28)
                    .padding(.top, 24)
                    
                    // Tarjetas de Métricas Rápidas
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
                        // Memoria RAM
                        MetricTile(
                            icon: "memorychip",
                            color: theme.accentLilac,
                            title: "Memoria RAM",
                            value: viewModel.memoryStats?.formattedUsed ?? "--",
                            subtitle: "\(viewModel.memoryStats?.formattedFree ?? "--") libres"
                        )
                        
                        // Almacenamiento Principal
                        MetricTile(
                            icon: "internaldrive.fill",
                            color: theme.accentViolet,
                            title: "Almacenamiento",
                            value: viewModel.diskStats?.formattedFree ?? "--",
                            subtitle: "Disponibles de \(viewModel.diskStats?.formattedTotal ?? "--")"
                        )
                        
                        // Permisos y Salvaguardas
                        MetricTile(
                            icon: viewModel.hasFDA ? "checkmark.shield.fill" : "exclamationmark.shield.fill",
                            color: viewModel.hasFDA ? theme.statusSuccess : theme.statusWarning,
                            title: "Seguridad y TCC",
                            value: viewModel.hasFDA ? "Acceso Total Activo" : "Acceso Parcial",
                            subtitle: viewModel.useTrash ? "Destino: Papelera" : "Destino: Purga Inmediata"
                        )
                    }
                    .padding(.horizontal, 28)
                    
                    // Hero Scanner Central
                    VStack(spacing: 18) {
                        ZStack {
                            Circle()
                                .fill(theme.accentLilac.opacity(0.12))
                                .frame(width: 190, height: 190)
                            
                            Circle()
                                .stroke(theme.accentLilac.opacity(0.3), lineWidth: 2)
                                .frame(width: 170, height: 170)
                            
                            Button(action: {
                                viewModel.selectTab(.flashClean)
                                viewModel.startJunkScan()
                            }) {
                                ZStack {
                                    Circle()
                                        .fill(theme.accentGradient)
                                        .frame(width: 136, height: 136)
                                        .shadow(color: theme.accentViolet.opacity(0.4), radius: 12, x: 0, y: 6)
                                    
                                    VStack(spacing: 6) {
                                        Image(systemName: "sparkles")
                                            .font(.system(size: 32, weight: .bold))
                                            .foregroundColor(.white)
                                        Text("Smart Scan")
                                            .font(.system(size: 14, weight: .bold))
                                            .foregroundColor(.white)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                        
                        Text("Inicia un análisis inteligente para detectar basura, cachés, duplicados y residuos.")
                            .font(.system(size: 13))
                            .foregroundColor(theme.textSecondary)
                    }
                    .padding(.vertical, 16)
                    
                    // Accesos Rápidos
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Módulos de Limpieza y Rendimiento")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(theme.textSecondary)
                        
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                            QuickActionCard(title: "Desinstalar Apps", icon: "trash.circle.fill", color: theme.statusDanger) {
                                viewModel.selectTab(.uninstaller)
                            }
                            QuickActionCard(title: "Archivos Grandes", icon: "doc.badge.arrow.up.fill", color: theme.accentLilac) {
                                viewModel.selectTab(.largeFiles)
                            }
                            QuickActionCard(title: "Buscar Duplicados", icon: "square.on.square.fill", color: theme.statusWarning) {
                                viewModel.selectTab(.duplicates)
                            }
                            QuickActionCard(title: "Elementos de Inicio", icon: "gearshape.circle.fill", color: theme.accentViolet) {
                                viewModel.showStartupSheet = true
                            }
                        }
                    }
                    .padding(.horizontal, 28)
                    .padding(.bottom, 24)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.backgroundPrimary)
        .sheet(isPresented: $viewModel.showStartupSheet) {
            StartupModalWrapper(viewModel: viewModel)
        }
    }
}

struct StartupModalWrapper: View {
    @ObservedObject var viewModel: LumaCleanViewModel
    @ObservedObject var theme = AppTheme.shared
    
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Gestión de Elementos de Inicio (LaunchAgents y Daemons)")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(theme.textPrimary)
                Spacer()
                Button("Cerrar") {
                    viewModel.showStartupSheet = false
                }
                .buttonStyle(.bordered)
            }
            .padding(16)
            .background(theme.backgroundSecondary)
            
            Divider().background(theme.borderSubtle)
            
            StartupView(viewModel: viewModel)
        }
        .frame(minWidth: 840, minHeight: 520)
        .background(theme.backgroundPrimary)
    }
}

struct MetricTile: View {
    @ObservedObject var theme = AppTheme.shared
    let icon: String
    let color: Color
    let title: String
    let value: String
    let subtitle: String
    
    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(color.opacity(0.15))
                    .frame(width: 42, height: 42)
                Image(systemName: icon)
                    .font(.system(size: 20))
                    .foregroundColor(color)
            }
            
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 11))
                    .foregroundColor(theme.textMuted)
                Text(value)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(theme.textPrimary)
                Text(subtitle)
                    .font(.system(size: 10))
                    .foregroundColor(theme.textSecondary)
            }
            Spacer()
        }
        .padding(14)
        .background(theme.backgroundCard)
        .cornerRadius(10)
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(theme.borderSubtle, lineWidth: 1)
        )
    }
}

struct QuickActionCard: View {
    @ObservedObject var theme = AppTheme.shared
    let title: String
    let icon: String
    let color: Color
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            VStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 24))
                    .foregroundColor(color)
                Text(title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(theme.textPrimary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(theme.backgroundCard)
            .cornerRadius(10)
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(theme.borderSubtle, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}
