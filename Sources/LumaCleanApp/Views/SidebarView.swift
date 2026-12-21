import SwiftUI
import LumaCleanCore

public struct SidebarView: View {
    @ObservedObject var viewModel: LumaCleanViewModel
    @ObservedObject var theme = AppTheme.shared
    
    public init(viewModel: LumaCleanViewModel) {
        self.viewModel = viewModel
    }
    
    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // Header con Logo LumaClean oficial
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(theme.accentGradient)
                        .frame(width: 38, height: 38)
                        .shadow(color: theme.accentLilac.opacity(0.4), radius: 6, x: 0, y: 2)
                    
                    Image(systemName: "sparkles")
                        .font(.system(size: 19, weight: .bold))
                        .foregroundColor(.white)
                }
                
                VStack(alignment: .leading, spacing: 2) {
                    Text("LumaClean")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundColor(theme.textPrimary)
                    Text("Clean & Optimize V2")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(theme.textMuted)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            
            // Indicador de Modo Simulación si está activo
            if viewModel.dryRunMode {
                HStack(spacing: 6) {
                    Image(systemName: "play.circle.fill")
                        .font(.system(size: 11))
                    Text("MODO SIMULACIÓN")
                        .font(.system(size: 10, weight: .bold))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Color.blue.opacity(0.18))
                .foregroundColor(.blue)
                .cornerRadius(6)
                .padding(.horizontal, 16)
            }
            
            Divider()
                .background(theme.borderSubtle)
                .padding(.horizontal, 16)
                .padding(.vertical, 2)
            
            // Lista de pestañas ordenada según especificación V2
            ScrollView {
                VStack(spacing: 3) {
                    ForEach(LumaTab.allCases) { tab in
                        Button(action: {
                            viewModel.selectTab(tab)
                        }) {
                            HStack(spacing: 12) {
                                Image(systemName: tab.icon)
                                    .font(.system(size: 14))
                                    .frame(width: 20)
                                    .foregroundColor(viewModel.selectedTab == tab ? .white : theme.accentLilac)
                                
                                Text(tab.rawValue)
                                    .font(.system(size: 13, weight: viewModel.selectedTab == tab ? .semibold : .regular))
                                    .foregroundColor(viewModel.selectedTab == tab ? .white : theme.textPrimary)
                                
                                Spacer()
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(viewModel.selectedTab == tab ? theme.accentViolet : Color.clear)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 10)
            }
            
            Spacer()
            
            // Notificación de Papelera si tiene archivos
            if viewModel.trashSizeBytes > 0 {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Image(systemName: "trash")
                            .font(.system(size: 11))
                            .foregroundColor(theme.accentLilac)
                        Text("Papelera: \(ByteCountFormatter.string(fromByteCount: viewModel.trashSizeBytes, countStyle: .file))")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(theme.textSecondary)
                        Spacer()
                    }
                    
                    Button(action: {
                        viewModel.emptyTrash()
                    }) {
                        HStack {
                            Spacer()
                            Text("Vaciar Papelera")
                                .font(.system(size: 10, weight: .bold))
                            Spacer()
                        }
                        .padding(.vertical, 4)
                        .background(theme.accentViolet.opacity(0.8))
                        .foregroundColor(.white)
                        .cornerRadius(5)
                    }
                    .buttonStyle(.plain)
                }
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(theme.backgroundCard)
                )
                .padding(.horizontal, 12)
                .padding(.bottom, 4)
            } else if !viewModel.trashChecked {
                Button("Revisar Papelera") { viewModel.emptyTrash() }
                    .font(.system(size: 11))
                    .padding(.horizontal, 16)
                    .padding(.bottom, 4)
            }

            // Widget de unidades y discos (Múltiples discos y unidades - Sección 6)
            VStack(alignment: .leading, spacing: 8) {
                ForEach(viewModel.mountedVolumes.prefix(2)) { vol in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Image(systemName: vol.typeIcon)
                                .font(.system(size: 11))
                                .foregroundColor(vol.isNetworkShare ? theme.statusWarning : theme.textMuted)
                            Text("\(vol.volumeName): \(vol.formattedFree) libres")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(theme.textSecondary)
                                .lineLimit(1)
                        }
                        
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(theme.borderSubtle)
                                    .frame(height: 4)
                                
                                Capsule()
                                    .fill(vol.usagePercentage > 0.85 ? theme.statusWarning : theme.accentLilac)
                                    .frame(width: geo.size.width * CGFloat(min(1.0, max(0.02, vol.usagePercentage))), height: 4)
                            }
                        }
                        .frame(height: 4)
                    }
                }
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(theme.backgroundCard)
            )
            .padding(.horizontal, 12)
            .padding(.bottom, 12)
        }
        .frame(minWidth: 230, idealWidth: 240, maxWidth: 270)
        .background(theme.backgroundSecondary)
    }
}
