package com.example.askvocate.ui.documents

import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Check
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil.compose.AsyncImage
import com.example.askvocate.R
import com.example.askvocate.ui.theme.AskvocateTheme
import com.example.askvocate.ui.theme.NavyPrimary
import java.time.Instant
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import kotlin.math.roundToInt

// ── Redesign palette ──────────────────────────────────────────────────

private val DarkNavy = Color(0xFF0C1B4D)
private val MutedInk = Color(0xFF66708A)
private val CardWhite = Color(0xFFFFFFFF)
private val CardOutline = Color(0xFFE7ECF9)
private val BgTop = Color(0xFFF8F9FE)
private val BgMid = Color(0xFFF0F3FE)
private val BgBottom = Color(0xFFE7ECFC)

private val VaultNavy = Color(0xFF06184F)
private val VaultBlue = Color(0xFF0C2D93)
private val VaultGlow = Color(0xFF1D52DB)
private val VaultLabel = Color(0xFFA8BFFF)

private val VerifiedInk = Color(0xFF0E9F6E)
private val VerifiedSoft = Color(0xFFDCF7E9)
private val PendingInk = Color(0xFFC47A0A)
private val PendingSoft = Color(0xFFFEF1D6)
private val ErrorInk = Color(0xFFD6334C)
private val ErrorSoft = Color(0xFFFDE5EA)
private val NeutralInk = Color(0xFF5B6A85)
private val NeutralSoft = Color(0xFFEEF2F8)
private val AccentNeutral = Color(0xFFC9D4EA)
private val IconBoxStart = Color(0xFFE9EFFF)
private val IconBoxEnd = Color(0xFFDCE5FC)
private val ChevronWell = Color(0xFFF0F4FE)

/**
 * My Documents — the flagship screen migrated to Compose.
 *
 * The Fragment still owns pickers, camera, QR scanner, selfie and the API; it feeds
 * [MyDocsUiState] into this screen. Every interaction is a callback back to the fragment,
 * so the existing upload/verification behaviour is unchanged.
 */
@Composable
fun MyDocumentsScreen(
    state: MyDocsUiState,
    onBack: () -> Unit,
    onRefresh: () -> Unit,
    onRetryLoad: () -> Unit,
    onOpenDocument: (MyDocument) -> Unit,
    onCheckStatus: () -> Unit,
    onRetryQr: (String) -> Unit,
    onChooseQrPhoto: (String) -> Unit,
    onOpenHelp: () -> Unit,
    onScanCard: (String) -> Unit,
    onStartSelfie: () -> Unit,
    onChooseFront: () -> Unit,
    onChooseBack: () -> Unit,
    onSubmit: () -> Unit,
    onShowMedia: (String, String) -> Unit,
    onDownload: (String, String) -> Unit,
    onRevealAadhaar: () -> Unit,
    onRevealPan: () -> Unit,
    onRevealEnrollment: () -> Unit,
    loadPreview: suspend (String, String) -> ImageBitmap?,
) {
    val selected = state.selected
    VaultBackground {
        Scaffold(
            topBar = {
                DocumentsHeader(
                    title = selected?.title ?: "My Documents",
                    subtitle = selected?.let(::detailSubtitle) ?: "Your secure document vault",
                    refreshing = state.refreshing,
                    enabled = !state.busy,
                    onBack = onBack,
                    onRefresh = onRefresh,
                )
            },
            containerColor = Color.Transparent,
        ) { padding ->
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .padding(padding),
            ) {
                when {
                    state.initialLoading -> SkeletonState()
                    state.loadError != null && state.docs.isEmpty() && selected == null ->
                        ErrorState(message = state.loadError, onRetry = onRetryLoad)
                    selected == null -> CatalogueContent(
                        docs = state.docs,
                        onOpenDocument = onOpenDocument,
                    )
                    else -> DetailContent(
                        state = state,
                        doc = selected,
                        onCheckStatus = onCheckStatus,
                        onRetryQr = onRetryQr,
                        onChooseQrPhoto = onChooseQrPhoto,
                        onOpenHelp = onOpenHelp,
                        onScanCard = onScanCard,
                        onStartSelfie = onStartSelfie,
                        onChooseFront = onChooseFront,
                        onChooseBack = onChooseBack,
                        onSubmit = onSubmit,
                        onShowMedia = onShowMedia,
                        onDownload = onDownload,
                        onRevealAadhaar = onRevealAadhaar,
                        onRevealPan = onRevealPan,
                        onRevealEnrollment = onRevealEnrollment,
                        loadPreview = loadPreview,
                    )
                }

                state.busyTitle?.let { title ->
                    BusyOverlay(title = title, detail = state.busyDetail.orEmpty())
                }
            }
        }
    }
}

// ── Background ────────────────────────────────────────────────────────

@Composable
private fun VaultBackground(content: @Composable () -> Unit) {
    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(
                Brush.verticalGradient(listOf(BgTop, BgMid, BgBottom)),
            ),
    ) {
        Canvas(modifier = Modifier.fillMaxSize()) {
            val w = size.width
            val h = size.height
            // Soft lavender-blue glow, top-right.
            drawCircle(
                brush = Brush.radialGradient(
                    colors = listOf(Color(0x66DDE6FF), Color(0x00DDE6FF)),
                    center = Offset(w * 1.02f, h * 0.04f),
                    radius = w * 0.62f,
                ),
                radius = w * 0.62f,
                center = Offset(w * 1.02f, h * 0.04f),
            )
            // Soft curve, bottom-left.
            drawOval(
                brush = Brush.radialGradient(
                    colors = listOf(Color(0x55CFDBFF), Color(0x00CFDBFF)),
                    center = Offset(w * 0.15f, h * 0.98f),
                    radius = w * 0.85f,
                ),
                topLeft = Offset(-w * 0.35f, h * 0.78f),
                size = Size(w * 1.25f, h * 0.42f),
            )
            // Subtle arc, lower-right.
            drawCircle(
                brush = Brush.radialGradient(
                    colors = listOf(Color(0x44E3EAFF), Color(0x00E3EAFF)),
                    center = Offset(w * 0.95f, h * 0.82f),
                    radius = w * 0.45f,
                ),
                radius = w * 0.45f,
                center = Offset(w * 0.95f, h * 0.82f),
            )
        }
        content()
    }
}

// ── Header ────────────────────────────────────────────────────────────

@Composable
private fun DocumentsHeader(
    title: String,
    subtitle: String,
    refreshing: Boolean,
    enabled: Boolean,
    onBack: () -> Unit,
    onRefresh: () -> Unit,
) {
    Column(modifier = Modifier.statusBarsPadding().fillMaxWidth()) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(start = 16.dp, end = 16.dp, top = 12.dp, bottom = 10.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            CircleIconButton(onClick = onBack) {
                Icon(
                    painter = painterResource(R.drawable.ic_back),
                    contentDescription = "Back",
                    tint = DarkNavy,
                )
            }
            Spacer(Modifier.width(14.dp))
            Column(modifier = Modifier.weight(1f)) {
                Text(
                    text = title,
                    style = MaterialTheme.typography.titleLarge.copy(
                        fontSize = 24.sp,
                        lineHeight = 28.sp,
                    ),
                    fontWeight = FontWeight.Bold,
                    color = DarkNavy,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                )
                Spacer(Modifier.height(2.dp))
                Text(
                    text = subtitle,
                    style = MaterialTheme.typography.bodySmall.copy(fontSize = 13.sp),
                    color = MutedInk,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                )
            }
            Spacer(Modifier.width(10.dp))
            if (refreshing) {
                Surface(
                    shape = CircleShape,
                    color = CardWhite,
                    shadowElevation = 6.dp,
                    modifier = Modifier.size(48.dp),
                ) {
                    Box(contentAlignment = Alignment.Center) {
                        CircularProgressIndicator(
                            modifier = Modifier.size(22.dp),
                            color = NavyPrimary,
                            strokeWidth = 2.5.dp,
                        )
                    }
                }
            } else {
                CircleIconButton(onClick = onRefresh, enabled = enabled) {
                    Icon(
                        painter = painterResource(R.drawable.ic_refresh),
                        contentDescription = "Refresh documents",
                        tint = DarkNavy,
                    )
                }
            }
        }
        if (refreshing) {
            LinearProgressIndicator(
                modifier = Modifier.fillMaxWidth().height(2.dp),
                color = NavyPrimary,
                trackColor = Color.Transparent,
            )
        }
    }
}

