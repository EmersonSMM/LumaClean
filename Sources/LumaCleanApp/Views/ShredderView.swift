import SwiftUI
import LumaCleanCore

public struct ShredderView: View {
    @ObservedObject var viewModel: LumaCleanViewModel
    @ObservedObject var theme = AppTheme.shared
    @State private var targetPath: String = ""
    
    public init(viewModel: LumaCleanViewModel) {
        self.viewModel = viewModel
    }
    
    public var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Sobrescribir y Eliminar")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(theme.textPrimary)
                    Text("Sobrescritura lógica con ceros y eliminación permanente")
                        .font(.system(size: 13))
                        .foregroundColor(theme.textSecondary)
                }
                Spacer()
            }
            .padding(.horizontal, 24)
            .padding(.top, 20)
            .padding(.bottom, 14)
            
            Divider()
                .background(theme.borderSubtle)
            
            VStack(spacing: 24) {
                Spacer()
                
                ZStack {
                    Circle()
                        .fill(theme.statusDanger.opacity(0.12))
                        .frame(width: 100, height: 100)
                    Image(systemName: "flame.circle.fill")
                        .font(.system(size: 58))
                        .foregroundColor(theme.statusDanger)
                }
                
                VStack(spacing: 8) {
                    Text("Destrucción Permanente de Documentos")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(theme.textPrimary)
                    Text("No garantiza eliminación física en SSD/APFS. Pueden persistir snapshots, copias de seguridad y otras copias del archivo.")
                        .font(.system(size: 12))
                        .foregroundColor(theme.textMuted)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 420)
                }
                
                HStack(spacing: 12) {
                    TextField("Ruta absoluta del archivo o selecciona uno...", text: $targetPath)
                        .textFieldStyle(.roundedBorder)
                        .frame(maxWidth: 380)
                    
                    Button("Seleccionar...") {
                        let panel = NSOpenPanel()
                        panel.allowsMultipleSelection = false
                        panel.canChooseDirectories = false
                        panel.canChooseFiles = true
                        if panel.runModal() == .OK, let url = panel.url {
                            targetPath = url.path
                        }
                    }
                    .buttonStyle(LumaSecondaryButtonStyle())
                    .tint(theme.accentLilac)
                }
                
                if !targetPath.isEmpty {
                    Button(role: .destructive, action: {
                        let url = URL(fileURLWithPath: targetPath)
                        viewModel.shredFile(url: url)
                        targetPath = ""
                    }) {
                        HStack(spacing: 6) {
                            Image(systemName: "flame.fill")
                            Text("Triturar y Destruir Archivo")
                        }
                        .font(.system(size: 13, weight: .bold))
                        .padding(.horizontal, 20)
                        .padding(.vertical, 8)
                        .background(theme.statusDanger)
                        .foregroundColor(.white)
                        .cornerRadius(8)
                    }
                    .buttonStyle(.plain)
                }
                
                Spacer()
            }
            .padding(32)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.backgroundPrimary)
    }
}
