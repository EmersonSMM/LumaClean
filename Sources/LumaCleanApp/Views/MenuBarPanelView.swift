import SwiftUI
import LumaCleanCore

public struct MenuBarPanelView: View {
    @ObservedObject var viewModel: LumaCleanViewModel
    @ObservedObject var theme = AppTheme.shared
    
    public var onOpenMainWindow: () -> Void
    public var onOpenSettings: () -> Void
    public var onQuit: () -> Void
    
    public init(
        viewModel: LumaCleanViewModel,
        onOpenMainWindow: @escaping () -> Void,
        onOpenSettings: @escaping () -> Void,
        onQuit: @escaping () -> Void
    ) {
        self.viewModel = viewModel
        self.onOpenMainWindow = onOpenMainWindow
        self.onOpenSettings = onOpenSettings
        self.onQuit = onQuit
    }
    
    public var body: some View {
        VStack(spacing: 12) {
            // Header del Widget
            HStack(spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(theme.accentGradient)
                        .frame(width: 22, height: 22)
                    Image(systemName: "sparkles")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(.white)
                }
                
                Text("LumaClean Monitor")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(theme.textPrimary)
                
                Spacer()
                
                Circle()
                    .fill(theme.statusSuccess)
                    .frame(width: 7, height: 7)
                Text("En Vivo")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(theme.textMuted)
            }
            .padding(.horizontal, 14)
            .padding(.top, 12)
            
            // Cuadrícula 2x2 de Tarjetas
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                // 1. Tarjeta CPU
                cpuCard
                
                // 2. Tarjeta RAM
                ramCard
                
                // 3. Tarjeta Red
                networkCard
                
                // 4. Tarjeta Disco
                diskCard
            }
            .padding(.horizontal, 12)
            
            // Fila de Papelera en la Barra de Menú
            if viewModel.trashSizeBytes > 0 {
                HStack(spacing: 8) {
                    Image(systemName: "trash")
                        .font(.system(size: 11))
                        .foregroundColor(theme.accentLilac)
                    Text("Papelera: \(ByteCountFormatter.string(fromByteCount: viewModel.trashSizeBytes, countStyle: .file)) (\(viewModel.trashItemCount))")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(theme.textSecondary)
                    
                    Spacer()
                    
                    Button(action: {
                        onOpenMainWindow()
                        viewModel.promptEmptyTrash()
                    }) {
                        Text("Vaciar")
                            .font(.system(size: 10, weight: .bold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(theme.statusDanger.opacity(0.85))
                            .foregroundColor(.white)
                            .cornerRadius(4)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 4)
            }
            
            Divider()
                .background(theme.borderSubtle)
            
            // Pie del Panel
            HStack {
                Button(action: {
                    onOpenSettings()
                }) {
                    Image(systemName: "gearshape")
                        .font(.system(size: 13))
                        .foregroundColor(theme.textMuted)
                        .padding(6)
                        .background(theme.backgroundCard)
                        .cornerRadius(6)
                }
                .buttonStyle(.plain)
                
                Spacer()
                
                Button(action: {
                    onOpenMainWindow()
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.up.forward.app")
                        Text("Abrir LumaClean")
                    }
                    .font(.system(size: 12, weight: .bold))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(theme.accentViolet)
                    .foregroundColor(.white)
                    .cornerRadius(6)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 12)
        }
        .frame(width: 320)
        .background(theme.backgroundSecondary)
        .cornerRadius(12)
        .onAppear {
            viewModel.updateHardwareMetrics()
            viewModel.refreshSystemStats()
        }
    }
    
    // MARK: - Tarjeta CPU
    private var cpuCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: "cpu")
                    .font(.system(size: 12))
                    .foregroundColor(theme.accentLilac)
                Text("CPU")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(theme.textPrimary)
                Spacer()
                Text(String(format: "%.0f%%", viewModel.cpuLoadPercent))
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundColor(theme.accentLilac)
            }
            