@Composable
private fun CircleIconButton(
    onClick: () -> Unit,
    enabled: Boolean = true,
    content: @Composable () -> Unit,
) {
    Surface(
        shape = CircleShape,
        color = CardWhite,
        shadowElevation = 6.dp,
        modifier = Modifier.size(48.dp),
    ) {
        IconButton(
            onClick = onClick,
            enabled = enabled,
            modifier = Modifier.fillMaxSize(),
        ) {
            content()
        }
    }
}

// ── Catalogue ─────────────────────────────────────────────────────────

@Composable
private fun CatalogueContent(docs: List<MyDocument>, onOpenDocument: (MyDocument) -> Unit) {
    val identityTypes = setOf("AADHAAR", "PAN", "SELFIE")
    val identity = docs.filter { it.type in identityTypes }
    val barEnrollment = docs.filter { it.requirementGroup == "BAR_ENROLLMENT" }
    val requiredLegal = docs.filter {
        it.required && it.requirementGroup == null && it.type !in identityTypes
    }
    val optional = docs.filter {
        !it.required && it.requirementGroup == null && it.type !in identityTypes
    }
    val requiredTotal = identity.size + (if (barEnrollment.isEmpty()) 0 else 1) + requiredLegal.size
    val requiredDone = identity.count { it.status == "VERIFIED" } +
        (if (barEnrollment.any { it.status == "VERIFIED" }) 1 else 0) +
        requiredLegal.count { it.status == "VERIFIED" }

    LazyColumn(
        modifier = Modifier.fillMaxSize(),
        contentPadding = PaddingValues(start = 20.dp, end = 20.dp, top = 12.dp, bottom = 44.dp),
    ) {
        item { VaultCard(requiredDone = requiredDone, requiredTotal = requiredTotal) }

        if (identity.isNotEmpty()) {
            item { SectionHeader("Identity Verification", "Verify these first – they unlock the rest.") }
            items(identity, key = { it.type }) { doc ->
                DocumentCard(doc = doc, optional = false, onClick = { onOpenDocument(doc) })
            }
        }
        if (requiredLegal.isNotEmpty() || barEnrollment.isNotEmpty()) {
            item { SectionHeader("Required Legal Docs", "Complete these to finish verification.") }
            items(requiredLegal, key = { it.type }) { doc ->
                DocumentCard(doc = doc, optional = false, onClick = { onOpenDocument(doc) })
            }
            if (barEnrollment.isNotEmpty()) {
                item { BarEnrollmentCard(items = barEnrollment, onOpen = onOpenDocument) }
            }
        }
        if (optional.isNotEmpty()) {
            item { SectionHeader("Optional", "Not required. You can add these any time.") }
            items(optional, key = { it.type }) { doc ->
                DocumentCard(doc = doc, optional = true, onClick = { onOpenDocument(doc) })
            }
        }
    }
}

@Composable
private fun VaultCard(requiredDone: Int, requiredTotal: Int) {
    val target = if (requiredTotal == 0) 0f else requiredDone.toFloat() / requiredTotal
    val progress by animateFloatAsState(
        targetValue = target.coerceIn(0f, 1f),
        animationSpec = tween(durationMillis = 700),
        label = "vault-progress",
    )

    Box(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(28.dp))
            .background(Brush.linearGradient(listOf(VaultNavy, VaultBlue, VaultGlow))),
    ) {
        Canvas(modifier = Modifier.matchParentSize()) {
            drawCircle(
                brush = Brush.radialGradient(
                    colors = listOf(Color(0x665C8CFF), Color(0x00000000)),
                    center = Offset(size.width * 0.96f, size.height * 0.08f),
                    radius = size.width * 0.55f,
                ),
                radius = size.width * 0.55f,
                center = Offset(size.width * 0.96f, size.height * 0.08f),
            )
        }
        Row(
            modifier = Modifier.padding(horizontal = 18.dp, vertical = 20.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            VaultIllustration()
            Spacer(Modifier.width(14.dp))
            Column(modifier = Modifier.weight(1f)) {
                Text(
                    text = "YOUR VAULT",
                    style = MaterialTheme.typography.labelSmall.copy(
                        fontSize = 11.sp,
                        letterSpacing = 1.2.sp,
                    ),
                    fontWeight = FontWeight.Bold,
                    color = VaultLabel,
                )
                Spacer(Modifier.height(6.dp))
                Text(
                    text = "Documents, all in one place",
                    style = MaterialTheme.typography.titleLarge.copy(
                        fontSize = 21.sp,
                        lineHeight = 25.sp,
                    ),
                    fontWeight = FontWeight.Bold,
                    color = Color.White,
                )
                Spacer(Modifier.height(6.dp))
                Text(
                    text = "$requiredDone of $requiredTotal required documents complete  •  " +
                        "Select a document to view its status.",
                    style = MaterialTheme.typography.bodySmall.copy(
                        fontSize = 12.5.sp,
                        lineHeight = 18.sp,
                    ),
                    color = Color.White.copy(alpha = 0.86f),
                )
                Spacer(Modifier.height(14.dp))
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Box(
                        modifier = Modifier
                            .weight(1f)
                            .height(8.dp)
                            .clip(RoundedCornerShape(100.dp))
                            .background(Color.White.copy(alpha = 0.22f)),
                    ) {
                        Box(
                            modifier = Modifier
                                .fillMaxHeight()
                                .fillMaxWidth(progress)
                                .clip(RoundedCornerShape(100.dp))
                                .background(
                                    Brush.horizontalGradient(
                                        listOf(Color(0xFF6FA6FF), Color(0xFFA6C6FF)),
                                    ),
                                ),
                        )
                    }
                    Spacer(Modifier.width(12.dp))
                    Text(
                        text = "${(progress * 100).roundToInt()}%",
                        style = MaterialTheme.typography.labelMedium,
                        fontWeight = FontWeight.Bold,
                        color = Color.White,
                    )
                }
            }
        }
    }
}

@Composable
private fun VaultIllustration() {
    Box(
        modifier = Modifier.size(width = 96.dp, height = 112.dp),
        contentAlignment = Alignment.Center,
    ) {
        Box(
            modifier = Modifier
                .size(88.dp)
                .clip(CircleShape)
                .background(
                    Brush.radialGradient(
                        listOf(Color(0x665C8CFF), Color(0x00000000)),
                    ),
                ),
        )
        // Back cards
        Box(
            modifier = Modifier
                .size(width = 62.dp, height = 78.dp)
                .rotate(-12f)
                .offset(x = (-8).dp, y = 4.dp)
                .clip(RoundedCornerShape(16.dp))
                .background(Color(0x664E7BF5)),
        )
        Box(
            modifier = Modifier
                .size(width = 62.dp, height = 78.dp)
                .rotate(9f)
                .offset(x = 9.dp, y = 3.dp)
                .clip(RoundedCornerShape(16.dp))
                .background(Color(0x885B88FF)),
        )
        // Front card with padlock
        Box(
            modifier = Modifier
                .size(width = 66.dp, height = 80.dp)
                .rotate(-2f)
                .clip(RoundedCornerShape(18.dp))
                .background(Brush.linearGradient(listOf(Color(0xFF4A82FF), Color(0xFF1B47C4)))),
            contentAlignment = Alignment.Center,
        ) {
            Icon(
                painter = painterResource(R.drawable.ic_lock),
                contentDescription = null,
                tint = Color.White,
                modifier = Modifier.size(30.dp),
            )
        }
        // Small sparkles
        Box(
            modifier = Modifier
                .offset(x = 34.dp, y = (-44).dp)
                .size(7.dp)
                .clip(CircleShape)
                .background(Color(0xFFB9D0FF)),
        )
        Box(
            modifier = Modifier
                .offset(x = (-40).dp, y = (-18).dp)
                .size(5.dp)
                .clip(CircleShape)
                .background(Color(0x99B9D0FF)),
        )
        Box(
            modifier = Modifier
                .offset(x = (-34).dp, y = 42.dp)
                .size(6.dp)
                .clip(CircleShape)
                .background(Color(0x88B9D0FF)),
        )
    }
}

@Composable
private fun SectionHeader(title: String, subtitle: String) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(top = 28.dp, bottom = 2.dp),
        verticalAlignment = Alignment.Top,
    ) {
        Box(
            modifier = Modifier
                .padding(top = 4.dp)
                .width(5.dp)
                .height(26.dp)
                .clip(RoundedCornerShape(3.dp))
                .background(NavyPrimary),
        )
        Spacer(Modifier.width(12.dp))
        Column {
            Text(
                text = title,
                style = MaterialTheme.typography.titleLarge.copy(
                    fontSize = 20.sp,
                    lineHeight = 24.sp,
                ),
                fontWeight = FontWeight.Bold,
                color = DarkNavy,
            )
            Spacer(Modifier.height(3.dp))
            Text(
                text = subtitle,
                style = MaterialTheme.typography.bodyMedium.copy(fontSize = 13.sp),
                color = MutedInk,
            )
        }
    }
}

