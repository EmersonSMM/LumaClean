import SwiftUI

// MARK: - Secciones de la barra lateral

extension LumaTab {
    /// Agrupa las pestañas por intención para que la barra lateral se entienda de un vistazo.
    enum SidebarSection: String, CaseIterable, Identifiable {
        case cleaning = "Limpieza"
        case analysis = "Análisis"
        case system = "Sistema"
        var id: String { rawValue }

        var tabs: [LumaTab] {
            switch self {
            case .cleaning: return [.flashClean, .uninstaller, .largeFiles, .duplicates, .privacy]
            case .analysis: return [.diskAnalyzer]
            case .system: return [.toolkit, .shredder, .history]
            }
        }
    }
}

// MARK: - Estilos de botón y tarjeta compartidos

/// Botón principal: una sola acción destacada por pantalla.
struct LumaPrimaryButtonStyle: ButtonStyle {
    var tint: Color = AppTheme.shared.accentViolet
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .foregroundColor(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(tint.opacity(isEnabled ? (configuration.isPressed ? 0.75 : 1) : 0.35))
            )
            .contentShape(Rectangle())
    }
}

/// Botón secundario: acciones de apoyo, con borde discreto.
struct LumaSecondaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let theme = AppTheme.shared
        configuration.label
            .font(.system(size: 12, weight: .medium))
            .foregroundColor(theme.textPrimary.opacity(isEnabled ? 1 : 0.4))
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(configuration.isPressed ? theme.backgroundCardHover : theme.backgroundCard)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(theme.borderSubtle, lineWidth: 1)
            )
            .contentShape(Rectangle())
    }
}

extension View {
    /// Tarjeta estándar: mismo radio, relleno y borde en toda la app.
    func lumaCard(padding: CGFloat = 14) -> some View {
        let theme = AppTheme.shared
        return self
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous).fill(theme.backgroundCard)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(theme.borderSubtle, lineWidth: 1)
            )
    }
}

// MARK: - Franja de modo simulación

/// Recordatorio visible en cada pantalla mientras nada se borra de verdad.
struct DryRunStrip: View {
    @ObservedObject var theme = AppTheme.shared

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "eye.fill")
            Text("Modo simulación: se analiza todo, pero no se borra nada.")
            Spacer()
        }
        .font(.system(size: 12, weight: .medium))
        .foregroundColor(Color(red: 0.55, green: 0.78, blue: 1.0))
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .background(Color(red: 0.25, green: 0.50, blue: 0.95).opacity(0.14))
        .accessibilityElement(children: .combine)
    }
}
