package com.example.askvocate.ui.documents

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.net.Uri
import android.media.ExifInterface
import com.example.askvocate.network.ApiConfig
import com.example.askvocate.util.SessionManager
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.SocketTimeoutException
import java.net.URL
import java.io.File
import java.io.FileOutputStream
import java.io.IOException
import java.util.UUID

private fun JSONObject.optionalText(key: String): String? =
    if (!has(key) || isNull(key)) null else optString(key).trim()
        .takeIf { it.isNotEmpty() && !it.equals("null", ignoreCase = true) }

data class MyDocument(
    val type: String, val title: String, val status: String, val note: String?,
    val maskedNumber: String?, val details: Map<String, String>, val submittedAt: String?,
    val verifiedAt: String?, val media: List<String>, val requiresBack: Boolean,
    val uploadOnly: Boolean, val liveCapture: Boolean, val aadhaarNumber: String? = null,
    val panNumber: String? = null,
    val qrDetails: Map<String, String> = emptyMap(), val qrPhotoUrl: String? = null,
    val requiresManualReview: Boolean = false, val pendingReason: String? = null,
    val required: Boolean = false, val requirementGroup: String? = null,
    val mismatchFields: List<String> = emptyList()
) {
    /** Verified documents are authoritative; never surface stale mismatch data as an error. */
    val visibleMismatchFields: List<String>
        get() = if (status == "VERIFIED") emptyList() else mismatchFields

    fun toJson(): JSONObject = JSONObject().apply {
        put("type", type)
        put("title", title)
        put("status", status)
        put("note", note ?: JSONObject.NULL)
        put("maskedNumber", maskedNumber ?: JSONObject.NULL)
        put("details", JSONObject(details))
        put("submittedAt", submittedAt ?: JSONObject.NULL)
        put("verifiedAt", verifiedAt ?: JSONObject.NULL)
        put("media", JSONArray(media))
        put("requiresBack", requiresBack)
        put("uploadOnly", uploadOnly)
        put("liveCapture", liveCapture)
        put("aadhaarNumber", aadhaarNumber ?: JSONObject.NULL)
        put("panNumber", panNumber ?: JSONObject.NULL)
        put("qrDetails", JSONObject(qrDetails))
        put("qrPhotoUrl", qrPhotoUrl ?: JSONObject.NULL)
        put("requiresManualReview", requiresManualReview)
        put("pendingReason", pendingReason ?: JSONObject.NULL)
        put("required", required)
        put("requirementGroup", requirementGroup ?: JSONObject.NULL)
        put("mismatchFields", JSONArray(mismatchFields))
    }

    companion object {
        fun from(json: JSONObject): MyDocument {
            val fields = json.optJSONObject("details")
            val details = fields?.keys()?.asSequence()?.mapNotNull { key ->
                fields.optionalText(key)?.let { key to it }
            }?.toMap() ?: emptyMap()
            val qrFields = json.optJSONObject("qrDetails")
            val qrDetails = qrFields?.keys()?.asSequence()?.mapNotNull { key ->
                qrFields.optionalText(key)?.let { key to it }
            }?.toMap() ?: emptyMap()
            val mediaArray = json.optJSONArray("media") ?: JSONArray()
            val mismatchArray = json.optJSONArray("mismatchFields") ?: JSONArray()
            return MyDocument(json.getString("type"), json.getString("title"), json.getString("status"),
                json.optionalText("note"), json.optionalText("maskedNumber"), details,
                json.optionalText("submittedAt"), json.optionalText("verifiedAt"),
                (0 until mediaArray.length()).map { mediaArray.getString(it) },
                json.optBoolean("requiresBack"), json.optBoolean("uploadOnly"), json.optBoolean("liveCapture"),
                json.optionalText("aadhaarNumber"), json.optionalText("panNumber"),
                qrDetails, json.optionalText("qrPhotoUrl"),
                json.optBoolean("requiresManualReview"), json.optionalText("pendingReason"),
                json.optBoolean("required"), json.optionalText("requirementGroup"),
                (0 until mismatchArray.length()).map { mismatchArray.getString(it) })
        }
    }
}