@Composable
private fun DocumentCard(doc: MyDocument, optional: Boolean, onClick: () -> Unit) {
    val muted = optional && doc.status == "NOT_UPLOADED"
    val spec = badgeFor(doc, optional)
    val accent = accentFor(spec.kind)

    Card(
        modifier = Modifier
            .fillMaxWidth()
            .padding(top = 14.dp)
            .clickable(onClick = onClick),
        shape = RoundedCornerShape(26.dp),
        colors = CardDefaults.cardColors(containerColor = CardWhite),
        elevation = CardDefaults.cardElevation(defaultElevation = 5.dp),
    ) {
        Row(modifier = Modifier.height(IntrinsicSize.Min)) {
            Box(
                modifier = Modifier
                    .width(5.dp)
                    .fillMaxHeight()
                    .background(accent),
            )
            Row(
                modifier = Modifier
                    .weight(1f)
                    .padding(horizontal = 14.dp, vertical = 14.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                DocumentIcon(type = doc.type, tint = if (muted) MutedInk else NavyPrimary)
                Spacer(Modifier.width(12.dp))
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = doc.title,
                        style = MaterialTheme.typography.titleMedium.copy(
                            fontSize = 16.sp,
                            lineHeight = 20.sp,
                        ),
                        fontWeight = FontWeight.Bold,
                        color = DarkNavy,
                        maxLines = 2,
                        overflow = TextOverflow.Ellipsis,
                    )
                    val helper = when {
                        doc.type == "DEGREE_CERTIFICATE" ->
                            "Final OR Provisional Certificate • no marksheets"
                        optional -> "You can add this later."
                        else -> null
                    }
                    if (helper != null) {
                        Spacer(Modifier.height(3.dp))
                        Text(
                            text = helper,
                            style = MaterialTheme.typography.bodySmall.copy(
                                fontSize = 12.sp,
                                lineHeight = 16.sp,
                            ),
                            color = MutedInk,
                        )
                    }
                    val reason = doc.note?.trim()?.takeIf {
                        it.isNotEmpty() && !it.equals("null", ignoreCase = true)
                    }
                    if (reason != null && (doc.status == "FAILED" || doc.status == "REJECTED" ||
                            doc.pendingReason?.endsWith("_UNREADABLE") == true)) {
                        Spacer(Modifier.height(4.dp))
                        Text(
                            text = reason,
                            style = MaterialTheme.typography.labelSmall,
                            color = ErrorInk,
                            maxLines = 3,
                            overflow = TextOverflow.Ellipsis,
                        )
                    }
                    if (doc.visibleMismatchFields.isNotEmpty()) {
                        Spacer(Modifier.height(4.dp))
                        Text(
                            text = "Mismatch: " + doc.visibleMismatchFields.joinToString(", ") {
                                mismatchLabel(it)
                            },
                            style = MaterialTheme.typography.labelSmall,
                            fontWeight = FontWeight.Bold,
                            color = ErrorInk,
                        )
                    }
                    Spacer(Modifier.height(6.dp))
                    StatusBadge(spec)
                }
                Spacer(Modifier.width(6.dp))
                Box(
                    modifier = Modifier
                        .size(32.dp)
                        .clip(CircleShape)
                        .background(ChevronWell),
                    contentAlignment = Alignment.Center,
                ) {
                    Icon(
                        painter = painterResource(R.drawable.ic_chevron_right),
                        contentDescription = "Open ${doc.title}",
                        tint = DarkNavy,
                        modifier = Modifier.size(18.dp),
                    )
                }
            }
        }
    }
}

@Composable
private fun BarEnrollmentCard(items: List<MyDocument>, onOpen: (MyDocument) -> Unit) {
    val spec = barEnrollmentBadge(items)
    Card(
        modifier = Modifier.fillMaxWidth().padding(top = 14.dp),
        shape = RoundedCornerShape(26.dp),
        colors = CardDefaults.cardColors(containerColor = CardWhite),
        elevation = CardDefaults.cardElevation(defaultElevation = 5.dp),
    ) {
        Column(modifier = Modifier.padding(18.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = "Bar Enrollment",
                        style = MaterialTheme.typography.titleMedium.copy(fontSize = 16.sp),
                        fontWeight = FontWeight.Bold,
                        color = DarkNavy,
                    )
                    Spacer(Modifier.height(4.dp))
                    Text(
                        text = "Upload ONE of these",
                        style = MaterialTheme.typography.labelMedium,
                        fontWeight = FontWeight.Bold,
                        color = PendingInk,
                    )
                }
                StatusBadge(spec)
            }
            items.forEach { doc ->
                HorizontalDivider(
                    modifier = Modifier.padding(vertical = 14.dp),
                    color = CardOutline,
                )
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(16.dp))
                        .clickable { onOpen(doc) }
                        .padding(vertical = 2.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    DocumentIcon(type = doc.type, tint = NavyPrimary, size = 50.dp)
                    Spacer(Modifier.width(12.dp))
                    Column(modifier = Modifier.weight(1f)) {
                        Text(
                            text = doc.title,
                            style = MaterialTheme.typography.titleMedium.copy(
                                fontSize = 15.sp,
                                lineHeight = 19.sp,
                            ),
                            fontWeight = FontWeight.Bold,
                            color = DarkNavy,
                        )
                        Spacer(Modifier.height(5.dp))
                        StatusBadge(badgeFor(doc, optional = false))
                    }
                    Spacer(Modifier.width(6.dp))
                    Box(
                        modifier = Modifier
                            .size(30.dp)
                            .clip(CircleShape)
                            .background(ChevronWell),
                        contentAlignment = Alignment.Center,
                    ) {
                        Icon(
                            painter = painterResource(R.drawable.ic_chevron_right),
                            contentDescription = "Open ${doc.title}",
                            tint = DarkNavy,
                            modifier = Modifier.size(18.dp),
                        )
                    }
                }
            }
        }
    }
}

// ── Detail ────────────────────────────────────────────────────────────