            // Barra de Carga CPU
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(theme.borderSubtle).frame(height: 4)
                    Capsule()
                        .fill(theme.accentGradient)
                        .frame(width: geo.size.width * CGFloat(min(1.0, viewModel.cpuLoadPercent / 100.0)), height: 4)
                }
            }
            .frame(height: 4)
            
            HStack {
                Text("Temp: \(viewModel.cpuTempText)")
                    .foregroundColor((viewModel.cpuTempCelsius ?? 0) > 80 ? theme.statusDanger : theme.textMuted)
                Spacer()
                Text("Fan: \(viewModel.fanSpeedText)")
            }
            .font(.system(size: 9))
            .foregroundColor(theme.textMuted)
        }
        .padding(10)
        .background(theme.backgroundCard)
        .cornerRadius(8)
    }
    
    // MARK: - Tarjeta RAM
    private var ramCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: "memorychip")
                    .font(.system(size: 12))
                    .foregroundColor(theme.accentLilac)
                Text("RAM")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(theme.textPrimary)
                Spacer()
                if let ram = viewModel.memoryStats {
                    Text(String(format: "%.0f%%", ram.usagePercentage * 100.0))
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundColor(theme.accentLilac)
                }
            }
            
            // Barra de Uso RAM
            if let ram = viewModel.memoryStats {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(theme.borderSubtle).frame(height: 4)
                        Capsule()
                            .fill(theme.accentGradient)
                            .frame(width: geo.size.width * CGFloat(ram.usagePercentage), height: 4)
                    }
                }
                .frame(height: 4)
            }
            
            HStack {
                if let ram = viewModel.memoryStats {
                    Text("\(ram.formattedUsed) / \(ram.formattedTotal)")
                        .font(.system(size: 9))
                        .foregroundColor(theme.textMuted)
                }
                Spacer()
                Button(action: {
                    onOpenMainWindow()
                    viewModel.selectedTab = .toolkit
                    viewModel.prepareRAMOptimization()
                }) {
                    Text("Liberar")
                        .font(.system(size: 9, weight: .bold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(theme.accentViolet.opacity(0.8))
                        .foregroundColor(.white)
                        .cornerRadius(4)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(10)
        .background(theme.backgroundCard)
        .cornerRadius(8)
    }
    
    // MARK: - Tarjeta Red
    private var networkCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: "network")
                    .font(.system(size: 12))
                    .foregroundColor(theme.accentLilac)
                Text("Red")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(theme.textPrimary)
                Spacer()
            }
            
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Image(systemName: "arrow.down")
                        .font(.system(size: 9))
                        .foregroundColor(theme.statusSuccess)
                    Text(viewModel.downloadSpeedText)
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundColor(theme.textPrimary)
                }
                HStack {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 9))
                        .foregroundColor(theme.accentLilac)
                    Text(viewModel.uploadSpeedText)
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundColor(theme.textPrimary)
                }
            }
        }
        .padding(10)
        .background(theme.backgroundCard)
        .cornerRadius(8)
    }
    
    // MARK: - Tarjeta Disco
    private var diskCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: "internaldrive")
                    .font(.system(size: 12))
                    .foregroundColor(theme.accentLilac)
                Text("Disco")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(theme.textPrimary)
                Spacer()
                if let disk = viewModel.diskStats {
                    Text(disk.formattedFree)
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundColor(theme.accentLilac)
                }
            }
            
            if let disk = viewModel.diskStats {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(theme.borderSubtle).frame(height: 4)
                        Capsule()
                            .fill(disk.usagePercentage > 0.85 ? theme.statusWarning : theme.accentLilac)
                            .frame(width: geo.size.width * CGFloat(disk.usagePercentage), height: 4)
                    }
                }
                .frame(height: 4)
                
                HStack {
                    Text("Libre de \(disk.formattedTotal)")
                        .font(.system(size: 9))
                        .foregroundColor(theme.textMuted)
                    Spacer()
                    Button(action: {
                        onOpenMainWindow()
                        viewModel.selectedTab = .flashClean
                        viewModel.startJunkScan()
                    }) {
                        Text("Limpiar")
                            .font(.system(size: 9, weight: .bold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(theme.accentViolet.opacity(0.8))
                            .foregroundColor(.white)
                            .cornerRadius(4)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(10)
        .background(theme.backgroundCard)
        .cornerRadius(8)
    }
}
