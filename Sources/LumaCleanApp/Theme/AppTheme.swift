import SwiftUI
import Combine

public enum ThemeOption: String, CaseIterable, Identifiable, Codable {
    case dark = "Oscuro (Lila)"
    case light = "Claro (Lila)"
    case system = "Sistema"
    
    public var id: String { rawValue }
}

/// Sistema centralizado de tokens de diseño y paleta lila/violeta
public final class AppTheme: ObservableObject {
    public static let shared = AppTheme()
    
    @Published public var themeOption: ThemeOption = .dark
    
    private init() {
        if let saved = UserDefaults.standard.string(forKey: "LumaCleanTheme"),
           let option = ThemeOption(rawValue: saved) {
            self.themeOption = option
        } else {
            self.themeOption = .dark
        }
    }
    
    public func setTheme(_ option: ThemeOption) {
        self.themeOption = option
        UserDefaults.standard.set(option.rawValue, forKey: "LumaCleanTheme")
    }
    
    public var isDark: Bool {
        switch themeOption {
        case .dark: return true
        case .light: return false
        case .system:
            return NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        }
    }
    
    // MARK: - Semantic Color Tokens
    
    public var backgroundPrimary: Color {
        isDark ? Color(red: 0.05, green: 0.04, blue: 0.10) : Color(red: 0.97, green: 0.96, blue: 0.99)
    }
    
    public var backgroundSecondary: Color {
        isDark ? Color(red: 0.09, green: 0.07, blue: 0.16) : Color(red: 1.0, green: 1.0, blue: 1.0)
    }
    
    public var backgroundCard: Color {
        isDark ? Color(red: 0.13, green: 0.11, blue: 0.23).opacity(0.85) : Color(red: 0.94, green: 0.92, blue: 0.98)
    }
    
    public var backgroundCardHover: Color {
        isDark ? Color(red: 0.18, green: 0.15, blue: 0.32) : Color(red: 0.90, green: 0.87, blue: 0.96)
    }
    
    public var accentLilac: Color {
        Color(red: 0.65, green: 0.55, blue: 0.98) // #A78BFA
    }
    
    public var accentViolet: Color {
        Color(red: 0.49, green: 0.23, blue: 0.93) // #7C3AED
    }
    
    public var accentGradient: LinearGradient {
        LinearGradient(
            colors: [accentViolet, accentLilac],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
    
    public var textPrimary: Color {
        isDark ? Color(red: 0.96, green: 0.95, blue: 1.0) : Color(red: 0.12, green: 0.10, blue: 0.25)
    }
    
    public var textSecondary: Color {
        isDark ? Color(red: 0.77, green: 0.71, blue: 0.99) : Color(red: 0.30, green: 0.16, blue: 0.55)
    }
    
    public var textMuted: Color {
        isDark ? Color(red: 0.55, green: 0.50, blue: 0.68) : Color(red: 0.45, green: 0.38, blue: 0.60)
    }
    
    public var borderSubtle: Color {
        isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.07)
    }
    
    public var borderAccent: Color {
        accentLilac.opacity(0.35)
    }
    
    public var statusSuccess: Color {
        Color(red: 0.10, green: 0.75, blue: 0.50)
    }
    
    public var statusWarning: Color {
        Color(red: 0.96, green: 0.62, blue: 0.10)
    }
    
    public var statusDanger: Color {
        Color(red: 0.94, green: 0.27, blue: 0.27)
    }
}
