import SwiftUI
import LumaCleanCore

public struct EmptyTrashModalView: View {
    @ObservedObject var viewModel: LumaCleanViewModel
    @ObservedObject var theme = AppTheme.shared
    
    public init(viewModel: LumaCleanViewModel) {
        self.viewModel = viewModel
    }
    
    public var body: some View {
        VStack(spacing: 20) {
            // Cabecera con icono
            HStack(spacing: 16) {
                ZStack {
                    Circle()
                        .fill(theme.statusDanger.opacity(0.15))
                        .frame(width: 52, height: 52)
                    Image(systemName: "trash.fill")
                        .font(.system(size: 26))
                        .foregroundColor(theme.statusDanger)
                }
                
                VStack(alignment: .leading, spacing: 3) {
                    Text("¿Vaciar la Papelera de macOS?")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(theme.textPrimary)
                    Text("Esta acción es irreversible y liberará espacio en disco.")
                        .font(.system(size: 12))
                        .foregroundColor(theme.textSecondary)
                }
                Spacer()
            }
            
            // Tarjeta de Resumen
            VStack(spacing: 10) {
                HStack {
                    Text("Elementos en Papelera:")
                        .font(.system(size: 13))
                        .foregroundColor(theme.textSecondary)
                    Spacer()
                    Text("\(viewModel.trashItemCount) archivos / carpetas")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(theme.textPrimary)
                }
                
                HStack {
                    Text("Espacio a recuperar:")
                        .font(.system(size: 13))
                        .foregroundColor(theme.textSecondary)
                    Spacer()
                    Text(ByteCountFormatter.string(fromByteCount: viewModel.trashSizeBytes, countStyle: .file))
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(theme.accentLilac)
                }
                
                Divider()
                    .background(theme.borderSubtle)
                
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.system(size: 11))
                        .foregroundColor(theme.statusWarning)
                    Text("Se borrará permanentemente el contenido de estas papeleras, incluidas las de discos externos:\n" + viewModel.trashLocations.joined(separator: "\n"))
                        .font(.system(size: 11))
                        .foregroundColor(theme.textMuted)
                }
            }
            .padding(14)
            .background(theme.backgroundCard)
            .cornerRadius(10)
            
            // Indicador de Progreso si está en ejecución
            if viewModel.isEmptyingTrash {
                VStack(alignment: .leading, spacing: 6) {
                    ProgressView(value: viewModel.trashProgress)
                        .tint(theme.accentLilac)
                    Text(viewModel.trashProgressText)
                        .font(.system(size: 11))
                        .foregroundColor(theme.textSecondary)
                        .lineLimit(1)
                }
            }
            
            // Botones de Acción
            if !viewModel.trashAccessWarning.isEmpty {
                Text(viewModel.trashAccessWarning).font(.caption).foregroundColor(.orange)
            }
            HStack(spacing: 12) {
                Button("Cancelar") {
                    viewModel.showEmptyTrashConfirm = false
                }
                .keyboardShortcut(.cancelAction)
                .disabled(viewModel.isEmptyingTrash)
                
                Spacer()
                
                Button(action: {
                    viewModel.confirmEmptyTrash()
                }) {
                    HStack(spacing: 6) {
                        if viewModel.isEmptyingTrash {
                            ProgressView()
                                .scaleEffect(0.7)
                        } else {
                            Image(systemName: "trash")
                        }
                        Text(viewModel.isEmptyingTrash ? "Vaciando..." : "Vaciar Papelera")
                            .font(.system(size: 13, weight: .bold))
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .tint(theme.statusDanger)
                .disabled(viewModel.isEmptyingTrash)
}
        }
        .padding(24)
        .frame(width: 460)
        .background(theme.backgroundSecondary)
        .cornerRadius(14)
        .interactiveDismissDisabled(viewModel.isEmptyingTrash)
}
}
