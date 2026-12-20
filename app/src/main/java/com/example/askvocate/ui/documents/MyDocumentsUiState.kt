package com.example.askvocate.ui.documents

import androidx.compose.runtime.Immutable

/**
 * Everything the My Documents Compose screen needs to render.
 *
 * The fragment remains the controller (image pickers, camera, QR scanner, selfie,
 * uploads) and updates this single immutable state; Compose never touches a View.
 */
@Immutable
data class MyDocsUiState(
    val docs: List<MyDocument> = emptyList(),
    val selected: MyDocument? = null,
    val initialLoading: Boolean = false,
    val refreshing: Boolean = false,
    val loadError: String? = null,
    val busyTitle: String? = null,
    val busyDetail: String? = null,
    val frontReady: Boolean = false,
    val backReady: Boolean = false,
    val aadhaarVisible: Boolean = false,
    val revealedAadhaar: String? = null,
    val panVisible: Boolean = false,
    val revealedPan: String? = null,
    val enrollmentVisible: Boolean = false,
    val revealedEnrollment: String? = null,
) {
    val busy: Boolean get() = busyTitle != null
}
