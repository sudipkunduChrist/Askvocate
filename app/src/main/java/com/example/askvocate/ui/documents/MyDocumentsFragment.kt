package com.example.askvocate.ui.documents

import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.media.ExifInterface
import android.net.Uri
import android.os.Bundle
import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import android.widget.ImageView
import com.example.askvocate.util.AppToast as Toast
import com.example.askvocate.util.ToastType
import androidx.activity.OnBackPressedCallback
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.platform.ComposeView
import androidx.compose.ui.platform.ViewCompositionStrategy
import androidx.core.content.FileProvider
import androidx.fragment.app.Fragment
import androidx.fragment.app.viewModels
import androidx.lifecycle.ViewModel
import androidx.lifecycle.lifecycleScope
import androidx.navigation.fragment.findNavController
import com.example.askvocate.R
import com.example.askvocate.ui.theme.AskvocateTheme
import com.example.askvocate.ui.verification.LiveSelfieActivity
import com.example.askvocate.util.NetworkMonitor
import com.google.android.material.dialog.MaterialAlertDialogBuilder
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.cancelChildren
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.ByteArrayInputStream
import java.io.File

/**
 * Controller for My Documents.
 *
 * The rendering layer moved to Compose ([MyDocumentsScreen]); this fragment keeps the
 * pieces that need an Activity — image pickers, camera, QR scanner, live selfie, media
 * dialogs and file downloads — plus the API calls and cache. Every state change goes
 * through [MyDocsUiState], so the UI stays declarative while behaviour is unchanged.
 */
class MyDocumentsFragment : Fragment() {
    private val documentState: MyDocumentsState by viewModels()
    private lateinit var api: MyDocumentsApi
    private lateinit var docsCache: DocumentsCache
    private var selectedType: String? = null
    private var selected: MyDocument? = null
    private var front: Uri?
        get() = documentState.front
        set(value) { documentState.front = value }
    private var back: Uri?
        get() = documentState.back
        set(value) { documentState.back = value }
    private var pickingBack: Boolean
        get() = documentState.pickingBack
        set(value) { documentState.pickingBack = value }
    private var cameraUri: Uri?
        get() = documentState.cameraUri
        set(value) { documentState.cameraUri = value }
    private var downloadBytes: ByteArray? = null
    private var qrScanType: String? = null
    private var qrPhotoType: String? = null
    private var wasOnline = true

