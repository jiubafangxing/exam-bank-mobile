import SwiftUI

/// 与 shared/design/tokens.json 一一对应。
enum Tokens {
    // MARK: - 基础色
    static let primary = Color(hex: 0x7BB661)
    static let primaryDeep = Color(hex: 0x4F7A33)
    static let primaryDark = Color(hex: 0x62963F)
    static let primaryLight = Color(hex: 0x9CCB84)
    static let primarySoft = Color(hex: 0xE2EFD8)
    static let background = Color(hex: 0xF5F4EB)
    static let surface = Color(hex: 0xFFFDF6)
    static let surfaceAlt = Color(hex: 0xFBF7E8)
    static let textPrimary = Color(hex: 0x23271F)
    static let textSecondary = Color(hex: 0x8B9180)
    static let textTertiary = Color(hex: 0xAEB4A4)
    static let border = Color(hex: 0xE8E7DC)
    static let borderStrong = Color(hex: 0xC7DFB4)
    static let success = Color(hex: 0x62963F)
    static let successSoft = Color(hex: 0xE2EFD8)
    static let warning = Color(hex: 0xA87417)
    static let warningSoft = Color(hex: 0xFBF0D5)
    static let danger = Color(hex: 0xC65F4A)
    static let dangerSoft = Color(hex: 0xF9E7E1)
    static let info = Color(hex: 0x6D28D9)
    static let infoSoft = Color(hex: 0xF5F3FF)
    static let pink = Color(hex: 0xC77D5A)
    static let pinkSoft = Color(hex: 0xF8EDE4)

    // MARK: - 扩展色板
    static let accent = Color(hex: 0xF0B23E)
    static let accentSoft = Color(hex: 0xFBF0D5)
    static let coral = Color(hex: 0xC65F4A)
    static let coralSoft = Color(hex: 0xF9E7E1)
    static let violet = Color(hex: 0x7C5CFC)
    static let violetSoft = Color(hex: 0xF0EDFF)
    static let amber = Color(hex: 0xE9A23B)
    static let amberSoft = Color(hex: 0xFBF0D5)
    static let sky = Color(hex: 0x6B9F8E)
    static let skySoft = Color(hex: 0xE9F3EE)
    static let slate = Color(hex: 0x7B806F)
    static let slateSoft = Color(hex: 0xF1F1E8)
    static let rose = Color(hex: 0xC77D5A)
    static let roseSoft = Color(hex: 0xF8EDE4)
    static let heroEnd = Color(hex: 0xFBF7E8)

    // MARK: - 小程序风格补充色
    static let onPrimary = Color(hex: 0x161A14)
    static let primaryLine = Color(hex: 0xC7DFB4)
    static let cream = Color(hex: 0xFBF7E8)

    // MARK: - 几何
    static let pagePadding: CGFloat = 16
    static let cardRadius: CGFloat = 22
    static let spacingXS: CGFloat = 4
    static let spacingSM: CGFloat = 8
    static let spacingMD: CGFloat = 12
    static let spacingLG: CGFloat = 16
    static let spacingXL: CGFloat = 24

    // MARK: - 渐变
    static let primaryGradient = LinearGradient(
        colors: [primary, Color(hex: 0x8FC57A)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    static let heroGradient = LinearGradient(
        colors: [primarySoft, cream, surface],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    static let accentGradient = LinearGradient(
        colors: [primary, accent],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    static let goldGradient = LinearGradient(
        colors: [warning, amber],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    static let successGradient = LinearGradient(
        colors: [success, Color(hex: 0x34D399)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    static let dangerGradient = LinearGradient(
        colors: [danger, coral],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    // MARK: - 阴影
    static let cardShadowColor = Color(hex: 0x23271F).opacity(0.06)
    static let cardShadowRadius: CGFloat = 12
    static let cardShadowY: CGFloat = 6
    static let heroShadowColor = primary.opacity(0.16)
    static let heroShadowRadius: CGFloat = 14
    static let heroShadowY: CGFloat = 8
    static let buttonShadowColor = primary.opacity(0.25)
    static let buttonShadowRadius: CGFloat = 10
    static let buttonShadowY: CGFloat = 6

    // MARK: - 图标色盘
    struct Palette {
        let color: Color
        let bg: Color
    }

    static let iconPalette: [Palette] = [
        Palette(color: primaryDark, bg: primarySoft),
        Palette(color: primaryDeep, bg: Color(hex: 0xEEF5E6)),
        Palette(color: warning, bg: warningSoft),
        Palette(color: coral, bg: coralSoft),
        Palette(color: slate, bg: slateSoft),
        Palette(color: sky, bg: skySoft),
        Palette(color: Color(hex: 0xB07A2A), bg: Color(hex: 0xF8EFDF)),
        Palette(color: Color(hex: 0x5E7A4A), bg: Color(hex: 0xEDF3E6))
    ]

    static func palette(_ index: Int) -> Palette {
        let count = iconPalette.count
        let safe = ((index % count) + count) % count
        return iconPalette[safe]
    }

    static func typeColor(_ type: String?) -> (fg: Color, bg: Color) {
        switch (type ?? "").uppercased() {
        case "MULTIPLE": return (Color(hex: 0x6D28D9), Color(hex: 0xF5F3FF))
        case "JUDGE": return (primaryDark, primarySoft)
        case "FILL": return (warning, warningSoft)
        case "ESSAY": return (coral, coralSoft)
        default: return (primaryDark, primarySoft)
        }
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: 1
        )
    }
}

extension View {
    func cardShadow() -> some View {
        shadow(
            color: Tokens.cardShadowColor,
            radius: Tokens.cardShadowRadius,
            x: 0,
            y: Tokens.cardShadowY
        )
    }

    func heroShadow() -> some View {
        shadow(
            color: Tokens.heroShadowColor,
            radius: Tokens.heroShadowRadius,
            x: 0,
            y: Tokens.heroShadowY
        )
    }
}
