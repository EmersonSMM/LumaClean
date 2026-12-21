import SwiftUI

public struct SidebarView: View {
    @ObservedObject var viewModel: AppViewModel
    
    public init(viewModel: AppViewModel) {
        self.viewModel = viewModel
    }
    
    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // Header del App
            HStack(spacing: 12) {
                ZStack {
                    LinearGradient(
                        colors: [Color.blue, Color.cyan],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .frame(width: 36, height: 36)
                    
                    Image(systemName: "sparkles")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(.white)
                }
                
                VStack(alignment: .leading, spacing: 2) {
                    Text("BuhoCloner")
                        .font(.system(size: 16, weight: .bold))
                    Text("Mac Cleaner & Tool")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 16)
            
            Divider()
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
            
            // Navegación de pestañas
            ScrollView {
                VStack(spacing: 4) {
                    ForEach(AppTab.allCases) { tab in
                        Button(action: {
                            viewModel.selectedTab = tab
                        }) {
                            HStack(spacing: 12) {
                                Image(systemName: tab.icon)
                                    .font(.system(size: 15))
                                    .frame(width: 22)
                                    .foregroundColor(viewModel.selectedTab == tab ? .white : .accentColor)
                                
                                Text(tab.rawValue)
                                    .font(.system(size: 13, weight: viewModel.selectedTab == tab ? .semibold : .regular))
                                    .foregroundColor(viewModel.selectedTab == tab ? .white : .primary)
                                
                                Spacer()
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .background(
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(viewModel.selectedTab == tab ? Color.accentColor : Color.clear)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 10)
            }
            
            Spacer()
            
            // Mini Widget de Sistema al pie de la barra lateral
            if let disk = viewModel.diskInfo {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Image(systemName: "internaldrive")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                        Text("Disco: \(disk.formattedFree) libres")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(.secondary)
                    }
                    
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Color.secondary.opacity(0.2))
                                .frame(height: 6)
                            
                            Capsule()
                                .fill(disk.usagePercentage > 0.85 ? Color.orange : Color.blue)
                                .frame(width: geo.size.width * CGFloat(disk.usagePercentage), height: 6)
                        }
                    }
                    .frame(height: 6)
                }
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color(nsColor: .controlBackgroundColor).opacity(0.6))
                )
                .padding(12)
            }
        }
        .frame(minWidth: 220, idealWidth: 230, maxWidth: 260)
        .background(Color(nsColor: .windowBackgroundColor).opacity(0.8))
    }
}
