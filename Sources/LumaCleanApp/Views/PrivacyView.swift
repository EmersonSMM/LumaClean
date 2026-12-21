import SwiftUI
import LumaCleanCore

public struct PrivacyView: View {
    @ObservedObject var viewModel: LumaCleanViewModel
    @ObservedObject var theme = AppTheme.shared
    
    public init(viewModel: LumaCleanViewModel) {
        self.viewModel = viewModel
    }
    
    public var body: some View {
        VStack(spacing: 0) {
            FDAOnboardingBanner(viewModel: viewModel)
            
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Privacidad en Navegadores Web")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(theme.textPrimary)
                    Text("Limpieza de historiales de navegación, cookies y datos temporales")
                        .font(.system(size: 13))
                        .foregroundColor(theme.textSecondary)
                }
                Spacer()
                
                let selected = viewModel.privacyItems.filter { $0.isSelected }
                if !selected.isEmpty {
                    Button(action: {
                        viewModel.cleanPrivacy()
                    }) {
                        HStack(spacing: 6) {
                            Image(systemName: "sparkles")
                            Text("Limpiar Seleccionados")
                        }
                        .font(.system(size: 13, weight: .semibold))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(theme.accentViolet)
                        .foregroundColor(.white)
                        .cornerRadius(8)
                    }
                    .buttonStyle(.plain)
                }
                
                Button(action: {
                    viewModel.scanPrivacy()
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.clockwise")
                        Text(viewModel.privacyItems.isEmpty ? "Buscar Rastros" : "Escanear")
                    }
                    .font(.system(size: 13, weight: .semibold))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(theme.backgroundCard)
                    .foregroundColor(theme.textPrimary)
                    .cornerRadius(8)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 24)
            .padding(.top, 20)
            .padding(.bottom, 14)
            
            Divider()
                .background(theme.borderSubtle)
            
            if viewModel.privacyItems.isEmpty {
                VStack(spacing: 16) {
                    Spacer()
                    Image(systemName: "hand.raised.circle.fill")
                        .font(.system(size: 54))
                        .foregroundColor(theme.accentLilac.opacity(0.6))
                    Text("Protege tu privacidad examinando rastros de navegación")
                        .font(.system(size: 15))
                        .foregroundColor(theme.textSecondary)
                    Button("Escanear Rastros Web") {
                        viewModel.scanPrivacy()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(theme.accentViolet)
                    Spacer()
                }
            } else {
                List {
                    ForEach($viewModel.privacyItems) { $item in
                        HStack(spacing: 12) {
                            Toggle("", isOn: $item.isSelected)
                                .toggleStyle(.checkbox)
                            
                            Image(systemName: "globe")
                                .font(.system(size: 16))
                                .foregroundColor(theme.accentLilac)
                                .frame(width: 24)
                            
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(item.browser.rawValue) - \(item.title)")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(theme.textPrimary)
                                Text(item.url.path)
                                    .font(.system(size: 10))
                                    .foregroundColor(theme.textMuted)
                                    .lineLimit(1)
                            }
                            
                            Spacer()
                            
                            Text(item.formattedSize)
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(theme.textSecondary)
                        }
                        .padding(.vertical, 4)
                    }
                }
                .listStyle(.inset)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.backgroundPrimary)
    }
}
