import SwiftUI

// MARK: - Appearance

enum AppearanceMode: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: return "跟随系统"
        case .light: return "浅色"
        case .dark: return "深色"
        }
    }

    var iconName: String {
        switch self {
        case .system: return "circle.lefthalf.filled"
        case .light: return "sun.max.fill"
        case .dark: return "moon.fill"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: opacity
        )
    }
}

// MARK: - Palette

struct Palette {
    let isDark: Bool

    let windowBG: Color
    let panelBG: Color
    let panelStroke: Color

    let textPrimary: Color
    let textSecondary: Color
    let textTertiary: Color

    let chipBG: Color
    let chipText: Color
    let divider: Color
    let track: Color

    let brand: Color
    let brandDeep: Color
    let brandSoft: Color
    let buttonText: Color

    let study: Color
    let studyDeep: Color
    let studySoft: Color

    let rest: Color
    let restDeep: Color
    let restSoft: Color

    let paraiba: Color
    let paraibaDeep: Color
    let paraibaSoft: Color

    let fieldBG: Color
    let fieldStroke: Color
    let shadow: Color
    let error: Color
    let dim: Color
    let controlFill: Color
    let controlStroke: Color

    init(isDark: Bool,
         windowBG: Color,
         panelBG: Color,
         panelStroke: Color,
         textPrimary: Color,
         textSecondary: Color,
         textTertiary: Color,
         chipBG: Color,
         chipText: Color,
         divider: Color,
         track: Color,
         brand: Color,
         brandDeep: Color,
         brandSoft: Color,
         buttonText: Color,
         study: Color,
         studyDeep: Color,
         studySoft: Color,
         rest: Color,
         restDeep: Color,
         restSoft: Color,
         paraiba: Color,
         paraibaDeep: Color,
         paraibaSoft: Color,
         fieldBG: Color,
         fieldStroke: Color,
         shadow: Color,
         error: Color,
         dim: Color,
         controlFill: Color,
         controlStroke: Color) {
        self.isDark = isDark
        self.windowBG = windowBG
        self.panelBG = panelBG
        self.panelStroke = panelStroke
        self.textPrimary = textPrimary
        self.textSecondary = textSecondary
        self.textTertiary = textTertiary
        self.chipBG = chipBG
        self.chipText = chipText
        self.divider = divider
        self.track = track
        self.brand = brand
        self.brandDeep = brandDeep
        self.brandSoft = brandSoft
        self.buttonText = buttonText
        self.study = study
        self.studyDeep = studyDeep
        self.studySoft = studySoft
        self.rest = rest
        self.restDeep = restDeep
        self.restSoft = restSoft
        self.paraiba = paraiba
        self.paraibaDeep = paraibaDeep
        self.paraibaSoft = paraibaSoft
        self.fieldBG = fieldBG
        self.fieldStroke = fieldStroke
        self.shadow = shadow
        self.error = error
        self.dim = dim
        self.controlFill = controlFill
        self.controlStroke = controlStroke
    }

    init(scheme: ColorScheme) {
        self = scheme == .dark ? .dark : .light
    }

    func accent(for phase: PomodoroPhase) -> Color {
        phase == .rest ? rest : study
    }

    func deepAccent(for phase: PomodoroPhase) -> Color {
        phase == .rest ? restDeep : studyDeep
    }

    func softAccent(for phase: PomodoroPhase) -> Color {
        phase == .rest ? restSoft : studySoft
    }
}

