package com.example.askvocate.ui.auth

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.example.askvocate.util.SessionManager
import kotlinx.coroutines.async
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import kotlinx.coroutines.withTimeoutOrNull

sealed interface SplashState {
    data object Loading : SplashState
    data class Ready(val loggedIn: Boolean) : SplashState
}

/**
 * Owns the splash decision so it survives view destruction.
 *
 * The previous implementation navigated from a one-shot coroutine tied to the view
 * lifecycle. If the app was backgrounded while loading, that navigation could be lost
 * and nothing retried it — the splash stayed on screen forever. A StateFlow keeps the
 * result and re-delivers it whenever the Fragment starts collecting again.
 */
class SplashViewModel(application: Application) : AndroidViewModel(application) {
    private val _state = MutableStateFlow<SplashState>(SplashState.Loading)
    val state = _state.asStateFlow()

    private var started = false

    fun start() {
        if (started) return
        started = true

        viewModelScope.launch {
            val app = getApplication<Application>()

            // Keep the brand animation visible, but never let validation hold the
            // splash hostage: validation starts with the animation, so it has only
            // the remaining budget to finish. Worst case is VALIDATION_TIMEOUT_MILLIS.
            val minimumDisplay = async { delay(MIN_SPLASH_MILLIS) }
            val validationJob = async { SessionManager.validateWithServer(app) }
            minimumDisplay.await()
            val remainingBudget = (VALIDATION_TIMEOUT_MILLIS - MIN_SPLASH_MILLIS)
                .coerceAtLeast(0L)
            val validation = withTimeoutOrNull(remainingBudget) {
                validationJob.await()
            } ?: SessionManager.ValidationResult.UNAVAILABLE

            val needsNewAppSession = SessionManager.getUserRole(app)
                .equals("CLIENT", ignoreCase = true) &&
                SessionManager.getAppToken(app).isBlank()

            if (validation == SessionManager.ValidationResult.INVALID || needsNewAppSession) {
                SessionManager.setLoggedIn(app, false)
            }

            val loggedIn = SessionManager.isLoggedIn(app) &&
                validation != SessionManager.ValidationResult.INVALID
            _state.value = SplashState.Ready(loggedIn)
        }
    }

    private companion object {
        const val MIN_SPLASH_MILLIS = 4_000L
        const val VALIDATION_TIMEOUT_MILLIS = 8_000L
    }
}