class MyDocumentsApi(private val context: Context) {
    private val compressedImageLimit = 8L * 1024 * 1024
    // Match the backend receive ceiling; oversized photos are also compressed server-side.
    private val selectedImageLimit = 30L * 1024 * 1024

    private fun connection(path: String, method: String = "GET"): HttpURLConnection {
        val token = SessionManager.getAppToken(context)
        if (token.isBlank()) throw IllegalStateException("Please sign in again to access your documents.")
        return try {
            (URL("${ApiConfig.BASE_URL}/api/my-documents$path").openConnection() as HttpURLConnection).apply {
                requestMethod = method
                connectTimeout = 15_000
                // Verification can run several OCR passes; keep the socket open
                // while the server works instead of giving up and retrying.
                readTimeout = 120_000
                setRequestProperty("Authorization", "Bearer $token")
                setRequestProperty("Accept", "application/json")
            }
        } catch (error: IOException) {
            throw IllegalStateException("Could not reach the server. Check your connection and try again.")
        }
    }

    private fun response(conn: HttpURLConnection): String {
        try {
            val code = conn.responseCode
            val body = (if (code in 200..299) conn.inputStream else conn.errorStream)
                ?.bufferedReader()?.use { it.readText() }.orEmpty()
            if (code !in 200..299) {
                val message = runCatching {
                    JSONObject(body).let { it.optionalText("message") ?: it.optionalText("detail") }
                }.getOrNull() ?: when {
                    code == 401 || code == 403 -> "Your session expired. Please sign in again."
                    code in 500..599 -> "The server could not complete the request. Please try again."
                    else -> "Request failed ($code). Please try again."
                }
                throw IllegalStateException(message)
            }
            if (body.isBlank()) {
                throw IllegalStateException("The server returned an empty response. Please try again.")
            }
            if (body.trimStart().startsWith("{")) {
                val json = runCatching { JSONObject(body) }.getOrNull()
                if (json?.optBoolean("success", true) == false) {
                    throw IllegalStateException(
                        json.optionalText("error") ?: json.optionalText("message")
                            ?: "The document request could not be completed."
                    )
                }
            }
            return body
        } catch (error: SocketTimeoutException) {
            throw IllegalStateException("The server took too long to respond. Please try again.")
        } catch (error: IOException) {
            throw IllegalStateException("Could not reach the server. Check your connection and try again.")
        }
    }

    suspend fun list(): List<MyDocument> = withContext(Dispatchers.IO) {
        val conn = connection("")
        try {
            val array = JSONArray(response(conn))
            (0 until array.length()).map { MyDocument.from(array.getJSONObject(it)) }
        } catch (error: JSONException) {
            throw IllegalStateException("The server returned an unexpected response. Please try again.")
        } finally { conn.disconnect() }
    }

    suspend fun detail(type: String): MyDocument = withContext(Dispatchers.IO) {
        val conn = connection("/$type")
        try {
            MyDocument.from(JSONObject(response(conn)))
        } catch (error: JSONException) {
            throw IllegalStateException("The server returned an unexpected response. Please try again.")
        } finally { conn.disconnect() }
    }

    suspend fun revealAadhaarNumber(): String = withContext(Dispatchers.IO) {
        val conn = connection("/AADHAAR/number")
        try {
            JSONObject(response(conn)).optionalText("aadhaarNumber")
                ?.takeIf { it.length == 12 && it.all(Char::isDigit) }
                ?: throw IllegalStateException("The verified Aadhaar number is unavailable.")
        } finally { conn.disconnect() }
    }

    suspend fun revealPanNumber(): String = withContext(Dispatchers.IO) {
        val conn = connection("/PAN/number")
        try {
            JSONObject(response(conn)).optionalText("panNumber")
                ?.takeIf { it.matches(Regex("[A-Z]{5}[0-9]{4}[A-Z]")) }
                ?: throw IllegalStateException("The verified PAN number is unavailable.")
        } finally { conn.disconnect() }
    }

