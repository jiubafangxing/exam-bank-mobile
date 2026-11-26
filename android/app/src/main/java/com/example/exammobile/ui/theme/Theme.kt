package com.example.exammobile.ui.theme

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Typography
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.sp

/** 与 shared/design/tokens.json 一一对应的颜色令牌（小程序端奶油绿风格）。 */
object Tokens {
    val Primary = Color(0xFF7BB661)
    val PrimaryDeep = Color(0xFF4F7A33)
    val PrimaryDark = Color(0xFF62963F)
    val PrimaryLight = Color(0xFF9CCB84)
    val PrimarySoft = Color(0xFFE2EFD8)
    val PrimaryLine = Color(0xFFC7DFB4)
    val OnPrimary = Color(0xFF161A14)
    val Background = Color(0xFFF5F4EB)
    val Surface = Color(0xFFFFFDF6)
    val SurfaceAlt = Color(0xFFFBF7E8)
    val Cream = Color(0xFFFBF7E8)
    val TextPrimary = Color(0xFF23271F)
    val TextSecondary = Color(0xFF8B9180)
    val TextTertiary = Color(0xFFAEB4A4)
    val Border = Color(0xFFE8E7DC)
    val BorderStrong = Color(0xFFC7DFB4)
    val Success = Color(0xFF62963F)
    val SuccessSoft = Color(0xFFE2EFD8)
    val Warning = Color(0xFFA87417)
    val WarningSoft = Color(0xFFFBF0D5)
    val Danger = Color(0xFFC65F4A)
    val DangerSoft = Color(0xFFF9E7E1)
    val Info = Color(0xFF6D28D9)
    val InfoSoft = Color(0xFFF5F3FF)
    val Pink = Color(0xFFBE185D)
    val PinkSoft = Color(0xFFFDF2F8)
    val Overlay = Color(0x66000000)
    val White = Color(0xFFFFFFFF)

    val Accent = Color(0xFFF0B23E)
    val AccentSoft = Color(0xFFFBF0D5)
    val Coral = Color(0xFFC65F4A)
    val CoralSoft = Color(0xFFF9E7E1)
    val Violet = Color(0xFF7C5CFC)
    val VioletSoft = Color(0xFFF0EDFF)
    val Amber = Color(0xFFE9A23B)
    val AmberSoft = Color(0xFFFBF0D5)
    val Sky = Color(0xFF6B9F8E)
    val SkySoft = Color(0xFFE9F3EE)
    val Slate = Color(0xFF7B806F)
    val SlateSoft = Color(0xFFF1F1E8)
    val Rose = Color(0xFFC77D5A)
    val RoseSoft = Color(0xFFF8EDE4)
    val HeroEnd = Color(0xFFFBF7E8)

    /** 渐变（与 tokens.gradient 对应）：主视觉改为柔和奶油绿。 */
    val PrimaryGradient = Brush.linearGradient(listOf(Primary, Color(0xFF8FC57A)))
    val HeroGradient = Brush.linearGradient(listOf(PrimarySoft, Cream, Surface))
    val AccentGradient = Brush.linearGradient(listOf(Primary, Accent))
    val SuccessGradient = Brush.linearGradient(listOf(Success, Color(0xFF8FC57A)))
    val DangerGradient = Brush.linearGradient(listOf(Danger, Color(0xFFE59A83)))
    val GoldGradient = Brush.linearGradient(listOf(Warning, Amber))

    /** 首页/快捷入口配色盘。 */
    data class Palette(val color: Color, val bg: Color)

    val iconPalette = listOf(
        Palette(PrimaryDark, PrimarySoft),
        Palette(PrimaryDeep, Color(0xFFEEF5E6)),
        Palette(Warning, WarningSoft),
        Palette(Coral, CoralSoft),
        Palette(Slate, SlateSoft),
        Palette(Sky, SkySoft),
        Palette(Color(0xFFB07A2A), Color(0xFFF8EFDF)),
        Palette(Color(0xFF5E7A4A), Color(0xFFEDF3E6))
    )

    fun palette(index: Int): Palette = iconPalette[index.mod(iconPalette.size)]

    fun typeColor(type: String): Pair<Color, Color> = when (type.uppercase()) {
        "SINGLE" -> PrimaryDark to PrimarySoft
        "MULTIPLE" -> Color(0xFF6D28D9) to Color(0xFFF5F3FF)
        "JUDGE" -> Success to SuccessSoft
        "FILL" -> Warning to WarningSoft
        "ESSAY" -> Coral to CoralSoft
        else -> PrimaryDark to PrimarySoft
    }
}

private val ColorScheme = lightColorScheme(
    primary = Tokens.Primary,
    onPrimary = Tokens.OnPrimary,
    primaryContainer = Tokens.PrimarySoft,
    onPrimaryContainer = Tokens.PrimaryDeep,
    secondary = Tokens.Accent,
    onSecondary = Tokens.OnPrimary,
    secondaryContainer = Tokens.AccentSoft,
    tertiary = Tokens.Violet,
    background = Tokens.Background,
    onBackground = Tokens.TextPrimary,
    surface = Tokens.Surface,
    onSurface = Tokens.TextPrimary,
    surfaceVariant = Tokens.SurfaceAlt,
    onSurfaceVariant = Tokens.TextSecondary,
    outline = Tokens.Border,
    outlineVariant = Tokens.BorderStrong,
    error = Tokens.Danger,
    onError = Color.White,
    errorContainer = Tokens.DangerSoft,
    onErrorContainer = Tokens.Danger
)

private val AppTypography = Typography(
    displaySmall = TextStyle(fontSize = 24.sp, fontWeight = FontWeight.Bold, color = Tokens.TextPrimary),
    headlineSmall = TextStyle(fontSize = 20.sp, fontWeight = FontWeight.SemiBold, color = Tokens.TextPrimary),
    titleLarge = TextStyle(fontSize = 17.sp, fontWeight = FontWeight.SemiBold, color = Tokens.TextPrimary),
    titleMedium = TextStyle(fontSize = 16.sp, fontWeight = FontWeight.Medium, color = Tokens.TextPrimary),
    bodyLarge = TextStyle(fontSize = 15.sp, fontWeight = FontWeight.Normal, color = Tokens.TextPrimary),
    bodyMedium = TextStyle(fontSize = 14.sp, fontWeight = FontWeight.Normal, color = Tokens.TextPrimary),
    bodySmall = TextStyle(fontSize = 13.sp, fontWeight = FontWeight.Normal, color = Tokens.TextSecondary),
    labelSmall = TextStyle(fontSize = 11.sp, fontWeight = FontWeight.Medium, color = Tokens.TextSecondary)
)

@Composable
fun ExamMobileTheme(content: @Composable () -> Unit) {
    // 本产品为浅色教育类界面，固定浅色主题以与三端保持一致
    @Suppress("UNUSED_VARIABLE")
    val dark = isSystemInDarkTheme()
    MaterialTheme(colorScheme = ColorScheme, typography = AppTypography, content = content)
}