@Composable
private fun DetailContent(
    state: MyDocsUiState,
    doc: MyDocument,
    onCheckStatus: () -> Unit,
    onRetryQr: (String) -> Unit,
    onChooseQrPhoto: (String) -> Unit,
    onOpenHelp: () -> Unit,
    onScanCard: (String) -> Unit,
    onStartSelfie: () -> Unit,
    onChooseFront: () -> Unit,
    onChooseBack: () -> Unit,
    onSubmit: () -> Unit,
    onShowMedia: (String, String) -> Unit,
    onDownload: (String, String) -> Unit,
    onRevealAadhaar: () -> Unit,
    onRevealPan: () -> Unit,
    onRevealEnrollment: () -> Unit,
    loadPreview: suspend (String, String) -> ImageBitmap?,
) {
    LazyColumn(
        modifier = Modifier.fillMaxSize(),
        contentPadding = PaddingValues(start = 20.dp, end = 20.dp, top = 12.dp, bottom = 44.dp),
    ) {
        item { StatusCard(doc) }

        if (doc.status == "PENDING") {
            item {
                Spacer(Modifier.height(12.dp))
                ActionButton(
                    title = "Check verification status",
                    primary = false,
                    enabled = !state.busy,
                    onClick = onCheckStatus,
                )
            }
            if (doc.type == "PAN" || doc.type == "AADHAAR") {
                item {
                    Spacer(Modifier.height(12.dp))
                    ActionButton(
                        title = "Retry QR scan",
                        primary = true,
                        enabled = !state.busy,
                        onClick = { onRetryQr(doc.type) },
                    )
                }
            }
        }

        if (doc.uploadOnly) {
            item {
                Spacer(Modifier.height(14.dp))
                InfoCard(
                    title = "Stored securely",
                    body = "Automatic verification is not available for this document yet.",
                )
            }
        }

        if (doc.media.isNotEmpty() && doc.type != "AADHAAR" && doc.type != "PAN") {
            item { SectionHeader("Uploaded images", "Tap an image to view it") }
            items(doc.media, key = { it }) { side ->
                MediaCard(
                    doc = doc,
                    side = side,
                    loadPreview = loadPreview,
                    onShowMedia = onShowMedia,
                    onDownload = onDownload,
                )
            }
        }

        val useQrDetails = (doc.type == "AADHAAR" && doc.status == "VERIFIED" &&
            doc.qrDetails.isNotEmpty()) ||
            (doc.type == "BAR_COUNCIL_ID" && doc.qrDetails.isNotEmpty())
        val displayDetails = if (useQrDetails) doc.qrDetails else doc.details

        if (doc.maskedNumber != null || displayDetails.isNotEmpty() || doc.submittedAt != null ||
            doc.type == "BAR_COUNCIL_ID") {
            item {
                SectionHeader(
                    "Document details",
                    if (useQrDetails) "Information from your signed Aadhaar QR"
                    else "Information from your saved document",
                )
                DetailsCard(
                    state = state,
                    doc = doc,
                    displayDetails = displayDetails,
                    onRevealAadhaar = onRevealAadhaar,
                    onRevealPan = onRevealPan,
                    onRevealEnrollment = onRevealEnrollment,
                )
            }
        }

        if (doc.type == "PAN" && doc.status == "VERIFIED" && doc.media.isEmpty() &&
            !doc.qrPhotoUrl.isNullOrBlank()) {
            item {
                SectionHeader("PAN QR photo", "Photo embedded in your signed PAN QR")
                Card(
                    modifier = Modifier.fillMaxWidth().padding(top = 12.dp),
                    shape = RoundedCornerShape(26.dp),
                    colors = CardDefaults.cardColors(containerColor = CardWhite),
                    elevation = CardDefaults.cardElevation(defaultElevation = 5.dp),
                ) {
                    AsyncImage(
                        model = doc.qrPhotoUrl,
                        contentDescription = "PAN QR photo",
                        contentScale = ContentScale.Crop,
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(180.dp)
                            .padding(12.dp)
                            .clip(RoundedCornerShape(16.dp)),
                    )
                }
            }
        }

        if ((doc.type == "PAN" || doc.type == "AADHAAR") && doc.status != "VERIFIED") {
            item {
                val name = if (doc.type == "AADHAAR") "Aadhaar" else "PAN"
                SectionHeader("$name QR", "Upload the QR side or scan it live")
                Card(
                    modifier = Modifier.fillMaxWidth().padding(top = 12.dp),
                    shape = RoundedCornerShape(26.dp),
                    colors = CardDefaults.cardColors(containerColor = CardWhite),
                    elevation = CardDefaults.cardElevation(defaultElevation = 5.dp),
                ) {
                    Column(modifier = Modifier.padding(20.dp)) {
                        Text(
                            text = "Use the QR side of your card or e-document",
                            style = MaterialTheme.typography.titleMedium.copy(fontSize = 16.sp),
                            fontWeight = FontWeight.Bold,
                            color = DarkNavy,
                        )
                        Spacer(Modifier.height(6.dp))
                        Text(
                            text = "For a damaged card, download your free e-$name, " +
                                "screenshot its QR, and upload it. The signed QR is all we need.",
                            style = MaterialTheme.typography.bodyMedium,
                            color = MutedInk,
                        )
                        Spacer(Modifier.height(10.dp))
                        ActionButton(
                            title = "Upload QR photo",
                            primary = true,
                            enabled = !state.busy,
                            onClick = { onChooseQrPhoto(doc.type) },
                        )
                        Spacer(Modifier.height(8.dp))
                        ActionButton(
                            title = "Scan QR live",
                            primary = false,
                            enabled = !state.busy,
                            onClick = { onRetryQr(doc.type) },
                        )
                        TextButton(onClick = onOpenHelp, enabled = !state.busy) {
                            Text("Can't scan? Get e-documents", color = NavyPrimary)
                        }
                    }
                }
            }
        }

        if (doc.type == "BAR_COUNCIL_ID") {
            item {
                Spacer(Modifier.height(12.dp))
                Card(
                    modifier = Modifier.fillMaxWidth(),
                    shape = RoundedCornerShape(26.dp),
                    colors = CardDefaults.cardColors(containerColor = CardWhite),
                    elevation = CardDefaults.cardElevation(defaultElevation = 5.dp),
                ) {
                    Column(modifier = Modifier.padding(20.dp)) {
                        Text(
                            text = "Verify by scanning the card",
                            style = MaterialTheme.typography.titleMedium.copy(fontSize = 16.sp),
                            fontWeight = FontWeight.Bold,
                            color = DarkNavy,
                        )
                        Spacer(Modifier.height(6.dp))
                        Text(
                            text = "Scan the barcode or QR. We will read the card image and " +
                                "match the code with the printed details and your verified Aadhaar/PAN.",
                            style = MaterialTheme.typography.bodyMedium,
                            color = MutedInk,
                        )
                        Spacer(Modifier.height(10.dp))
                        ActionButton(
                            title = "Scan card barcode / QR",
                            primary = true,
                            enabled = !state.busy,
                            onClick = { onScanCard(doc.type) },
                        )
                    }
                }
            }
        }

        if (doc.liveCapture) {
            if (doc.status != "VERIFIED") {
                item {
                    Spacer(Modifier.height(12.dp))
                    ActionButton(
                        title = "Start live selfie verification",
                        primary = true,
                        enabled = !state.busy,
                        onClick = onStartSelfie,
                    )
                }
            }
            return@LazyColumn
        }

        val canReupload = doc.status != "VERIFIED" && doc.type != "AADHAAR" && doc.type != "PAN"
        if (canReupload) {
            item {
                UploadCard(
                    state = state,
                    doc = doc,
                    onChooseFront = onChooseFront,
                    onChooseBack = onChooseBack,
                    onSubmit = onSubmit,
                )
            }
        }
    }
}

@Composable
private fun StatusCard(doc: MyDocument) {
    val tint = statusTint(doc.status)
    val soft = statusBackground(doc.status)
    val note = statusNote(doc)
    Card(
        modifier = Modifier.fillMaxWidth(),
        shape = RoundedCornerShape(26.dp),
        colors = CardDefaults.cardColors(containerColor = CardWhite),
        elevation = CardDefaults.cardElevation(defaultElevation = 5.dp),
    ) {
        Row(modifier = Modifier.height(IntrinsicSize.Min)) {
            Box(
                modifier = Modifier
                    .width(5.dp)
                    .fillMaxHeight()
                    .background(tint),
            )
            Column(
                modifier = Modifier
                    .weight(1f)
                    .padding(20.dp),
            ) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Box(
                        modifier = Modifier
                            .size(54.dp)
                            .clip(RoundedCornerShape(18.dp))
                            .background(soft),
                        contentAlignment = Alignment.Center,
                    ) {
                        Icon(
                            painter = painterResource(statusIcon(doc.status)),
                            contentDescription = null,
                            tint = tint,
                            modifier = Modifier.size(28.dp),
                        )
                    }
                    Spacer(Modifier.width(14.dp))
                    Text(
                        text = statusLabel(doc),
                        style = MaterialTheme.typography.titleLarge.copy(
                            fontSize = 20.sp,
                            lineHeight = 24.sp,
                        ),
                        fontWeight = FontWeight.Bold,
                        color = DarkNavy,
                        modifier = Modifier.weight(1f),
                    )
                }
                Spacer(Modifier.height(14.dp))
                Text(
                    text = sentenceLines(note),
                    style = MaterialTheme.typography.bodyMedium.copy(lineHeight = 21.sp),
                    color = MutedInk,
                )
                if (doc.visibleMismatchFields.isNotEmpty()) {
                    Spacer(Modifier.height(16.dp))
                    Text(
                        text = "Mismatched fields",
                        style = MaterialTheme.typography.labelSmall,
                        fontWeight = FontWeight.Bold,
                        color = ErrorInk,
                    )
                    Spacer(Modifier.height(4.dp))
                    Text(
                        text = doc.visibleMismatchFields.joinToString(", ") { mismatchLabel(it) },
                        style = MaterialTheme.typography.bodySmall,
                        color = DarkNavy,
                    )
                }
                if (doc.status == "PENDING") {
                    Spacer(Modifier.height(18.dp))
                    LinearProgressIndicator(
                        modifier = Modifier.fillMaxWidth().height(6.dp).clip(RoundedCornerShape(100.dp)),
                        color = PendingInk,
                        trackColor = PendingSoft,
                    )
                }
            }
        }
    }
}

