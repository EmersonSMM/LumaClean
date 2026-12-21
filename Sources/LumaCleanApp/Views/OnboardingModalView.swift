import SwiftUI
import LumaCleanCore

public struct OnboardingModalView: View {
    @ObservedObject var viewModel: LumaCleanViewModel
    @ObservedObject var theme = AppTheme.shared
    
    public init(viewModel: LumaCleanViewModel) {
        self.viewModel = viewModel
    }
    
    public var body: some View {
        VStack(spacing: 24) {
            // Logo y bienvenida
            VStack(spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(theme.accentGradient)
                        .frame(width: 64, height: 64)
                        .shadow(color: theme.accentViolet.opacity(0.5), radius: 10, x: 0, y: 4)
                    
                    Image(systemName: "sparkles")
                        .font(.system(size: 32, weight: .bold))
                        .foregroundColor(.white)
                }
                
                Text("Bienvenido a LumaClean")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundColor(theme.textPrimary)
                
                Text("Configura tus preferencias iniciales para una experiencia óptima")
                    .font(.system(size: 13))
                    .foregroundColor(theme.textSecondary)
            }
            .padding(.top, 10)
            
            VStack(spacing: 16) {
                // 1. Selector de Idioma
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Idioma de la Aplicación")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(theme.textPrimary)
                        Text("Selecciona Español o Inglés")
                            .font(.system(size: 11))
                            .foregroundColor(theme.textMuted)
                    }
                    Spacer()
                    Picker("", selection: $viewModel.language) {
                        Text("Español").tag("es")
                        Text("English").tag("en")
                    }
                    .frame(width: 120)
                }
                .padding(12)
                .background(theme.backgroundCard)
                .cornerRadius(8)
                
                // 2. Permiso de Acceso Total al Disco (FDA)
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 12) {
                        Image(systemName: viewModel.hasFDA ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                            .font(.system(size: 20))
                            .foregroundColor(viewModel.hasFDA ? theme.statusSuccess : theme.statusWarning)
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Acceso Total al Disco (FDA)")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(theme.textPrimary)
                            Text(viewModel.hasFDA ? "Permiso otorgado correctamente." : "Necesario para examinar cachés protegidas y correo.")
                                .font(.system(size: 11))
                                .foregroundColor(theme.textMuted)
                        }
                        
                        Spacer()
                        
                        if !viewModel.hasFDA {
                            Button("Comprobar") {
                                viewModel.refreshSystemStats()
                            }
                            .buttonStyle(.bordered)
                            
                            Button("Abrir Ajustes") {
                                if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") {
                                    NSWorkspace.shared.open(url)
                                }
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(theme.accentLilac)
                        }
                    }
                    
                    if !viewModel.isInstalledInApplications {
                        Text("Nota: LumaClean debe estar instalada en /Aplicaciones para que macOS persista el permiso entre reinicios.")
                            .font(.system(size: 11))
                            .foregroundColor(theme.statusWarning)
                    }
                }
                .padding(12)
                .background(theme.backgroundCard)
                .cornerRadius(8)
                
                // 3. Iniciar con el Sistema
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Iniciar al arrancar el equipo")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(theme.textPrimary)
                        Text("Arranca en segundo plano con el monitor de la barra de menú")
                            .font(.system(size: 11))
                            .foregroundColor(theme.textMuted)
                    }
                    Spacer()
                    Toggle("", isOn: Binding(get: { viewModel.startAtLogin }, set: { _ in viewModel.toggleStartAtLogin() }))
                        .toggleStyle(.switch)
                }
                .padding(12)
                .background(theme.backgroundCard)
                .cornerRadius(8)
            }
            .padding(.horizontal, 10)
            
            // Botón de Inicio
            Button(action: {
                viewModel.completeOnboarding()
            }) {
                HStack {
                    Spacer()
                    Text("Comenzar a Optimizar")
                        .font(.system(size: 14, weight: .bold))
                    Spacer()
                }
                .padding(.vertical, 10)
                .background(theme.accentViolet)
                .foregroundColor(.white)
                .cornerRadius(8)
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 10)
            .padding(.bottom, 10)
        }
        .padding(24)
        .frame(width: 500)
        .background(theme.backgroundSecondary)
        .cornerRadius(14)
        .shadow(radius: 20)
    }
}
