package com.example.askvocate.ui.searchhistory

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.example.askvocate.R
import com.example.askvocate.data.model.SearchHistoryEntry
import com.example.askvocate.data.repository.SearchHistoryRepository
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.receiveAsFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

data class SearchHistoryUiState(
    val loading: Boolean = true,
    val entries: List<SearchHistoryEntry> = emptyList(),
    val savedIds: Set<String> = emptySet(),
    val error: String? = null,
)

/**
 * Holds the search-history screen state so the Compose UI stays declarative.
 * All network work stays on [Dispatchers.IO]; the repository itself is unchanged.
 */
class SearchHistoryViewModel(application: Application) : AndroidViewModel(application) {
    private val repository = SearchHistoryRepository(application)
    private val _state = MutableStateFlow(SearchHistoryUiState())
    val state = _state.asStateFlow()

    private val _messages = Channel<String>(Channel.BUFFERED)
    val messages = _messages.receiveAsFlow()

    private var refreshJob: Job? = null

    fun refresh() {
        refreshJob?.cancel()
        refreshJob = viewModelScope.launch {
            _state.update { it.copy(loading = true, error = null) }
            runCatching {
                withContext(Dispatchers.IO) {
                    repository.list() to repository.savedHistoryIds()
                }
            }.onSuccess { (entries, savedIds) ->
                _state.value = SearchHistoryUiState(
                    loading = false,
                    entries = entries,
                    savedIds = savedIds,
                    error = null,
                )
            }.onFailure { throwable ->
                _state.update {
                    it.copy(
                        loading = false,
                        error = throwable.message
                            ?: getApplication<Application>().getString(R.string.history_load_failed),
                    )
                }
            }
        }
    }

    fun delete(id: String) = mutate { repository.delete(id) }

    fun save(id: String) = mutate { repository.saveChoice(id) }

    private fun mutate(action: () -> Unit) {
        viewModelScope.launch {
            runCatching { withContext(Dispatchers.IO) { action() } }
                .onSuccess { refresh() }
                .onFailure {
                    _messages.send(
                        it.message
                            ?: getApplication<Application>().getString(R.string.history_sync_failed),
                    )
                }
        }
    }
}