@Composable
private fun DetailsCard(
    state: MyDocsUiState,
    doc: MyDocument,
    displayDetails: Map<String, String>,
    onRevealAadhaar: () -> Unit,
    onRevealPan: () -> Unit,
    onRevealEnrollment: () -> Unit,
) {
    Card(
        modifier = Modifier.fillMaxWidth().padding(top = 12.dp),
        shape = RoundedCornerShape(26.dp),
        colors = CardDefaults.cardColors(containerColor = CardWhite),
        elevation = CardDefaults.cardElevation(defaultElevation = 5.dp),
    ) {
        Column(modifier = Modifier.padding(20.dp)) {
            doc.maskedNumber?.let { masked ->
                val fullAadhaarAvailable = doc.aadhaarNumber?.let { number ->
                    number.length == 12 && number.all(Char::isDigit)
                } == true
                when {
                    doc.type == "AADHAAR" && doc.status == "VERIFIED" && fullAadhaarAvailable ->
                        RevealRow(
                            label = "Aadhaar number",
                            masked = masked,
                            visible = state.aadhaarVisible,
                            revealed = state.revealedAadhaar,
                            onToggle = onRevealAadhaar,
                        )
                    doc.type == "PAN" && doc.status == "VERIFIED" ->
                        RevealRow(
                            label = "PAN number",
                            masked = masked,
                            visible = state.panVisible,
                            revealed = state.revealedPan,
                            onToggle = onRevealPan,
                        )
                    doc.type == "BAR_COUNCIL_ID" ->
                        RevealRow(
                            label = "Enrollment number",
                            masked = masked,
                            visible = state.enrollmentVisible,
                            revealed = state.revealedEnrollment,
                            onToggle = onRevealEnrollment,
                        )
                    else -> DetailRow("Number", masked)
                }
            }
            if (doc.type == "BAR_COUNCIL_ID" &&
                displayDetails.keys.none { it.equals("Name", ignoreCase = true) }) {
                DetailRow("Name", "Not available")
            }
            displayDetails.forEach { (key, value) ->
                if (key == "enrollmentNumber" && doc.type == "BAR_COUNCIL_ID") return@forEach
                if (doc.maskedNumber != null && key == "maskedDocumentNumber") return@forEach
                if (value.isNotBlank()) {
                    DetailRow(key.replace(Regex("([a-z])([A-Z])"), "$1 $2"), value)
                }
            }
            doc.submittedAt?.let { DetailRow("Uploaded", formatDate(it)) }
            doc.verifiedAt?.let { DetailRow("Verified", formatDate(it)) }
        }
    }
}

@Composable
private fun DetailRow(name: String, value: String) {
    Column(modifier = Modifier.padding(vertical = 6.dp)) {
        Text(
            text = name,
            style = MaterialTheme.typography.labelSmall,
            fontWeight = FontWeight.Bold,
            color = MutedInk,
        )
        Spacer(Modifier.height(3.dp))
        Text(
            text = value,
            style = MaterialTheme.typography.bodyMedium,
            color = DarkNavy,
        )
    }
}

@Composable
private fun RevealRow(
    label: String,
    masked: String,
    visible: Boolean,
    revealed: String?,
    onToggle: () -> Unit,
) {
    Row(
        modifier = Modifier.padding(vertical = 6.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Column(modifier = Modifier.weight(1f)) {
            Text(
                text = label,
                style = MaterialTheme.typography.labelSmall,
                fontWeight = FontWeight.Bold,
                color = MutedInk,
            )
            Spacer(Modifier.height(3.dp))
            Text(
                text = if (visible) revealed ?: masked else masked,
                style = MaterialTheme.typography.bodyMedium,
                color = DarkNavy,
            )
        }
        IconButton(
            onClick = onToggle,
            modifier = Modifier
                .size(40.dp)
                .clip(CircleShape)
                .background(IconBoxStart),
        ) {
            Icon(
                painter = painterResource(
                    if (visible) R.drawable.ic_visibility_off else R.drawable.ic_visibility,
                ),
                contentDescription = if (visible) "Hide $label" else "Show $label",
                tint = NavyPrimary,
                modifier = Modifier.size(20.dp),
            )
        }
    }
}

private data class PreviewUiState(
    val bitmap: ImageBitmap? = null,
    val loading: Boolean = true,
)

@Composable
private fun MediaCard(
    doc: MyDocument,
    side: String,
    loadPreview: suspend (String, String) -> ImageBitmap?,
    onShowMedia: (String, String) -> Unit,
    onDownload: (String, String) -> Unit,
) {
    val sideName = side.replaceFirstChar { it.uppercase() }
    val preview by produceState(
        initialValue = PreviewUiState(),
        key1 = doc.type,
        key2 = side,
    ) {
        val bitmap = runCatching { loadPreview(doc.type, side) }.getOrNull()
        value = PreviewUiState(bitmap = bitmap, loading = false)
    }

    Card(
        modifier = Modifier.fillMaxWidth().padding(top = 12.dp),
        shape = RoundedCornerShape(26.dp),
        colors = CardDefaults.cardColors(containerColor = CardWhite),
        elevation = CardDefaults.cardElevation(defaultElevation = 5.dp),
    ) {
        Column(modifier = Modifier.padding(18.dp)) {
            Text(
                text = "$sideName image",
                style = MaterialTheme.typography.titleMedium.copy(fontSize = 16.sp),
                fontWeight = FontWeight.Bold,
                color = DarkNavy,
            )
            Spacer(Modifier.height(12.dp))
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(156.dp)
                    .clip(RoundedCornerShape(16.dp))
                    .background(Brush.linearGradient(listOf(IconBoxStart, IconBoxEnd)))
                    .clickable { onShowMedia(doc.type, side) },
                contentAlignment = Alignment.Center,
            ) {
                val bitmap = preview.bitmap
                when {
                    preview.loading ->
                        CircularProgressIndicator(color = NavyPrimary, strokeWidth = 2.5.dp)
                    bitmap != null ->
                        Image(
                            bitmap = bitmap,
                            contentDescription = "$sideName document image",
                            contentScale = ContentScale.Crop,
                            modifier = Modifier.fillMaxSize(),
                        )
                    else -> Text(
                        text = "Tap to view",
                        style = MaterialTheme.typography.labelSmall,
                        color = MutedInk,
                    )
                }
            }
            Spacer(Modifier.height(10.dp))
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                OutlinedButton(
                    onClick = { onShowMedia(doc.type, side) },
                    modifier = Modifier.weight(1f),
                    shape = RoundedCornerShape(14.dp),
                    border = BorderStroke(1.dp, CardOutline),
                    colors = ButtonDefaults.outlinedButtonColors(contentColor = NavyPrimary),
                ) { Text("View") }
                OutlinedButton(
                    onClick = { onDownload(doc.type, side) },
                    modifier = Modifier.weight(1f),
                    shape = RoundedCornerShape(14.dp),
                    border = BorderStroke(1.dp, CardOutline),
                    colors = ButtonDefaults.outlinedButtonColors(contentColor = NavyPrimary),
                ) { Text("Download") }
            }
        }
    }
}

@Composable
private fun UploadCard(
    state: MyDocsUiState,
    doc: MyDocument,
    onChooseFront: () -> Unit,
    onChooseBack: () -> Unit,
    onSubmit: () -> Unit,
) {
    val uploadTitle = when {
        doc.type == "DEGREE_CERTIFICATE" && doc.status == "PENDING" -> "Retry certificate upload"
        doc.type == "DEGREE_CERTIFICATE" -> "Upload Final OR Provisional Certificate"
        doc.status == "PENDING" -> "Retry upload"
        doc.uploadOnly -> "Upload image"
        else -> "Upload and verify"
    }
    SectionHeader(
        uploadTitle,
        if (doc.type == "DEGREE_CERTIFICATE") {
            "Marksheets are not accepted. Use a clear, well-lit photo with every corner visible."
        } else {
            "Use a clear, well-lit photo with every corner visible"
        },
    )
    Card(
        modifier = Modifier.fillMaxWidth().padding(top = 12.dp),
        shape = RoundedCornerShape(26.dp),
        colors = CardDefaults.cardColors(containerColor = CardWhite),
        elevation = CardDefaults.cardElevation(defaultElevation = 5.dp),
    ) {
        Column(modifier = Modifier.padding(18.dp)) {
            if (doc.type == "DEGREE_CERTIFICATE") {
                Text(
                    text = "Final OR Provisional Certificate",
                    style = MaterialTheme.typography.titleSmall,
                    fontWeight = FontWeight.Bold,
                    color = PendingInk,
                )
                Spacer(Modifier.height(4.dp))
                Text(
                    text = "Marksheets and semester grade cards are not accepted.",
                    style = MaterialTheme.typography.bodySmall,
                    color = MutedInk,
                )
                Spacer(Modifier.height(12.dp))
            }
            Text(
                text = "Document photos",
                style = MaterialTheme.typography.titleMedium.copy(fontSize = 16.sp),
                fontWeight = FontWeight.Bold,
                color = DarkNavy,
            )
            Spacer(Modifier.height(6.dp))
            Text(
                text = stringResource(R.string.document_upload_limits),
                style = MaterialTheme.typography.bodySmall,
                color = MutedInk,
            )
            Spacer(Modifier.height(8.dp))
            ActionButton(
                title = if (state.frontReady) "✓ Front image ready · Change" else "Choose front image",
                primary = false,
                enabled = !state.busy,
                onClick = onChooseFront,
            )
            if (doc.requiresBack) {
                Spacer(Modifier.height(8.dp))
                ActionButton(
                    title = if (state.backReady) "✓ Back image ready · Change" else "Choose back image",
                    primary = false,
                    enabled = !state.busy,
                    onClick = onChooseBack,
                )
            }
            Spacer(Modifier.height(8.dp))
            ActionButton(
                title = if (doc.uploadOnly) "Upload document" else "Submit for verification",
                primary = true,
                enabled = !state.busy,
                onClick = onSubmit,
            )
        }
    }
}