extension Palette {
    static let light = Palette(
        isDark: false,
        windowBG: Color(hex: 0xFBFCFE),
        panelBG: Color(hex: 0xFFFFFF),
        panelStroke: Color(hex: 0xE7EBF3),
        textPrimary: Color(hex: 0x19202D),
        textSecondary: Color(hex: 0x7C8598),
        textTertiary: Color(hex: 0xA5ADBC),
        chipBG: Color(hex: 0xF0F3F8),
        chipText: Color(hex: 0x3E4758),
        divider: Color(hex: 0xECEFF5),
        track: Color(hex: 0xE9EDF5),
        brand: Color(hex: 0x3F7DFF),
        brandDeep: Color(hex: 0x2C63E6),
        brandSoft: Color(hex: 0xEAF1FF),
        buttonText: Color.white,
        study: Color(hex: 0x3F7DFF),
        studyDeep: Color(hex: 0x1B4FCB),
        studySoft: Color(hex: 0xE8F0FF),
        rest: Color(hex: 0xF0A04B),
        restDeep: Color(hex: 0xD97615),
        restSoft: Color(hex: 0xFFF2E2),
        paraiba: Color(hex: 0x15E0D5),
        paraibaDeep: Color(hex: 0x039CA5),
        paraibaSoft: Color(hex: 0xE3FFFB),
        fieldBG: Color(hex: 0xF4F6FA),
        fieldStroke: Color(hex: 0xDDE4EF),
        shadow: Color.black.opacity(0.16),
        error: Color(hex: 0xD4493E),
        dim: Color.black.opacity(0.22),
        controlFill: Color(hex: 0xF0F3F8),
        controlStroke: Color(hex: 0x19202D).opacity(0.72)
    )

    static let dark = Palette(
        isDark: true,
        windowBG: Color(hex: 0x0F131B),
        panelBG: Color(hex: 0x1A1F2B),
        panelStroke: Color(hex: 0x2A3345),
        textPrimary: Color(hex: 0xF4F7FD),
        textSecondary: Color(hex: 0x95A1B7),
        textTertiary: Color(hex: 0x6B7890),
        chipBG: Color(hex: 0x232A39),
        chipText: Color(hex: 0xC9D2E2),
        divider: Color(hex: 0x2A3140),
        track: Color(hex: 0x2B3242),
        brand: Color(hex: 0x84A8FF),
        brandDeep: Color(hex: 0x5A85F0),
        brandSoft: Color(hex: 0x1C2D50),
        buttonText: Color(hex: 0x07142F),
        study: Color(hex: 0x84A8FF),
        studyDeep: Color(hex: 0xC1D2FF),
        studySoft: Color(hex: 0x1C2D50),
        rest: Color(hex: 0xFFB765),
        restDeep: Color(hex: 0xFFD4A0),
        restSoft: Color(hex: 0x372B1D),
        paraiba: Color(hex: 0x2DE6DD),
        paraibaDeep: Color(hex: 0x63F5EA),
        paraibaSoft: Color(hex: 0x0E3438),
        fieldBG: Color(hex: 0x141A25),
        fieldStroke: Color(hex: 0x323C4F),
        shadow: Color.black.opacity(0.55),
        error: Color(hex: 0xFF796D),
        dim: Color.black.opacity(0.50),
        controlFill: Color(hex: 0x262E3E),
        controlStroke: Color(hex: 0xA9B7D4)
    )

    /// The brief "Paráiba" highlight used three times when a phase ends.
    static let flash = Palette(
        isDark: false,
        windowBG: Color(hex: 0x15E0D5),
        panelBG: Color(hex: 0x15E0D5),
        panelStroke: Color(hex: 0x7BFFF5),
        textPrimary: Color(hex: 0x03383B),
        textSecondary: Color(hex: 0x075759),
        textTertiary: Color(hex: 0x0B6D6F),
        chipBG: Color(hex: 0x49F3EB),
        chipText: Color(hex: 0x053B3D),
        divider: Color(hex: 0x67F7F0),
        track: Color.white.opacity(0.35),
        brand: Color(hex: 0x053B3D),
        brandDeep: Color(hex: 0x022B2D),
        brandSoft: Color.white.opacity(0.24),
        buttonText: Color(hex: 0x03383B),
        study: Color(hex: 0x06484D),
        studyDeep: Color(hex: 0x043336),
        studySoft: Color.white.opacity(0.25),
        rest: Color(hex: 0x06484D),
        restDeep: Color(hex: 0x043336),
        restSoft: Color.white.opacity(0.25),
        paraiba: Color(hex: 0x15E0D5),
        paraibaDeep: Color(hex: 0x037E85),
        paraibaSoft: Color(hex: 0xB8FFF7),
        fieldBG: Color.white.opacity(0.30),
        fieldStroke: Color(hex: 0x24B8B5),
        shadow: Color.black.opacity(0.18),
        error: Color(hex: 0x8B1A12),
        dim: Color.black.opacity(0.18),
        controlFill: Color.white.opacity(0.26),
        controlStroke: Color(hex: 0x053B3D)
    )
}
