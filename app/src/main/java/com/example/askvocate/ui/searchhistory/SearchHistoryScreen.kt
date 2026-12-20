package com.example.askvocate.ui.searchhistory

import android.text.format.DateFormat
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.Refresh
import androidx.compose.material.icons.filled.Star
import androidx.compose.material.icons.outlined.Delete
import androidx.compose.material3.Button
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ElevatedCard
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilledTonalButton
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.SnackbarHost
import androidx.compose.material3.SnackbarHostState
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import com.example.askvocate.R
import com.example.askvocate.data.model.SavedAdvocate
import com.example.askvocate.data.model.SearchHistoryEntry
import com.example.askvocate.ui.theme.AmberAccent
import com.example.askvocate.ui.theme.AskvocateSpacing
import com.example.askvocate.ui.theme.AskvocateTheme
import java.util.Date

/**
 * Search History — the first screen migrated to Compose.
 *
 * It is hosted by [SearchHistoryFragment] through a [androidx.compose.ui.platform.ComposeView],
 * so navigation, the view model and the repository are unchanged. Future screens can follow
 * this same structure: Fragment shell + Compose screen + ViewModel state.
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SearchHistoryScreen(
    state: SearchHistoryUiState,
    snackbarHostState: SnackbarHostState,
    onBack: () -> Unit,
    onRetry: () -> Unit,
    onFindLawyers: () -> Unit,
    onLawyerClick: (String) -> Unit,
    onDelete: (String) -> Unit,
    onSave: (String) -> Unit,
) {
    Scaffold(
        topBar = {
            TopAppBar(
                title = {
                    Text(
                        text = stringResource(R.string.search_history_title),
                        style = MaterialTheme.typography.titleLarge,
                        fontWeight = FontWeight.Bold,
                    )
                },
                navigationIcon = {
                    IconButton(onClick = onBack) {
                        Icon(
                            imageVector = Icons.AutoMirrored.Filled.ArrowBack,
                            contentDescription = stringResource(R.string.back),
                        )
                    }
                },
                colors = TopAppBarDefaults.topAppBarColors(
                    containerColor = MaterialTheme.colorScheme.background,
                    titleContentColor = MaterialTheme.colorScheme.onBackground,
                    navigationIconContentColor = MaterialTheme.colorScheme.onBackground,
                ),
            )
        },
        snackbarHost = { SnackbarHost(snackbarHostState) },
        containerColor = MaterialTheme.colorScheme.background,
    ) { padding ->
        Box(
            modifier = Modifier
                .fillMaxSize()
                .padding(padding),
        ) {
            when {
                state.loading && state.entries.isEmpty() -> LoadingState()
                state.error != null && state.entries.isEmpty() ->
                    ErrorState(message = state.error, onRetry = onRetry)
                state.entries.isEmpty() -> EmptyState(onFindLawyers = onFindLawyers)
                else -> HistoryList(
                    state = state,
                    onLawyerClick = onLawyerClick,
                    onDelete = onDelete,
                    onSave = onSave,
                )
            }
        }
    }
}

@Composable
private fun HistoryList(
    state: SearchHistoryUiState,
    onLawyerClick: (String) -> Unit,
    onDelete: (String) -> Unit,
    onSave: (String) -> Unit,
) {
    Column(modifier = Modifier.fillMaxSize()) {
        if (state.loading) {
            LinearProgressIndicator(modifier = Modifier.fillMaxWidth())
        }
        LazyColumn(
            modifier = Modifier.fillMaxSize(),
            contentPadding = PaddingValues(
                start = AskvocateSpacing.lg,
                end = AskvocateSpacing.lg,
                top = AskvocateSpacing.md,
                bottom = AskvocateSpacing.xxl,
            ),
            verticalArrangement = Arrangement.spacedBy(AskvocateSpacing.lg),
        ) {
            items(state.entries, key = { it.id }) { entry ->
                HistoryCard(
                    entry = entry,
                    saved = entry.id in state.savedIds,
                    onDelete = { onDelete(entry.id) },
                    onSave = { onSave(entry.id) },
                    onLawyerClick = onLawyerClick,
                )
            }
        }
    }
}

@Composable
private fun HistoryCard(
    entry: SearchHistoryEntry,
    saved: Boolean,
    onDelete: () -> Unit,
    onSave: () -> Unit,
    onLawyerClick: (String) -> Unit,
) {
    val context = LocalContext.current
    val defaultDomain = stringResource(R.string.history_default_domain)
    val timestamp = remember(entry.createdAt) {
        val date = Date(entry.createdAt)
        DateFormat.getMediumDateFormat(context).format(date) + " · " +
            DateFormat.getTimeFormat(context).format(date)
    }

    ElevatedCard(
        modifier = Modifier.fillMaxWidth(),
        shape = MaterialTheme.shapes.large,
        colors = CardDefaults.elevatedCardColors(containerColor = MaterialTheme.colorScheme.surface),
        elevation = CardDefaults.elevatedCardElevation(defaultElevation = 1.dp),
    ) {
        Column(modifier = Modifier.padding(AskvocateSpacing.lg)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(
                    text = entry.detectedDomain.ifBlank { defaultDomain },
                    style = MaterialTheme.typography.labelLarge,
                    color = MaterialTheme.colorScheme.primary,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                    modifier = Modifier.weight(1f),
                )
                IconButton(onClick = onDelete) {
                    Icon(
                        imageVector = Icons.Outlined.Delete,
                        contentDescription = stringResource(R.string.history_delete),
                        tint = MaterialTheme.colorScheme.onSurfaceVariant,
                    )
                }
            }

            Text(
                text = entry.query,
                style = MaterialTheme.typography.titleMedium,
                color = MaterialTheme.colorScheme.onSurface,
            )
            Spacer(Modifier.height(AskvocateSpacing.xs))
            Text(
                text = timestamp,
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )

            if (entry.needsClarification && entry.clarificationQuestion.isNotBlank()) {
                Spacer(Modifier.height(AskvocateSpacing.md))
                Text(
                    text = stringResource(
                        R.string.history_follow_up,
                        entry.clarificationQuestion,
                    ),
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }

            Spacer(Modifier.height(AskvocateSpacing.md))
            Text(
                text = pluralStringResource(
                    R.plurals.history_matched_advocates,
                    entry.lawyers.size,
                    entry.lawyers.size,
                ),
                style = MaterialTheme.typography.titleSmall,
                color = MaterialTheme.colorScheme.onSurface,
            )

            if (entry.lawyers.isEmpty()) {
                Spacer(Modifier.height(AskvocateSpacing.sm))
                Text(
                    text = stringResource(R.string.history_no_matches),
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            } else {
                Spacer(Modifier.height(AskvocateSpacing.sm))
                Column(verticalArrangement = Arrangement.spacedBy(AskvocateSpacing.sm)) {
                    entry.lawyers.forEach { lawyer ->
                        LawyerRow(lawyer = lawyer, onClick = { onLawyerClick(lawyer.lawyerId) })
                    }
                }
            }

            Spacer(Modifier.height(AskvocateSpacing.md))
            FilledTonalButton(onClick = onSave, enabled = !saved) {
                Text(stringResource(if (saved) R.string.history_saved else R.string.history_save))
            }
        }
    }
}

@Composable
private fun LawyerRow(lawyer: SavedAdvocate, onClick: () -> Unit) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clip(MaterialTheme.shapes.medium)
            .background(MaterialTheme.colorScheme.primaryContainer)
            .clickable(onClick = onClick)
            .padding(horizontal = AskvocateSpacing.md, vertical = AskvocateSpacing.sm),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(
            modifier = Modifier
                .size(36.dp)
                .clip(CircleShape)
                .background(MaterialTheme.colorScheme.primary),
            contentAlignment = Alignment.Center,
        ) {
            Text(
                text = lawyer.name.trim().take(1).uppercase().ifBlank { "A" },
                style = MaterialTheme.typography.titleSmall,
                color = MaterialTheme.colorScheme.onPrimary,
            )
        }

        Spacer(Modifier.width(AskvocateSpacing.md))

        Column(modifier = Modifier.weight(1f)) {
            Text(
                text = lawyer.name,
                style = MaterialTheme.typography.titleSmall,
                color = MaterialTheme.colorScheme.onSurface,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
            )
            Text(
                text = listOfNotNull(
                    lawyer.specialty.takeIf { it.isNotBlank() },
                    lawyer.location.takeIf { it.isNotBlank() },
                ).joinToString(" · "),
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
            )
        }

        Column(horizontalAlignment = Alignment.End) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Icon(
                    imageVector = Icons.Filled.Star,
                    contentDescription = null,
                    tint = AmberAccent,
                    modifier = Modifier.size(14.dp),
                )
                Spacer(Modifier.width(2.dp))
                Text(
                    text = String.format("%.1f", lawyer.rating),
                    style = MaterialTheme.typography.labelMedium,
                    color = MaterialTheme.colorScheme.onSurface,
                )
            }
            Text(
                text = "${lawyer.yearsExperience} yrs",
                style = MaterialTheme.typography.labelSmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
        }
    }
}

@Composable
private fun LoadingState() {
    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(AskvocateSpacing.xxl),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center,
    ) {
        CircularProgressIndicator(color = MaterialTheme.colorScheme.primary)
        Spacer(Modifier.height(AskvocateSpacing.lg))
        Text(
            text = stringResource(R.string.history_loading),
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
        )
    }
}

@Composable
private fun ErrorState(message: String, onRetry: () -> Unit) {
    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(AskvocateSpacing.xxl),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center,
    ) {
        Text(
            text = message,
            style = MaterialTheme.typography.bodyLarge,
            color = MaterialTheme.colorScheme.error,
            textAlign = TextAlign.Center,
        )
        Spacer(Modifier.height(AskvocateSpacing.lg))
        OutlinedButton(onClick = onRetry) {
            Icon(
                imageVector = Icons.Filled.Refresh,
                contentDescription = null,
                modifier = Modifier.size(18.dp),
            )
            Spacer(Modifier.width(AskvocateSpacing.sm))
            Text(stringResource(R.string.retry))
        }
    }
}

@Composable
private fun EmptyState(onFindLawyers: () -> Unit) {
    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(AskvocateSpacing.xxl),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center,
    ) {
        Icon(
            painter = painterResource(R.drawable.ic_history),
            contentDescription = null,
            tint = MaterialTheme.colorScheme.primary,
            modifier = Modifier.size(72.dp),
        )
        Spacer(Modifier.height(AskvocateSpacing.lg))
        Text(
            text = stringResource(R.string.history_empty_title),
            style = MaterialTheme.typography.titleLarge,
            color = MaterialTheme.colorScheme.onBackground,
        )
        Spacer(Modifier.height(AskvocateSpacing.sm))
        Text(
            text = stringResource(R.string.history_empty_description),
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            textAlign = TextAlign.Center,
        )
        Spacer(Modifier.height(AskvocateSpacing.xl))
        Button(onClick = onFindLawyers) {
            Text(stringResource(R.string.find_lawyers_now))
        }
    }
}

@Preview(showBackground = true)
@Composable
fun SearchHistoryScreenPreview() {
    AskvocateTheme {
        SearchHistoryScreen(
            state = SearchHistoryUiState(
                loading = false,
                entries = listOf(
                    SearchHistoryEntry(
                        id = "1",
                        query = "Property dispute with my landlord",
                        detectedDomain = "Property Law",
                        classificationReason = "",
                        needsClarification = false,
                        clarificationQuestion = "",
                        lawyers = listOf(
                            SavedAdvocate(
                                lawyerId = "l1",
                                name = "Adv. Meera Sharma",
                                specialty = "Property Law",
                                location = "Mumbai",
                                rating = 4.8,
                                yearsExperience = 12,
                                consultationFee = 1500,
                                isVerified = true,
                            ),
                        ),
                        createdAt = 1_700_000_000_000L,
                    ),
                ),
            ),
            snackbarHostState = remember { SnackbarHostState() },
            onBack = {},
            onRetry = {},
            onFindLawyers = {},
            onLawyerClick = {},
            onDelete = {},
            onSave = {},
        )
    }
}