// ── Shared pieces ─────────────────────────────────────────────────────

private enum class StatusKind { VERIFIED, PENDING, ERROR, NEUTRAL }

private data class StatusSpec(
    val text: String,
    val content: Color,
    val background: Color,
    val kind: StatusKind,
)

@Composable
private fun StatusBadge(spec: StatusSpec) {
    Row(
        modifier = Modifier
            .clip(RoundedCornerShape(100.dp))
            .background(spec.background)
            .padding(horizontal = 8.dp, vertical = 4.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        BadgeIcon(spec.kind, spec.content)
        Spacer(Modifier.width(5.dp))
        Text(
            text = spec.text,
            style = MaterialTheme.typography.labelMedium.copy(
                fontSize = 11.sp,
                lineHeight = 14.sp,
            ),
            fontWeight = FontWeight.SemiBold,
            color = spec.content,
        )
    }
}

@Composable
private fun BadgeIcon(kind: StatusKind, tint: Color) {
    when (kind) {
        StatusKind.VERIFIED -> Box(
            modifier = Modifier
                .size(14.dp)
                .clip(CircleShape)
                .background(tint),
            contentAlignment = Alignment.Center,
        ) {
            Icon(
                imageVector = Icons.Filled.Check,
                contentDescription = null,
                tint = Color.White,
                modifier = Modifier.size(10.dp),
            )
        }
        StatusKind.PENDING -> Icon(
            painter = painterResource(R.drawable.ic_history),
            contentDescription = null,
            tint = tint,
            modifier = Modifier.size(14.dp),
        )
        StatusKind.ERROR -> Box(
            modifier = Modifier
                .size(14.dp)
                .clip(CircleShape)
                .background(tint),
            contentAlignment = Alignment.Center,
        ) {
            Text(
                text = "!",
                color = Color.White,
                fontSize = 10.sp,
                lineHeight = 10.sp,
                fontWeight = FontWeight.ExtraBold,
            )
        }
        StatusKind.NEUTRAL -> Icon(
            painter = painterResource(R.drawable.ic_description),
            contentDescription = null,
            tint = tint,
            modifier = Modifier.size(13.dp),
        )
    }
}

@Composable
private fun DocumentIcon(type: String, tint: Color, size: Dp = 68.dp) {
    Box(
        modifier = Modifier
            .size(size)
            .clip(RoundedCornerShape(20.dp))
            .background(Brush.linearGradient(listOf(IconBoxStart, IconBoxEnd))),
        contentAlignment = Alignment.Center,
    ) {
        Box(
            modifier = Modifier
                .size(size * 0.72f)
                .clip(CircleShape)
                .background(Color.White.copy(alpha = 0.35f)),
        )
        Icon(
            painter = painterResource(documentIconRes(type)),
            contentDescription = null,
            tint = tint,
            modifier = Modifier.size(size * 0.46f),
        )
    }
}

@Composable
private fun ActionButton(title: String, primary: Boolean, enabled: Boolean, onClick: () -> Unit) {
    if (primary) {
        Button(
            onClick = onClick,
            enabled = enabled,
            modifier = Modifier.fillMaxWidth(),
            shape = RoundedCornerShape(16.dp),
            colors = ButtonDefaults.buttonColors(
                containerColor = NavyPrimary,
                contentColor = Color.White,
            ),
        ) { Text(title, fontWeight = FontWeight.SemiBold) }
    } else {
        OutlinedButton(
            onClick = onClick,
            enabled = enabled,
            modifier = Modifier.fillMaxWidth(),
            shape = RoundedCornerShape(16.dp),
            border = BorderStroke(1.dp, CardOutline),
            colors = ButtonDefaults.outlinedButtonColors(contentColor = NavyPrimary),
        ) { Text(title, fontWeight = FontWeight.SemiBold) }
    }
}

@Composable
private fun InfoCard(title: String, body: String) {
    Card(
        modifier = Modifier.fillMaxWidth(),
        shape = RoundedCornerShape(24.dp),
        colors = CardDefaults.cardColors(containerColor = Color(0xFFEEF4FF)),
    ) {
        Column(modifier = Modifier.padding(18.dp)) {
            Text(
                text = title,
                style = MaterialTheme.typography.titleSmall,
                fontWeight = FontWeight.Bold,
                color = NavyPrimary,
            )
            Spacer(Modifier.height(6.dp))
            Text(
                text = body,
                style = MaterialTheme.typography.bodySmall,
                color = MutedInk,
            )
        }
    }
}

@Composable
private fun SkeletonState() {
    val transition = rememberInfiniteTransition(label = "skeleton")
    val alpha by transition.animateFloat(
        initialValue = 0.45f,
        targetValue = 0.9f,
        animationSpec = infiniteRepeatable(
            animation = tween(durationMillis = 850),
            repeatMode = RepeatMode.Reverse,
        ),
        label = "skeleton-alpha",
    )
    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(horizontal = 20.dp, vertical = 16.dp)
            .alpha(alpha),
        verticalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        Box(
            Modifier
                .fillMaxWidth()
                .height(128.dp)
                .clip(RoundedCornerShape(28.dp))
                .background(Color(0xFF0A2370)),
        )
        repeat(4) {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(26.dp))
                    .background(CardWhite)
                    .padding(16.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Box(
                    Modifier
                        .size(78.dp)
                        .clip(RoundedCornerShape(24.dp))
                        .background(IconBoxStart),
                )
                Spacer(Modifier.width(16.dp))
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Box(
                        Modifier
                            .width(170.dp)
                            .height(16.dp)
                            .clip(RoundedCornerShape(6.dp))
                            .background(IconBoxStart),
                    )
                    Box(
                        Modifier
                            .width(110.dp)
                            .height(12.dp)
                            .clip(RoundedCornerShape(6.dp))
                            .background(IconBoxStart),
                    )
                }
            }
        }
    }
}

@Composable
private fun ErrorState(message: String, onRetry: () -> Unit) {
    Card(
        modifier = Modifier
            .fillMaxWidth()
            .padding(20.dp),
        shape = RoundedCornerShape(26.dp),
        colors = CardDefaults.cardColors(containerColor = CardWhite),
        elevation = CardDefaults.cardElevation(defaultElevation = 5.dp),
    ) {
        Column(modifier = Modifier.padding(20.dp)) {
            Text(
                text = "Couldn't load documents",
                style = MaterialTheme.typography.titleMedium.copy(fontSize = 18.sp),
                fontWeight = FontWeight.Bold,
                color = DarkNavy,
            )
            Spacer(Modifier.height(8.dp))
            Text(
                text = "You're offline or the server is unreachable. Reconnect and retry. " +
                    "Saved documents appear once they have been loaded online.",
                style = MaterialTheme.typography.bodyMedium,
                color = MutedInk,
            )
            if (message.isNotBlank()) {
                Spacer(Modifier.height(6.dp))
                Text(
                    text = message,
                    style = MaterialTheme.typography.labelSmall,
                    color = MutedInk,
                )
            }
            Spacer(Modifier.height(14.dp))
            ActionButton("Retry", primary = true, enabled = true, onClick = onRetry)
        }
    }
}

