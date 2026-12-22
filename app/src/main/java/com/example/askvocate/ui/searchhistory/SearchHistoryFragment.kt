package com.example.askvocate.ui.searchhistory

import android.os.Bundle
import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import androidx.compose.material3.SnackbarHostState
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.platform.ComposeView
import androidx.compose.ui.platform.ViewCompositionStrategy
import androidx.fragment.app.Fragment
import androidx.fragment.app.viewModels
import androidx.lifecycle.compose.LifecycleResumeEffect
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.navigation.fragment.findNavController
import com.example.askvocate.R
import com.example.askvocate.ui.theme.AskvocateTheme

/**
 * Compose host for [SearchHistoryScreen].
 *
 * The fragment only wires navigation and lifecycle; all screen state lives in
 * [SearchHistoryViewModel]. New screens follow this same thin-shell pattern while
 * the rest of the app migrates from Views to Compose.
 */
class SearchHistoryFragment : Fragment() {

    private val viewModel: SearchHistoryViewModel by viewModels()

    override fun onCreateView(
        inflater: LayoutInflater,
        container: ViewGroup?,
        savedInstanceState: Bundle?,
    ): View = ComposeView(requireContext()).apply {
        // Drop the composition when the fragment's view is destroyed, not the activity.
        setViewCompositionStrategy(ViewCompositionStrategy.DisposeOnViewTreeLifecycleDestroyed)
        setContent {
            AskvocateTheme {
                val state by viewModel.state.collectAsStateWithLifecycle()
                val snackbarHostState = remember { SnackbarHostState() }

                LaunchedEffect(viewModel) {
                    viewModel.messages.collect { message ->
                        snackbarHostState.showSnackbar(message)
                    }
                }
                LifecycleResumeEffect(viewModel) {
                    viewModel.refresh()
                    onPauseOrDispose { }
                }

                SearchHistoryScreen(
                    state = state,
                    snackbarHostState = snackbarHostState,
                    onBack = {
                        if (!findNavController().navigateUp()) {
                            findNavController().navigate(R.id.nav_home)
                        }
                    },
                    onRetry = viewModel::refresh,
                    onFindLawyers = { findNavController().navigate(R.id.nav_find_lawyers) },
                    onLawyerClick = { lawyerId ->
                        findNavController().navigate(
                            R.id.nav_lawyer_profile,
                            Bundle().apply { putString("lawyerId", lawyerId) },
                        )
                    },
                    onDelete = viewModel::delete,
                    onSave = viewModel::save,
                )
            }
        }
    }
}