    suspend fun revealBarEnrollmentNumber(): String = withContext(Dispatchers.IO) {
        val conn = connection("/BAR_COUNCIL_ID/number")
        try {
            JSONObject(response(conn)).optionalText("enrollmentNumber")
                ?.takeIf { it.length >= 6 }
                ?: throw IllegalStateException("The enrollment number is unavailable.")
        } finally { conn.disconnect() }
    }

    suspend fun scanBarIdCode(codeText: String): MyDocument = withContext(Dispatchers.IO) {
        val conn = connection("/BAR_COUNCIL_ID/code", "POST")
        try {
            conn.doOutput = true
            conn.setRequestProperty("Content-Type", "application/json; charset=utf-8")
            conn.outputStream.bufferedWriter(Charsets.UTF_8).use { writer ->
                writer.write(JSONObject().put("codeText", codeText).toString())
            }
            MyDocument.from(JSONObject(response(conn)))
        } catch (error: IOException) {
            throw IllegalStateException("Could not check the card code. Check your connection and try again.")
        } catch (error: JSONException) {
            throw IllegalStateException("The server returned an unexpected response. Please try again.")
        } finally {
            conn.disconnect()
        }
    }

    suspend fun scanPanQrText(qrText: String): MyDocument = withContext(Dispatchers.IO) {
        val conn = connection("/PAN/qr-text", "POST")
        try {
            conn.doOutput = true
            conn.setRequestProperty("Content-Type", "application/json; charset=utf-8")
            conn.outputStream.bufferedWriter(Charsets.UTF_8).use { writer ->
                writer.write(JSONObject().put("qrText", qrText).toString())
            }
            MyDocument.from(JSONObject(response(conn)))
        } catch (error: IOException) {
            throw IllegalStateException("Could not verify the PAN QR. Check your connection and try again.")
        } catch (error: JSONException) {
            throw IllegalStateException("The server returned an unexpected response. Please try again.")
        } finally {
            conn.disconnect()
        }
    }

    suspend fun submitPanImage(image: Uri): MyDocument = submitImage("/PAN", "pan.jpg", image)

    suspend fun submitAadhaarImage(image: Uri): MyDocument = submitImage("/AADHAAR", "aadhaar.jpg", image)

    /**
     * Submits a single QR-side image. The backend stores it (replacing any previous
     * submission), decodes the signed QR, and routes an unreadable QR to re-upload.
     */
    private suspend fun submitImage(path: String, filename: String, image: Uri): MyDocument =
        withContext(Dispatchers.IO) {
        val file = compressImage(image)
        val boundary = "askvocate-${UUID.randomUUID()}"
        val conn = try {
            connection(path, "POST").apply {
                doOutput = true
                setRequestProperty("Content-Type", "multipart/form-data; boundary=$boundary")
                setChunkedStreamingMode(64 * 1024)
            }
        } catch (error: Exception) {
            file.delete()
            throw error
        }
        try {
            conn.outputStream.buffered().use { out ->
                out.write(("--$boundary\r\nContent-Disposition: form-data; name=\"front\"; " +
                    "filename=\"$filename\"\r\nContent-Type: image/jpeg\r\n\r\n").toByteArray())
                file.inputStream().use { input -> input.copyTo(out) }
                out.write("\r\n--$boundary--\r\n".toByteArray())
            }
            MyDocument.from(JSONObject(response(conn)))
        } catch (error: IOException) {
            throw IllegalStateException("Could not upload the QR photo. Check your connection and try again.")
        } catch (error: JSONException) {
            throw IllegalStateException("The server returned an unexpected response. Please try again.")
        } finally {
            conn.disconnect()
            file.delete()
        }
    }