@Composable
private fun BusyOverlay(title: String, detail: String) {
    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(Color(0xDDF3F5FD))
            .clickable(
                interactionSource = remember { MutableInteractionSource() },
                indication = null,
                onClick = {},
            ),
        contentAlignment = Alignment.Center,
    ) {
        Surface(
            modifier = Modifier.padding(horizontal = 32.dp),
            shape = RoundedCornerShape(28.dp),
            color = CardWhite,
            shadowElevation = 14.dp,
        ) {
            Column(
                modifier = Modifier.padding(24.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                Box(
                    modifier = Modifier
                        .size(56.dp)
                        .clip(RoundedCornerShape(18.dp))
                        .background(IconBoxStart),
                    contentAlignment = Alignment.Center,
                ) {
                    Icon(
                        painter = painterResource(R.drawable.ic_shield_check),
                        contentDescription = null,
                        tint = NavyPrimary,
                        modifier = Modifier.size(30.dp),
                    )
                }
                Spacer(Modifier.height(18.dp))
                Text(
                    text = title,
                    style = MaterialTheme.typography.titleMedium,
                    fontWeight = FontWeight.Bold,
                    color = DarkNavy,
                    textAlign = TextAlign.Center,
                )
                Spacer(Modifier.height(8.dp))
                Text(
                    text = detail,
                    style = MaterialTheme.typography.bodySmall,
                    color = MutedInk,
                    textAlign = TextAlign.Center,
                )
                Spacer(Modifier.height(22.dp))
                LinearProgressIndicator(
                    modifier = Modifier.fillMaxWidth().height(6.dp).clip(RoundedCornerShape(100.dp)),
                    color = NavyPrimary,
                    trackColor = IconBoxStart,
                )
            }
        }
    }
}

// ── Logic ported from the View implementation ─────────────────────────

private fun accentFor(kind: StatusKind): Color = when (kind) {
    StatusKind.VERIFIED -> VerifiedInk
    StatusKind.PENDING -> PendingInk
    StatusKind.ERROR -> ErrorInk
    StatusKind.NEUTRAL -> AccentNeutral
}

private fun badgeFor(doc: MyDocument, optional: Boolean): StatusSpec {
    val unreadable = doc.pendingReason?.endsWith("_UNREADABLE") == true
    return when {
        doc.status == "VERIFIED" ->
            StatusSpec("Verified", VerifiedInk, VerifiedSoft, StatusKind.VERIFIED)
        doc.pendingReason in setOf("DEGREE_WRONG_LEVEL", "DEGREE_WRONG_TYPE", "DEGREE_MARKSHEET",
            "DEGREE_COURSE_NOT_RECOGNIZED", "DEGREE_APPROVAL_EXPIRED", "DEGREE_INVALID_MODE") ->
            StatusSpec(degreeBadgeLabel(doc.pendingReason), ErrorInk, ErrorSoft, StatusKind.ERROR)
        doc.pendingReason == "DEGREE_LOW_NAME_MATCH" ->
            StatusSpec("Name Mismatch", PendingInk, PendingSoft, StatusKind.PENDING)
        doc.pendingReason in setOf("DEGREE_FOREIGN", "DEGREE_CONTINUING_EDUCATION",
            "DEGREE_UNCONFIRMED_LLB", "DEGREE_UNRECOGNIZED_UNIVERSITY",
            "DEGREE_FUZZY_INSTITUTION_MATCH", "DEGREE_LOW_OCR_CONFIDENCE",
            "DEGREE_DATE_ANOMALY") ->
            StatusSpec("Manual Review", PendingInk, PendingSoft, StatusKind.PENDING)
        doc.status == "FAILED" || doc.status == "REJECTED" ->
            StatusSpec("Verification failed", ErrorInk, ErrorSoft, StatusKind.ERROR)
        unreadable ->
            StatusSpec("Invalid • re-upload", ErrorInk, ErrorSoft, StatusKind.ERROR)
        doc.type == "SELFIE" && doc.status == "PENDING" ->
            StatusSpec("Action Required", PendingInk, PendingSoft, StatusKind.PENDING)
        doc.status == "PENDING" || doc.status == "UPLOADED" ->
            StatusSpec(
                when {
                    doc.pendingReason == "AWAITING_IDENTITY" -> "Waiting for identity"
                    doc.pendingReason == "PAN_WAITING_AADHAAR" -> "Waiting for Aadhaar"
                    else -> "Under review"
                },
                PendingInk,
                PendingSoft,
                StatusKind.PENDING,
            )
        optional -> StatusSpec("Optional", NeutralInk, NeutralSoft, StatusKind.NEUTRAL)
        else -> StatusSpec("Not Uploaded", ErrorInk, ErrorSoft, StatusKind.ERROR)
    }
}

private fun degreeBadgeLabel(reason: String?): String = when (reason) {
    "DEGREE_MARKSHEET" -> "Marksheet Not Accepted"
    "DEGREE_COURSE_NOT_RECOGNIZED" -> "Course Not Recognized"
    "DEGREE_APPROVAL_EXPIRED" -> "Approval Expired"
    "DEGREE_INVALID_MODE" -> "Invalid Degree Mode"
    else -> "Invalid Degree Type"
}

private fun barEnrollmentBadge(items: List<MyDocument>): StatusSpec = when {
    items.any { it.status == "VERIFIED" } ->
        StatusSpec("Completed", VerifiedInk, VerifiedSoft, StatusKind.VERIFIED)
    items.any { it.status == "PENDING" || it.status == "UPLOADED" } ->
        StatusSpec("Under review", PendingInk, PendingSoft, StatusKind.PENDING)
    else ->
        StatusSpec("Not Uploaded", ErrorInk, ErrorSoft, StatusKind.ERROR)
}

private fun statusTint(status: String): Color = when (status) {
    "VERIFIED" -> VerifiedInk
    "PENDING", "UPLOADED" -> PendingInk
    "FAILED", "REJECTED" -> ErrorInk
    else -> NavyPrimary
}

private fun statusBackground(status: String): Color = when (status) {
    "VERIFIED" -> VerifiedSoft
    "PENDING", "UPLOADED" -> PendingSoft
    "FAILED", "REJECTED" -> ErrorSoft
    else -> IconBoxStart
}

private fun statusIcon(status: String): Int = when (status) {
    "VERIFIED" -> R.drawable.ic_check_circle
    "PENDING" -> R.drawable.ic_history
    else -> R.drawable.ic_description
}

private fun statusLabel(doc: MyDocument): String {
    if (doc.type == "SELFIE") {
        return when (doc.status) {
            "VERIFIED" -> "Verified"
            "FAILED" -> "Selfie not verified"
            "PENDING" -> "Selfie pending"
            else -> statusText(doc.status)
        }
    }
    return when {
        doc.pendingReason == "PAN_WAITING_AADHAAR" -> "Waiting for Aadhaar"
        doc.pendingReason == "AWAITING_IDENTITY" -> "Waiting for Identity"
        doc.pendingReason?.endsWith("_UNREADABLE") == true -> "Invalid document"
        doc.requiresManualReview || doc.pendingReason?.let {
            it.endsWith("_REVIEW") || it.endsWith("_MISMATCH") || it.endsWith("_DUPLICATE")
        } == true -> "Manual review"
        else -> statusText(doc.status)
    }
}

private fun statusText(status: String): String = when (status) {
    "VERIFIED" -> "Verified"
    "UPLOADED" -> "Uploaded · Not verified"
    "PENDING" -> "Manual review"
    "FAILED" -> "Verification failed"
    "REJECTED" -> "Rejected"
    else -> "Not uploaded"
}

private fun statusNote(doc: MyDocument): String {
    doc.note?.trim()?.takeIf { it.isNotEmpty() && !it.equals("null", ignoreCase = true) }?.let {
        return it
    }
    return when {
        doc.type == "SELFIE" && doc.status == "PENDING" ->
            "Complete the live camera check to verify your selfie."
        doc.type == "SELFIE" && doc.status == "FAILED" ->
            "Selfie verification failed. Try again from the live selfie screen."
        doc.type == "DEGREE_CERTIFICATE" && doc.status == "NOT_UPLOADED" ->
            "Upload your Final OR Provisional degree certificate. Marksheets are not accepted."
        doc.status == "VERIFIED" -> "Verification complete."
        doc.status == "PENDING" -> "Manual review is in progress."
        doc.status == "NOT_UPLOADED" -> "Upload a clear image to begin."
        else -> "Review the document and try again if needed."
    }
}

private fun detailSubtitle(doc: MyDocument): String = when {
    doc.type == "DEGREE_CERTIFICATE" ->
        "Final OR Provisional Certificate · marksheets not accepted"
    doc.requirementGroup == "BAR_ENROLLMENT" ->
        "Bar enrollment proof · upload either this or the Bar Council ID Card"
    doc.required -> "Required document · status, images and details"
    else -> "Optional document · status, images and details"
}

private fun mismatchLabel(field: String): String = when (field.trim().lowercase()) {
    "name" -> "Name"
    "dob" -> "Date of Birth"
    "fathername" -> "Father's Name"
    "pannumber", "pan" -> "PAN Number"
    "aadhaarlast4", "aadhaarnumber" -> "Aadhaar Number"
    "gender" -> "Gender"
    "address" -> "Address"
    "pincode" -> "PIN Code"
    "enrollmentnumber" -> "Enrollment Number"
    "institution" -> "Institution"
    "year", "passingyear" -> "Year"
    else -> field.replaceFirstChar { it.uppercase() }
}