    private val chooseImage = registerForActivityResult(ActivityResultContracts.GetContent()) { uri ->
        if (uri != null) runCatching { selectedImage(uri) }
            .onFailure { message(it.message ?: "Could not read the selected image.") }
    }
    private val takePhoto = registerForActivityResult(ActivityResultContracts.TakePicture()) { success ->
        if (success) cameraUri?.let(::selectedImage)
        else {
            documentState.discardPendingCapture()
            message("Photo was not captured. Try again or choose an image from files.")
        }
    }
    private val cameraPermission = registerForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        if (granted) runCatching { launchCamera() }
            .onFailure { message(it.message ?: "Could not open the camera.") }
        else message("Camera permission is needed to take a photo.")
    }
    private val saveImage = registerForActivityResult(ActivityResultContracts.CreateDocument("image/*")) { uri ->
        val bytes = downloadBytes ?: return@registerForActivityResult
        downloadBytes = null
        if (uri != null) viewLifecycleOwner.lifecycleScope.launch {
            setBusy(true, "Saving image", "Writing the document image to your device…")
            runCatching {
                requireContext().contentResolver.openOutputStream(uri)?.use { it.write(bytes) }
                    ?: error("Could not save the image.")
            }.onSuccess { message("Document image saved.", ToastType.SUCCESS) }
                .onFailure { message(it.message ?: "Download failed.") }
            setBusy(false)
        }
    }
    private val liveQrScanner =
        registerForActivityResult(ActivityResultContracts.StartActivityForResult()) { result ->
            val type = qrScanType ?: "PAN"
            qrScanType = null
            if (result.resultCode != android.app.Activity.RESULT_OK) return@registerForActivityResult
            val contents = result.data?.getStringExtra(QrScanActivity.EXTRA_QR_TEXT)?.trim()
            // A still of the scan is saved so the backend can decode it and the image
            // remains available for selfie matching.
            val captured = result.data?.getStringExtra(QrScanActivity.EXTRA_IMAGE_PATH)
                ?.let(::File)?.takeIf { it.isFile }
            if (type == "BAR_COUNCIL_ID") {
                if (contents != null) {
                    captured?.let { file -> runCatching { File(file.absolutePath).delete() } }
                    scanBarIdCode(contents)
                } else {
                    message("Could not read the card code. Try again or upload the card photo.")
                }
                return@registerForActivityResult
            }
            if (captured != null && type != "BAR_COUNCIL_ID") {
                submitQrImage(type, Uri.fromFile(captured))
                return@registerForActivityResult
            }
            if (type == "PAN" && contents != null &&
                contents.all(Char::isDigit) && contents.length % 4 == 0) {
                scanPanQrText(contents)
            } else {
                message("Could not capture the QR image. Use the photo upload option.")
            }
        }
    private val qrPhotoCameraPermission =
        registerForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
            if (granted) runCatching { launchQrCamera() }
                .onFailure { message(it.message ?: "Could not open the camera.") }
            else message("Camera permission is needed to take a photo.")
        }
    private val qrPhotoCamera = registerForActivityResult(ActivityResultContracts.TakePicture()) { success ->
        val uri = documentState.qrCameraUri
        val type = qrPhotoType ?: "PAN"
        qrPhotoType = null
        if (success && uri != null) submitQrImage(type, uri)
        else {
            documentState.discardQrCapture()
            message("Photo was not captured. Try again or choose an image from files.")
        }
    }
    private val qrPhotoPicker = registerForActivityResult(ActivityResultContracts.GetContent()) { uri ->
        val type = qrPhotoType ?: "PAN"
        qrPhotoType = null
        if (uri != null) runCatching { submitQrImage(type, uri) }
            .onFailure { message(it.message ?: "Could not read the selected image.") }
    }

    override fun onCreateView(
        inflater: LayoutInflater,
        container: ViewGroup?,
        savedInstanceState: Bundle?,
    ): View = ComposeView(requireContext()).apply {
        setViewCompositionStrategy(ViewCompositionStrategy.DisposeOnViewTreeLifecycleDestroyed)
        setContent {
            AskvocateTheme {
                MyDocumentsScreen(
                    state = documentState.uiState,
                    onBack = ::goBack,
                    onRefresh = { refresh() },
                    onRetryLoad = { refresh(showInitialOverlay = true) },
                    onOpenDocument = ::openDocument,
                    onCheckStatus = { refresh() },
                    onRetryQr = ::launchLiveQrScanner,
                    onChooseQrPhoto = ::chooseQrPhotoSource,
                    onOpenHelp = ::openDocumentHelp,
                    onScanCard = ::launchLiveQrScanner,
                    onStartSelfie = ::startSelfie,
                    onChooseFront = { chooseSource(false) },
                    onChooseBack = { chooseSource(true) },
                    onSubmit = ::submitSelected,
                    onShowMedia = ::showMedia,
                    onDownload = ::startDownload,
                    onRevealAadhaar = ::revealAadhaar,
                    onRevealPan = ::revealPan,
                    onRevealEnrollment = ::revealEnrollment,
                    loadPreview = ::loadPreview,
                )
            }
        }
    }

    override fun onViewCreated(view: View, savedInstanceState: Bundle?) {
        super.onViewCreated(view, savedInstanceState)
        api = MyDocumentsApi(requireContext().applicationContext)
        docsCache = DocumentsCache(requireContext())

        requireActivity().onBackPressedDispatcher.addCallback(
            viewLifecycleOwner,
            object : OnBackPressedCallback(true) {
                override fun handleOnBackPressed() = goBack()
            },
        )

        selectedType = savedInstanceState?.getString("type")
        savedInstanceState?.let { state ->
            front = state.getString("front_uri")?.let(Uri::parse) ?: front
            back = state.getString("back_uri")?.let(Uri::parse) ?: back
            cameraUri = state.getString("camera_uri")?.let(Uri::parse) ?: cameraUri
            documentState.qrCameraUri = state.getString("qr_camera_uri")?.let(Uri::parse)
                ?: documentState.qrCameraUri
            pickingBack = state.getBoolean("picking_back", pickingBack)
        }

        val cached = documentState.documents ?: docsCache.load()
        if (cached == null) {
            refresh(showInitialOverlay = true)
        } else {
            documentState.documents = cached
            showCached(cached)
            // Refresh in the background; keep showing the cache if the network fails.
            refresh()
        }

        wasOnline = NetworkMonitor.online.value
        viewLifecycleOwner.lifecycleScope.launch {
            NetworkMonitor.online.collect { online ->
                if (online && !wasOnline && isAdded) refresh()
                wasOnline = online
            }
        }
    }

    override fun onSaveInstanceState(outState: Bundle) {
        super.onSaveInstanceState(outState)
        outState.putString("type", selectedType)
        outState.putString("front_uri", front?.toString())
        outState.putString("back_uri", back?.toString())
        outState.putString("camera_uri", cameraUri?.toString())
        outState.putString("qr_camera_uri", documentState.qrCameraUri?.toString())
        outState.putBoolean("picking_back", pickingBack)
    }

    override fun onStop() {
        documentState.uiState = documentState.uiState.copy(
            aadhaarVisible = false,
            revealedAadhaar = null,
            panVisible = false,
            revealedPan = null,
            enrollmentVisible = false,
            revealedEnrollment = null,
        )
        super.onStop()
    }

    override fun onDestroyView() {
        viewLifecycleOwner.lifecycleScope.coroutineContext.cancelChildren()
        super.onDestroyView()
    }

    // ── State ─────────────────────────────────────────────────────────

    private fun showCached(docs: List<MyDocument>) {
        val type = selectedType
        val doc = docs.firstOrNull { it.type == type }
        if (type != null && doc != null) {
            selected = doc
            renderDetail(doc)
        } else {
            selectedType = null
            renderList(docs)
        }
    }

    private fun refresh(showInitialOverlay: Boolean = false) {
        if (documentState.uiState.busy || documentState.uiState.refreshing) return
        val type = selectedType
        documentState.uiState = documentState.uiState.copy(
            initialLoading = showInitialOverlay && documentState.documents == null,
            refreshing = !showInitialOverlay,
            loadError = null,
        )

        viewLifecycleOwner.lifecycleScope.launch {
            runCatching {
                if (showInitialOverlay || type == null) {
                    val docs = api.list()
                    documentState.documents = docs
                    persistDocuments()
                    showCached(docs)
                } else {
                    val doc = api.detail(type)
                    documentState.documents = documentState.documents?.map {
                        if (it.type == type) doc else it
                    }
                    persistDocuments()
                    if (selectedType == type) renderDetail(doc)
                }
            }.onFailure { error ->
                if (showInitialOverlay && documentState.documents == null) {
                    update { it.copy(loadError = friendlyError(error)) }
                } else {
                    message(friendlyError(error))
                }
            }
            update {
                it.copy(
                    docs = documentState.documents ?: it.docs,
                    initialLoading = false,
                    refreshing = false,
                )
            }
        }
    }

    private fun renderList(docs: List<MyDocument>) {
        selected = null
        documentState.uiState = documentState.uiState.copy(
            docs = docs,
            selected = null,
            initialLoading = false,
            loadError = null,
            frontReady = false,
            backReady = false,
            aadhaarVisible = false,
            revealedAadhaar = null,
            panVisible = false,
            revealedPan = null,
            enrollmentVisible = false,
            revealedEnrollment = null,
        )
    }

    private fun renderDetail(doc: MyDocument) {
        selected = doc
        documentState.uiState = documentState.uiState.copy(
            selected = doc,
            initialLoading = false,
            loadError = null,
            frontReady = front != null,
            backReady = back != null,
        )
    }

    private fun openDocument(doc: MyDocument) {
        selectedType = doc.type
        selected = doc
        front = null
        back = null
        documentState.uiState = documentState.uiState.copy(
            selected = doc,
            frontReady = false,
            backReady = false,
            aadhaarVisible = false,
            revealedAadhaar = null,
            panVisible = false,
            revealedPan = null,
            enrollmentVisible = false,
            revealedEnrollment = null,
        )
    }

    private fun goBack() {
        viewLifecycleOwner.lifecycleScope.coroutineContext.cancelChildren()
        setBusy(false)
        if (selectedType != null) {
            selectedType = null
            selected = null
            front = null
            back = null
            documentState.clearCapturedFiles()
            renderList(documentState.documents ?: emptyList())
        } else {
            findNavController().navigateUp()
        }
    }

    private fun setBusy(
        value: Boolean,
        title: String = "Loading documents",
        detail: String = "Getting the latest status…",
    ) {
        documentState.uiState = documentState.uiState.copy(
            busyTitle = if (value) title else null,
            busyDetail = if (value) detail else null,
        )
    }

    private fun update(transform: (MyDocsUiState) -> MyDocsUiState) {
        documentState.uiState = transform(documentState.uiState)
    }

    // ── Capture / upload flow ─────────────────────────────────────────

    private fun selectedImage(uri: Uri) {
        if (pickingBack) back = uri else front = uri
        update { it.copy(frontReady = front != null, backReady = back != null) }
    }

    private fun chooseSource(isBack: Boolean) {
        pickingBack = isBack
        MaterialAlertDialogBuilder(requireContext())
            .setTitle("Add ${if (isBack) "back" else "front"} image")
            .setItems(arrayOf("Take photo", "Choose from files")) { _, which ->
                if (which == 0) {
                    cameraPermission.launch(android.Manifest.permission.CAMERA)
                } else {
                    runCatching { chooseImage.launch("image/*") }
                        .onFailure { message(it.message ?: "Could not open image files.") }
                }
            }
            .show()
    }

    private fun launchCamera() {
        val dir = File(requireContext().cacheDir, "document_captures").apply { mkdirs() }
        val file = File.createTempFile("capture_", ".jpg", dir)
        documentState.capturedFiles.add(file)
        cameraUri = FileProvider.getUriForFile(
            requireContext(),
            "${requireContext().packageName}.documents",
            file,
        )
        takePhoto.launch(cameraUri!!)
    }

    private fun submitSelected() {
        val doc = selected ?: return
        val first = front
        if (first == null) {
            message("Choose the front image first.")
            return
        }
        if (doc.requiresBack && back == null) {
            message("Choose the back image too.")
            return
        }
        submit(doc.type, first, back)
    }

    private fun submit(type: String, first: Uri, second: Uri?) {
        setBusy(true, "Submitting document", "Preparing your image for secure upload…")
        viewLifecycleOwner.lifecycleScope.launch {
            runCatching { api.upload(type, first, second) }
                .onSuccess { doc ->
                    documentState.documents = documentState.documents?.map { existing ->
                        if (existing.type == type) doc else existing
                    }
                    persistDocuments()
                    front = null
                    back = null
                    documentState.clearCapturedFiles()
                    applyDocument(doc)
                }
                .onFailure { message(it.message ?: "Upload failed. Please try again.") }
            setBusy(false)
        }
    }

    private fun submitQrImage(type: String, uri: Uri) {
        val name = if (type == "AADHAAR") "Aadhaar" else "PAN"
        setBusy(true, "Verifying $name QR", "Reading the signed QR…")
        viewLifecycleOwner.lifecycleScope.launch {
            val result = runCatching {
                if (type == "AADHAAR") api.submitAadhaarImage(uri) else api.submitPanImage(uri)
            }
            documentState.discardQrCapture()
            if (uri.scheme == "file") uri.path?.let { File(it).delete() }
            result.onSuccess(::applyDocument)
                .onFailure { message(it.message ?: "Could not verify the QR.") }
            setBusy(false)
        }
    }

    private fun scanBarIdCode(codeText: String) {
        setBusy(true, "Checking card code", "Matching the barcode/QR with the printed card…")
        viewLifecycleOwner.lifecycleScope.launch {
            var scannedDoc: MyDocument? = null
            val scanError = runCatching { api.scanBarIdCode(codeText) }
                .onSuccess { scannedDoc = it }
                .exceptionOrNull()?.message
            runCatching { api.detail("BAR_COUNCIL_ID") }
                .onSuccess(::applyDocument)
                .onFailure {
                    val fallback = scannedDoc
                    if (fallback != null) applyDocument(fallback)
                    else message(scanError ?: it.message ?: "Could not check the card code.")
                }
            setBusy(false)
        }
    }

    private fun scanPanQrText(qrText: String) {
        setBusy(true, "Verifying PAN QR", "Decoding the signed PAN QR…")
        viewLifecycleOwner.lifecycleScope.launch {
            var scannedDoc: MyDocument? = null
            val scanError = runCatching { api.scanPanQrText(qrText) }
                .onSuccess { scannedDoc = it }
                .exceptionOrNull()?.message
            // The backend may already have saved the QR data even if the scan response
            // failed. Re-read the authoritative detail so the UI never stays stale.
            runCatching { api.detail("PAN") }
                .onSuccess(::applyDocument)
                .onFailure {
                    val fallback = scannedDoc
                    if (fallback != null) applyDocument(fallback)
                    else message(scanError ?: it.message ?: "Could not verify the PAN QR.")
                }
            setBusy(false)
        }
    }

    private fun applyDocument(doc: MyDocument) {
        documentState.documents = documentState.documents?.map {
            if (it.type == doc.type) doc else it
        }
        persistDocuments()
        selectedType = doc.type
        selected = doc
        front = null
        back = null
        update {
            it.copy(
                docs = documentState.documents ?: it.docs,
                frontReady = false,
                backReady = false,
            )
        }
        renderDetail(doc)

        when (doc.status) {
            "VERIFIED" -> message("${doc.title} verified successfully.", ToastType.SUCCESS)
            "PENDING" -> {
                val unreadable = doc.pendingReason?.endsWith("_UNREADABLE") == true
                message(
                    when {
                        unreadable ->
                            "Invalid '${doc.title}'. Please upload again for verification."
                        doc.pendingReason == "PAN_WAITING_AADHAAR" ->
                            "PAN QR verified. Verify your Aadhaar to finish."
                        doc.pendingReason == "AWAITING_IDENTITY" ->
                            "${doc.title} verified. Verify your Aadhaar or PAN to auto-approve."
                        doc.requiresManualReview ->
                            "${doc.title} is blurry or unclear. Sent for manual review."
                        else -> "${doc.title} verification is pending."
                    },
                    if (unreadable) ToastType.ERROR else ToastType.INFO,
                )
            }
        }
    }

    private fun launchLiveQrScanner(type: String) {
        qrScanType = type
        val prompt = when (type) {
            "AADHAAR" -> getString(R.string.aadhaar_qr_scan_prompt)
            "BAR_COUNCIL_ID" -> "Point the camera at the barcode or QR on the Bar Council ID Card"
            else -> getString(R.string.pan_qr_scan_prompt)
        }
        liveQrScanner.launch(
            Intent(requireContext(), QrScanActivity::class.java)
                .putExtra(QrScanActivity.EXTRA_PROMPT, prompt),
        )
    }

    private fun chooseQrPhotoSource(type: String) {
        qrPhotoType = type
        val name = if (type == "AADHAAR") "Aadhaar" else "PAN"
        MaterialAlertDialogBuilder(requireContext())
            .setTitle("Add a photo of the $name QR")
            .setItems(arrayOf("Take photo", "Choose from files")) { _, which ->
                if (which == 0) {
                    qrPhotoCameraPermission.launch(android.Manifest.permission.CAMERA)
                } else {
                    runCatching { qrPhotoPicker.launch("image/*") }
                        .onFailure { message(it.message ?: "Could not open image files.") }
                }
            }
            .show()
    }

    private fun launchQrCamera() {
        val dir = File(requireContext().cacheDir, "document_captures").apply { mkdirs() }
        val file = File.createTempFile("qr_", ".jpg", dir)
        val uri = FileProvider.getUriForFile(
            requireContext(),
            "${requireContext().packageName}.documents",
            file,
        )
        documentState.qrCameraFile = file
        documentState.qrCameraUri = uri
        qrPhotoCamera.launch(uri)
    }

    private fun startSelfie() {
        runCatching { startActivity(Intent(requireContext(), LiveSelfieActivity::class.java)) }
            .onFailure { message(it.message ?: "Could not start selfie verification.") }
    }

    private fun openDocumentHelp() {
        runCatching { startActivity(Intent(requireContext(), DocumentHelpActivity::class.java)) }
            .onFailure { message(it.message ?: "Could not open the help page.") }
    }

    // ── Reveal / media ────────────────────────────────────────────────

    private fun revealAadhaar() {
        val state = documentState.uiState
        when {
            state.aadhaarVisible -> update {
                it.copy(aadhaarVisible = false, revealedAadhaar = null)
            }
            state.revealedAadhaar != null -> update { it.copy(aadhaarVisible = true) }
            else -> {
                setBusy(true, "Revealing Aadhaar number", "Fetching your verified number…")
                viewLifecycleOwner.lifecycleScope.launch {
                    runCatching { api.revealAadhaarNumber() }
                        .onSuccess { number ->
                            if (selectedType == "AADHAAR") update {
                                it.copy(revealedAadhaar = number, aadhaarVisible = true)
                            }
                        }
                        .onFailure { message(it.message ?: "Could not reveal Aadhaar number.") }
                    setBusy(false)
                }
            }
        }
    }

    private fun revealPan() {
        val state = documentState.uiState
        when {
            state.panVisible -> update { it.copy(panVisible = false, revealedPan = null) }
            state.revealedPan != null -> update { it.copy(panVisible = true) }
            else -> {
                setBusy(true, "Revealing PAN number", "Fetching your verified PAN…")
                viewLifecycleOwner.lifecycleScope.launch {
                    runCatching { api.revealPanNumber() }
                        .onSuccess { number ->
                            if (selectedType == "PAN") update {
                                it.copy(revealedPan = number, panVisible = true)
                            }
                        }
                        .onFailure { message(it.message ?: "Could not reveal PAN number.") }
                    setBusy(false)
                }
            }
        }
    }

    private fun revealEnrollment() {
        val state = documentState.uiState
        when {
            state.enrollmentVisible -> update {
                it.copy(enrollmentVisible = false, revealedEnrollment = null)
            }
            state.revealedEnrollment != null -> update { it.copy(enrollmentVisible = true) }
            else -> {
                setBusy(true, "Revealing enrollment number", "Fetching the saved enrollment number…")
                viewLifecycleOwner.lifecycleScope.launch {
                    runCatching { api.revealBarEnrollmentNumber() }
                        .onSuccess { number ->
                            if (selectedType == "BAR_COUNCIL_ID") update {
                                it.copy(revealedEnrollment = number, enrollmentVisible = true)
                            }
                        }
                        .onFailure { message(it.message ?: "Could not reveal enrollment number.") }
                    setBusy(false)
                }
            }
        }
    }

    private fun showMedia(type: String, side: String) {
        setBusy(true, "Opening image", "Loading the saved document photo…")
        viewLifecycleOwner.lifecycleScope.launch {
            runCatching {
                val bytes = loadMedia(type, side)
                decodeUpright(bytes, 2048) ?: error("Cannot open image.")
            }.onSuccess { bitmap ->
                if (isAdded) {
                    MaterialAlertDialogBuilder(requireContext())
                        .setTitle("${side.replaceFirstChar { it.uppercase() }} image")
                        .setView(ImageView(requireContext()).apply {
                            setImageBitmap(bitmap)
                            adjustViewBounds = true
                            setPadding(16, 16, 16, 16)
                        })
                        .setPositiveButton("Close", null)
                        .show()
                }
            }.onFailure { message(it.message ?: "Could not open image.") }
            setBusy(false)
        }
    }

    private fun startDownload(type: String, side: String) {
        setBusy(true, "Preparing download", "Getting the saved document image…")
        viewLifecycleOwner.lifecycleScope.launch {
            runCatching { loadMedia(type, side) }
                .onSuccess { bytes ->
                    downloadBytes = bytes
                    val extension = when {
                        bytes.size > 8 && bytes[0] == 0x89.toByte() &&
                            bytes[1] == 'P'.code.toByte() -> "png"
                        bytes.size > 12 && String(bytes, 0, 4) == "RIFF" -> "webp"
                        else -> "jpg"
                    }
                    saveImage.launch("${type.lowercase()}_$side.$extension")
                }
                .onFailure { message(it.message ?: "Download failed.") }
            setBusy(false)
        }
    }

    private suspend fun loadMedia(type: String, side: String): ByteArray =
        withContext(Dispatchers.IO) {
            try {
                val bytes = api.media(type, side)
                docsCache.saveImage(type, side, bytes)
                bytes
            } catch (error: Exception) {
                docsCache.image(type, side) ?: throw IllegalStateException(
                    if (NetworkMonitor.online.value) {
                        "Could not load this image. Please try again."
                    } else {
                        "This image isn't available offline."
                    },
                )
            }
        }

    private suspend fun loadPreview(type: String, side: String): ImageBitmap? =
        withContext(Dispatchers.IO) {
            runCatching {
                decodeUpright(loadMedia(type, side), 1200)?.asImageBitmap()
            }.getOrNull()
        }

    /** Camera JPEGs carry EXIF rotation; apply it so previews are upright (portrait selfies). */
    private fun decodeUpright(bytes: ByteArray, maxDimension: Int = 2048): Bitmap? {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
        val largest = maxOf(bounds.outWidth, bounds.outHeight)
        if (largest <= 0) return null
        var sample = 1
        while (largest / sample > maxDimension) sample *= 2
        val options = BitmapFactory.Options().apply { inSampleSize = sample }
        val bitmap = BitmapFactory.decodeByteArray(bytes, 0, bytes.size, options) ?: return null
        val orientation = runCatching {
            ExifInterface(ByteArrayInputStream(bytes)).getAttributeInt(
                ExifInterface.TAG_ORIENTATION,
                ExifInterface.ORIENTATION_NORMAL,
            )
        }.getOrDefault(ExifInterface.ORIENTATION_NORMAL)
        val matrix = Matrix()
        when (orientation) {
            ExifInterface.ORIENTATION_ROTATE_90 -> matrix.postRotate(90f)
            ExifInterface.ORIENTATION_ROTATE_180 -> matrix.postRotate(180f)
            ExifInterface.ORIENTATION_ROTATE_270 -> matrix.postRotate(270f)
            ExifInterface.ORIENTATION_FLIP_HORIZONTAL -> matrix.postScale(-1f, 1f)
            ExifInterface.ORIENTATION_FLIP_VERTICAL -> matrix.postScale(1f, -1f)
            ExifInterface.ORIENTATION_TRANSPOSE -> {
                matrix.postRotate(90f)
                matrix.postScale(-1f, 1f)
            }
            ExifInterface.ORIENTATION_TRANSVERSE -> {
                matrix.postRotate(270f)
                matrix.postScale(-1f, 1f)
            }
            else -> return bitmap
        }
        return runCatching {
            Bitmap.createBitmap(bitmap, 0, 0, bitmap.width, bitmap.height, matrix, true)
                .also { if (it !== bitmap) bitmap.recycle() }
        }.getOrDefault(bitmap)
    }

    // ── Helpers ───────────────────────────────────────────────────────

    private fun persistDocuments() {
        val docs = documentState.documents ?: return
        viewLifecycleOwner.lifecycleScope.launch(Dispatchers.IO) { docsCache.save(docs) }
    }

    private fun friendlyError(error: Throwable): String {
        val text = error.message.orEmpty().trim()
        return if (text.isBlank() || text.contains("Exception") || text.length > 160) {
            "Could not load your documents. Check your connection and try again."
        } else {
            text
        }
    }

    private fun message(text: String, type: ToastType = ToastType.ERROR) {
        if (isAdded) Toast.makeText(requireContext(), text, Toast.LENGTH_LONG, type).show()
    }
}

internal class MyDocumentsState : ViewModel() {
    var documents: List<MyDocument>? = null

    /** Compose-observable screen state. Mutated only on the main thread. */
    var uiState by mutableStateOf(MyDocsUiState())

    var front: Uri? = null
    var back: Uri? = null
    var pickingBack = false
    var cameraUri: Uri? = null
    var qrCameraUri: Uri? = null
    var qrCameraFile: File? = null
    val capturedFiles = mutableSetOf<File>()

    fun discardPendingCapture() {
        capturedFiles.lastOrNull()?.let { file ->
            file.delete()
            capturedFiles.remove(file)
        }
        cameraUri = null
    }

    fun discardQrCapture() {
        qrCameraFile?.delete()
        qrCameraFile = null
        qrCameraUri = null
    }

    fun clearCapturedFiles() {
        capturedFiles.forEach(File::delete)
        capturedFiles.clear()
        discardQrCapture()
        cameraUri = null
    }

    override fun onCleared() {
        clearCapturedFiles()
        super.onCleared()
    }
}