    suspend fun media(type: String, side: String): ByteArray = withContext(Dispatchers.IO) {
        val conn = connection("/$type/media/$side")
        try {
            // This endpoint returns image bytes; requesting application/json causes Spring MVC
            // to reject the request with 406 before the controller can serve the image.
            conn.setRequestProperty("Accept", "image/*")
            val body = (if (conn.responseCode in 200..299) conn.inputStream else conn.errorStream)
                ?.use { it.readBytes() } ?: byteArrayOf()
            val contentType = conn.contentType.orEmpty()
            if (conn.responseCode !in 200..299 || !contentType.startsWith("image/")) {
                val message = runCatching {
                    JSONObject(body.toString(Charsets.UTF_8)).let {
                        it.optionalText("error") ?: it.optionalText("message") ?: it.optionalText("detail")
                    }
                }.getOrNull() ?: "Could not open this image. Please try again."
                throw IllegalStateException(message)
            }
            body
        } catch (error: IOException) {
            throw IllegalStateException("Could not load the document image. Check your connection and try again.")
        } finally { conn.disconnect() }
    }

    /**
     * Uploads a document, then polls the background job until it finishes.
     * The server returns a job id immediately, so a long OCR run no longer holds
     * the request open and a retry of the same image is de-duplicated.
     */
    suspend fun upload(type: String, front: Uri, back: Uri?): MyDocument = withContext(Dispatchers.IO) {
        val frontFile = compressImage(front)
        val backFile = try { back?.let(::compressImage) } catch (error: Exception) {
            frontFile.delete()
            throw error
        }
        try {
            val jobId = submitAsync(type, frontFile, backFile)
            awaitJob(jobId)
            detail(type)
        } finally {
            frontFile.delete()
            backFile?.delete()
        }
    }

    private fun submitAsync(type: String, front: File, back: File?): String {
        val boundary = "askvocate-${UUID.randomUUID()}"
        val conn = try {
            connection("/$type/async", "POST").apply {
                doOutput = true
                setRequestProperty("Content-Type", "multipart/form-data; boundary=$boundary")
                setChunkedStreamingMode(64 * 1024)
            }
        } catch (error: Exception) {
            throw error
        }
        try {
            conn.outputStream.buffered().use { out ->
                fun part(name: String, file: File) {
                    out.write("--$boundary\r\nContent-Disposition: form-data; name=\"$name\"; filename=\"$name.jpg\"\r\nContent-Type: image/jpeg\r\n\r\n".toByteArray())
                    file.inputStream().use { input -> input.copyTo(out) }
                    out.write("\r\n".toByteArray())
                }
                part("front", front)
                if (back != null) part("back", back)
                out.write("--$boundary--\r\n".toByteArray())
            }
            val json = JSONObject(response(conn))
            val jobId = json.optionalText("jobId")
            if (jobId.isNullOrBlank()) {
                throw IllegalStateException("The server did not start document verification. Please try again.")
            }
            return jobId
        } catch (error: IOException) {
            throw IllegalStateException("Could not upload the document. Check your connection and try again.")
        } catch (error: JSONException) {
            throw IllegalStateException("The server returned an unexpected response. Please try again.")
        } finally {
            conn.disconnect()
        }
    }

    private suspend fun awaitJob(jobId: String) {
        val deadline = System.currentTimeMillis() + 180_000
        while (System.currentTimeMillis() < deadline) {
            val conn = connection("/jobs/$jobId")
            val json = try {
                JSONObject(response(conn))
            } catch (error: JSONException) {
                throw IllegalStateException("The server returned an unexpected response. Please try again.")
            } finally {
                conn.disconnect()
            }
            when (json.optString("status")) {
                "DONE" -> return
                "FAILED" -> throw IllegalStateException(
                    json.optionalText("error")
                        ?: "Document verification could not be completed. Please try again."
                )
            }
            delay(1_500)
        }
        throw IllegalStateException(
            "Verification is still processing. Please check back in a moment."
        )
    }

