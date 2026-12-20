package com.example.askvocate.ui.theme

import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color

private val LightColors = lightColorScheme(
    primary = NavyPrimary,
    onPrimary = Color.White,
    primaryContainer = DocNavySoft,
    onPrimaryContainer = NavyDark,
    secondary = AmberAccent,
    onSecondary = Color.White,
    secondaryContainer = DocWarningSoft,
    onSecondaryContainer = AmberDark,
    background = BackgroundCream,
    onBackground = TextPrimary,
    surface = SurfaceWhite,
    onSurface = TextPrimary,
    surfaceVariant = DocSurface,
    onSurfaceVariant = TextSecondary,
    outline = BorderLight,
    outlineVariant = BorderLight,
    error = ErrorRed,
    onError = Color.White,
    errorContainer = DocErrorSoft,
    onErrorContainer = ErrorRed,
)

private val DarkColors = darkColorScheme(
    primary = NightNavy,
    onPrimary = Color(0xFF06205A),
    primaryContainer = NightNavyContainer,
    onPrimaryContainer = Color.White,
    secondary = NightAmber,
    onSecondary = Color(0xFF241A00),
    secondaryContainer = Color(0xFF3B2C06),
    onSecondaryContainer = NightAmber,
    background = NightBackground,
    onBackground = NightTextPrimary,
    surface = NightSurface,
    onSurface = NightTextPrimary,
    surfaceVariant = NightSurfaceVariant,
    onSurfaceVariant = NightTextSecondary,
    outline = NightOutline,
    outlineVariant = NightOutline,
    error = Color(0xFFF28B82),
    onError = Color(0xFF3B0907),
    errorContainer = Color(0xFF4A1512),
    onErrorContainer = Color(0xFFFFDAD6),
)

/**
 * Single Compose entry point for every migrated screen. Legacy View screens keep
 * using Theme.Askvocate; both read the same brand colours.
 *
 * <p>The legacy app is light-only (`Theme.Material3.Light`), so Compose defaults to
 * the light scheme to avoid mixed light/dark screens during the migration. Pass
 * `darkTheme = true` to preview [DarkColors] until the whole app supports dark mode.
 */
@Composable
fun AskvocateTheme(
    darkTheme: Boolean = false,
    content: @Composable () -> Unit,
) {
    MaterialTheme(
        colorScheme = if (darkTheme) DarkColors else LightColors,
        typography = AskvocateTypography,
        shapes = AskvocateShapes,
        content = content,
    )
}
