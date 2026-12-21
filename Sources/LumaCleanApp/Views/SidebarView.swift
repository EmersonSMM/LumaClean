import SwiftUI
import LumaCleanCore

public struct SidebarView: View {
    @ObservedObject var viewModel: LumaCleanViewModel
    @ObservedObject var theme = AppTheme.shared
    @State private var hovered: LumaTab?

    public init(viewModel: LumaCleanViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header

            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    row(.dashboard)

                    ForEach(LumaTab.SidebarSection.allCases) { section in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(section.rawValue.uppercased())
                                .font(.system(size: 10, weight: .semibold))
                                .tracking(0.8)
                                .foregroundColor(theme.textMuted)
                                .padding(.horizontal, 12)
                                .padding(.bottom, 2)
                            ForEach(section.tabs) { tab in row(tab) }
                        }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.top, 6)
                .padding(.bottom, 10)
            }

            VStack(spacing: 8) {
                trashCard
                volumesCard
                Divider().background(theme.borderSubtle)
                row(.settings)
            }
            .padding(.horizontal, 10)
            .padding(.bottom, 10)
        }
        .frame(minWidth: 230, idealWidth: 240, maxWidth: 270)
        .background(theme.backgroundSecondary)
    }

    // MARK: - Piezas

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(theme.accentGradient)
                        .frame(width: 34, height: 34)
                    Image(systemName: "sparkles")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(.white)
                }
                Text("LumaClean")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundColor(theme.textPrimary)
                Spacer()
            }
            if viewModel.dryRunMode {
                Label("Simulación activa", systemImage: "eye.fill")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(Color(red: 0.55, green: 0.78, blue: 1.0))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(Color(red: 0.25, green: 0.50, blue: 0.95).opacity(0.18)))
                    .help("No se borra nada. Puedes desactivarlo en Ajustes.")
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 8)
    }

    private func row(_ tab: LumaTab) -> some View {
        let selected = viewModel.selectedTab == tab
        return Button {
            viewModel.selectTab(tab)
        } label: {
            HStack(spacing: 10) {
                Image(systemName: tab.icon)
                    .font(.system(size: 14))
                    .frame(width: 20)
                    .foregroundColor(selected ? .white : theme.accentLilac)
                Text(tab.rawValue)
                    .font(.system(size: 13, weight: selected ? .semibold : .regular))
                    .foregroundColor(selected ? .white : theme.textPrimary)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(selected ? theme.accentViolet : (hovered == tab ? theme.backgroundCard : Color.clear))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { inside in hovered = inside ? tab : (hovered == tab ? nil : hovered) }
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    @ViewBuilder
    private var trashCard: some View {
        if viewModel.trashSizeBytes > 0 {
            VStack(alignment: .leading, spacing: 8) {
                Label("Papelera: \(ByteCountFormatter.string(fromByteCount: viewModel.trashSizeBytes, countStyle: .file))",
                      systemImage: "trash")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(theme.textSecondary)
                Button("Vaciar Papelera") { viewModel.emptyTrash() }
                    .buttonStyle(LumaSecondaryButtonStyle())
                    .frame(maxWidth: .infinity)
            }
            .lumaCard(padding: 10)
        } else if !viewModel.trashChecked {
            Button {
                viewModel.emptyTrash()
            } label: {
                Label("Revisar Papelera", systemImage: "trash")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(LumaSecondaryButtonStyle())
        }
    }

    private var volumesCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(viewModel.mountedVolumes.prefix(2)) { vol in
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Image(systemName: vol.typeIcon)
                            .font(.system(size: 11))
                            .foregroundColor(vol.isNetworkShare ? theme.statusWarning : theme.textMuted)
                        Text(vol.volumeName)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(theme.textSecondary)
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        Text("\(vol.formattedFree) libres")
                            .font(.system(size: 11))
                            .foregroundColor(vol.usagePercentage > 0.9 ? theme.statusWarning : theme.textMuted)
                            .lineLimit(1)
                    }
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(theme.borderSubtle)
                            Capsule()
                                .fill(vol.usagePercentage > 0.85 ? theme.statusWarning : theme.accentLilac)
                                .frame(width: geo.size.width * CGFloat(min(1.0, max(0.02, vol.usagePercentage))))
                        }
                    }
                    .frame(height: 4)
                    .accessibilityLabel("\(vol.volumeName), \(vol.formattedFree) libres")
                }
            }
        }
        .lumaCard(padding: 10)
    }
}