    /** Normalize camera and gallery images into OCR-friendly JPEGs under 8 MiB each. */
    private fun compressImage(uri: Uri): File {
        val resolver = context.contentResolver
        val source = File.createTempFile("askvocate_source_", ".img", context.cacheDir)
        var keepSourceForUpload = false
        try {
            val input = resolver.openInputStream(uri)
                ?: throw IllegalStateException("Cannot open the selected image. Please choose it again.")
            input.use { stream ->
                source.outputStream().use { output ->
                    val buffer = ByteArray(64 * 1024)
                    var total = 0L
                    while (true) {
                        val count = stream.read(buffer)
                        if (count < 0) break
                        total += count
                        if (total > selectedImageLimit) {
                            throw IllegalStateException("This image is over 30 MB. Choose a smaller JPG, PNG or WebP photo.")
                        }
                        output.write(buffer, 0, count)
                    }
                }
            }
            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            source.inputStream().use { BitmapFactory.decodeStream(it, null, bounds) }
            if (bounds.outWidth <= 0 || bounds.outHeight <= 0 ||
                bounds.outMimeType !in setOf("image/jpeg", "image/png", "image/webp")) {
                throw IllegalStateException("Choose a JPG, PNG or WebP image up to 30 MB.")
            }
            val maxDimension = maxOf(bounds.outWidth, bounds.outHeight)
            var sample = 1
            while (maxDimension / sample > 3600) sample *= 2
            val options = BitmapFactory.Options().apply {
                inSampleSize = sample
                inPreferredConfig = Bitmap.Config.ARGB_8888
            }
            var bitmap = source.inputStream().use { BitmapFactory.decodeStream(it, null, options) }
                ?: throw IllegalStateException("Could not decode this image. Choose another JPG, PNG or WebP photo.")
            try {
                val rotation = runCatching {
                    source.inputStream().use { stream ->
                        when (ExifInterface(stream).getAttributeInt(ExifInterface.TAG_ORIENTATION,
                            ExifInterface.ORIENTATION_NORMAL)) {
                            ExifInterface.ORIENTATION_ROTATE_90 -> 90
                            ExifInterface.ORIENTATION_ROTATE_180 -> 180
                            ExifInterface.ORIENTATION_ROTATE_270 -> 270
                            else -> 0
                        }
                    }
                }.getOrDefault(0)
                if (rotation != 0) {
                    val matrix = Matrix().apply { postRotate(rotation.toFloat()) }
                    val rotated = Bitmap.createBitmap(bitmap, 0, 0, bitmap.width, bitmap.height, matrix, true)
                    if (rotated !== bitmap) bitmap.recycle()
                    bitmap = rotated
                }
                val target = File.createTempFile("askvocate_doc_", ".jpg", context.cacheDir)
                try {
                    while (true) {
                        for (quality in listOf(90, 85, 80, 75, 70)) {
                            FileOutputStream(target, false).use { stream ->
                                if (!bitmap.compress(Bitmap.CompressFormat.JPEG, quality, stream)) {
                                    throw IllegalStateException("Could not compress this image.")
                                }
                            }
                            if (target.length() <= compressedImageLimit) return target
                        }
                        if (maxOf(bitmap.width, bitmap.height) <= 1400) break
                        val scaled = Bitmap.createScaledBitmap(bitmap,
                            (bitmap.width * .82f).toInt().coerceAtLeast(1),
                            (bitmap.height * .82f).toInt().coerceAtLeast(1), true)
                        if (scaled !== bitmap) bitmap.recycle()
                        bitmap = scaled
                    }
                    // Let the backend perform the final compression if the device cannot get it
                    // below the client-side target without further degrading the document.
                    target.delete()
                    keepSourceForUpload = true
                    return source
                } catch (error: Exception) {
                    target.delete()
                    throw error
                }
            } finally {
                if (!bitmap.isRecycled) bitmap.recycle()
            }
        } finally {
            if (!keepSourceForUpload) source.delete()
        }
    }
}