private fun documentIconRes(type: String): Int = when (type) {
    "AADHAAR" -> R.drawable.ic_doc_aadhaar
    "PAN" -> R.drawable.ic_doc_pan
    "SELFIE" -> R.drawable.ic_doc_selfie
    "DEGREE_CERTIFICATE" -> R.drawable.ic_doc_degree
    "BAR_CERTIFICATE", "BAR_COUNCIL_ID", "CERTIFICATE_OF_PRACTICE" -> R.drawable.ic_doc_bar
    "AIBE_CERTIFICATE" -> R.drawable.ic_doc_aibe
    else -> R.drawable.ic_description
}

private fun sentenceLines(value: String): String = value.trim()
    .split(Regex("(?<=[.!?])\\s+"))
    .map { it.trim() }
    .filter { it.isNotEmpty() }
    .joinToString("\n")

private fun formatDate(raw: String): String = runCatching {
    DateTimeFormatter.ofPattern("d MMM yyyy, h:mm a")
        .withZone(ZoneId.systemDefault())
        .format(Instant.parse(raw))
}.getOrDefault(raw)

// ── Previews ──────────────────────────────────────────────────────────
// @Preview functions must have no parameters; these wrappers supply sample data
// and no-op callbacks so the full screen can render in Android Studio.

private val previewDocuments = listOf(
    MyDocument(
        type = "AADHAAR", title = "Aadhaar Card", status = "VERIFIED",
        note = null, maskedNumber = "XXXX-XXXX-1234",
        details = mapOf("Name" to "Shivang Bajaj", "Date of Birth" to "01/01/2000"),
        submittedAt = "2026-12-10T10:00:00Z", verifiedAt = "2026-12-10T10:01:00Z",
        media = emptyList(), requiresBack = false, uploadOnly = false, liveCapture = false,
        required = true,
    ),
    MyDocument(
        type = "PAN", title = "PAN Card", status = "VERIFIED",
        note = null, maskedNumber = "XXXXXX1234",
        details = mapOf("Name" to "Shivang Bajaj"),
        submittedAt = "2026-12-10T10:05:00Z", verifiedAt = "2026-12-10T10:06:00Z",
        media = listOf("front"), requiresBack = false, uploadOnly = false, liveCapture = false,
        required = true,
    ),
    MyDocument(
        type = "SELFIE", title = "Live Selfie", status = "PENDING",
        note = null, maskedNumber = null, details = emptyMap(),
        submittedAt = null, verifiedAt = null, media = emptyList(),
        requiresBack = false, uploadOnly = false, liveCapture = true,
        required = true,
    ),
    MyDocument(
        type = "BAR_CERTIFICATE", title = "Bar Enrollment Certificate", status = "NOT_UPLOADED",
        note = null, maskedNumber = null, details = emptyMap(),
        submittedAt = null, verifiedAt = null, media = emptyList(),
        requiresBack = false, uploadOnly = false, liveCapture = false,
        required = true, requirementGroup = "BAR_ENROLLMENT",
    ),
    MyDocument(
        type = "BAR_COUNCIL_ID", title = "Bar Council ID Card", status = "NOT_UPLOADED",
        note = null, maskedNumber = null, details = emptyMap(),
        submittedAt = null, verifiedAt = null, media = emptyList(),
        requiresBack = false, uploadOnly = false, liveCapture = false,
        required = true, requirementGroup = "BAR_ENROLLMENT",
    ),
    MyDocument(
        type = "DEGREE_CERTIFICATE", title = "Law Degree Certificate", status = "NOT_UPLOADED",
        note = null, maskedNumber = null, details = emptyMap(),
        submittedAt = null, verifiedAt = null, media = emptyList(),
        requiresBack = false, uploadOnly = false, liveCapture = false,
        required = true,
    ),
    MyDocument(
        type = "AIBE_CERTIFICATE", title = "AIBE Certificate", status = "NOT_UPLOADED",
        note = null, maskedNumber = null, details = emptyMap(),
        submittedAt = null, verifiedAt = null, media = emptyList(),
        requiresBack = false, uploadOnly = false, liveCapture = false,
        required = false,
    ),
)

@Composable
private fun PreviewMyDocuments(state: MyDocsUiState) {
    AskvocateTheme {
        MyDocumentsScreen(
            state = state,
            onBack = {},
            onRefresh = {},
            onRetryLoad = {},
            onOpenDocument = {},
            onCheckStatus = {},
            onRetryQr = {},
            onChooseQrPhoto = {},
            onOpenHelp = {},
            onScanCard = {},
            onStartSelfie = {},
            onChooseFront = {},
            onChooseBack = {},
            onSubmit = {},
            onShowMedia = { _, _ -> },
            onDownload = { _, _ -> },
            onRevealAadhaar = {},
            onRevealPan = {},
            onRevealEnrollment = {},
            loadPreview = { _, _ -> null },
        )
    }
}

@Preview(name = "My Documents – Catalogue", showBackground = true, widthDp = 412, heightDp = 915)
@Composable
fun MyDocumentsCataloguePreview() {
    PreviewMyDocuments(MyDocsUiState(docs = previewDocuments))
}

@Preview(name = "My Documents – Degree Detail", showBackground = true, widthDp = 412, heightDp = 915)
@Composable
fun MyDocumentsDegreeDetailPreview() {
    PreviewMyDocuments(
        MyDocsUiState(
            docs = previewDocuments,
            selected = previewDocuments.first { it.type == "DEGREE_CERTIFICATE" },
            frontReady = true,
        ),
    )
}

@Preview(name = "My Documents – PAN Detail", showBackground = true, widthDp = 412, heightDp = 915)
@Composable
fun MyDocumentsPanDetailPreview() {
    PreviewMyDocuments(
        MyDocsUiState(
            docs = previewDocuments,
            selected = previewDocuments.first { it.type == "PAN" },
            panVisible = true,
            revealedPan = "ABCDE1234F",
        ),
    )
}

@Preview(name = "My Documents – Loading", showBackground = true, widthDp = 412, heightDp = 915)
@Composable
fun MyDocumentsLoadingPreview() {
    PreviewMyDocuments(MyDocsUiState(initialLoading = true))
}

@Preview(name = "My Documents – Error", showBackground = true, widthDp = 412, heightDp = 915)
@Composable
fun MyDocumentsErrorPreview() {
    PreviewMyDocuments(MyDocsUiState(loadError = "Could not load your documents. Check your connection and try again."))
}

// Lightweight component previews without LazyColumn — these render immediately in
// layoutlib even on a cold start (the full-screen previews load LazyLayout classes,
// which can time out on lower-memory IDE setups).

@Preview(name = "Component – Vault Card", showBackground = true, widthDp = 412, heightDp = 220)
@Composable
fun VaultCardPreview() {
    AskvocateTheme {
        VaultBackground {
            Box(modifier = Modifier.fillMaxWidth().padding(20.dp)) {
                VaultCard(requiredDone = 2, requiredTotal = 5)
            }
        }
    }
}

@Preview(name = "Component – Document Cards", showBackground = true, widthDp = 412, heightDp = 720)
@Composable
fun DocumentCardsPreview() {
    AskvocateTheme {
        VaultBackground {
            Column(modifier = Modifier.fillMaxWidth().padding(20.dp)) {
                SectionHeader("Identity Verification", "Verify these first – they unlock the rest.")
                DocumentCard(doc = previewDocuments[0], optional = false, onClick = {})
                DocumentCard(doc = previewDocuments[2], optional = false, onClick = {})
                DocumentCard(doc = previewDocuments[5], optional = false, onClick = {})
            }
        }
    }
}

@Preview(name = "Component – Status Badges", showBackground = true, widthDp = 412, heightDp = 220)
@Composable
fun StatusBadgesPreview() {
    AskvocateTheme {
        VaultBackground {
            Column(
                modifier = Modifier.padding(20.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                StatusBadge(StatusSpec("Verified", VerifiedInk, VerifiedSoft, StatusKind.VERIFIED))
                StatusBadge(StatusSpec("Action Required", PendingInk, PendingSoft, StatusKind.PENDING))
                StatusBadge(StatusSpec("Not Uploaded", ErrorInk, ErrorSoft, StatusKind.ERROR))
                StatusBadge(StatusSpec("Optional", NeutralInk, NeutralSoft, StatusKind.NEUTRAL))
            }
        }
    }
}
