package com.novellie.novellie

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.DocumentsContract
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.FileNotFoundException
import java.nio.charset.StandardCharsets
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL_NAME = "com.novellie.novellie/project_saf"
        private const val REQ_PICK_DIRECTORY = 49102
    }

    private val ioExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())
    private var pendingPickResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_NAME)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "pickDirectory" -> launchDirectoryPicker(result)
                    "hasAccess" -> runOnIo(result) {
                        val treeUri = requireTreeUri(call)
                        checkTreeAccess(treeUri)
                    }
                    "subdirectoryExists" -> runOnIo(result) {
                        val treeUri = requireTreeUri(call)
                        val name = call.argument<String>("name")
                            ?: throw IllegalArgumentException("Missing directory name")
                        findChild(treeUri, getRootDocId(treeUri), name)?.isDirectory == true
                    }
                    "ensureSubdirectory" -> runOnIo(result) {
                        val treeUri = requireTreeUri(call)
                        val name = call.argument<String>("name")
                            ?: throw IllegalArgumentException("Missing directory name")
                        ensureDirectory(treeUri, getRootDocId(treeUri), name)
                        name
                    }
                    "renameSubdirectory" -> runOnIo(result) {
                        val treeUri = requireTreeUri(call)
                        val oldName = call.argument<String>("oldName") ?: return@runOnIo false
                        val newName = call.argument<String>("newName") ?: return@runOnIo false
                        val existing = findChild(treeUri, getRootDocId(treeUri), oldName)
                            ?: return@runOnIo false
                        val collision = findChild(treeUri, getRootDocId(treeUri), newName)
                        if (collision != null) return@runOnIo false
                        val docUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, existing.docId)
                        DocumentsContract.renameDocument(contentResolver, docUri, newName) != null
                    }
                    "writeStringFile" -> runOnIo(result) {
                        val treeUri = requireTreeUri(call)
                        val segments = requireSegments(call)
                        val content = call.argument<String>("content") ?: ""
                        writeBytesAtPath(
                            treeUri,
                            segments,
                            content.toByteArray(StandardCharsets.UTF_8),
                            "application/json",
                        )
                        null
                    }
                    "writeBytesFile" -> runOnIo(result) {
                        val treeUri = requireTreeUri(call)
                        val segments = requireSegments(call)
                        val bytes = call.argument<ByteArray>("bytes") ?: ByteArray(0)
                        val mime = call.argument<String>("mimeType") ?: "application/octet-stream"
                        writeBytesAtPath(treeUri, segments, bytes, mime)
                        null
                    }
                    "readStringFile" -> runOnIo(result) {
                        val treeUri = requireTreeUri(call)
                        val segments = requireSegments(call)
                        val bytes = readBytesAtPath(treeUri, segments) ?: return@runOnIo null
                        String(bytes, StandardCharsets.UTF_8)
                    }
                    "readBytesFile" -> runOnIo(result) {
                        val treeUri = requireTreeUri(call)
                        val segments = requireSegments(call)
                        readBytesAtPath(treeUri, segments)
                    }
                    "listFileNames" -> runOnIo(result) {
                        val treeUri = requireTreeUri(call)
                        val segments = call.argument<List<String>>("segments") ?: emptyList()
                        listFilesAtPath(treeUri, segments)
                    }
                    "deleteFile" -> runOnIo(result) {
                        val treeUri = requireTreeUri(call)
                        val segments = requireSegments(call)
                        deleteFileAtPath(treeUri, segments)
                        null
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun launchDirectoryPicker(result: MethodChannel.Result) {
        if (pendingPickResult != null) {
            result.error("BUSY", "Another folder picker is already open.", null)
            return
        }
        pendingPickResult = result
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
            addFlags(
                Intent.FLAG_GRANT_READ_URI_PERMISSION or
                    Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                    Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION or
                    Intent.FLAG_GRANT_PREFIX_URI_PERMISSION,
            )
        }
        @Suppress("DEPRECATION")
        startActivityForResult(intent, REQ_PICK_DIRECTORY)
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == REQ_PICK_DIRECTORY) {
            val callback = pendingPickResult
            pendingPickResult = null
            if (callback == null) return

            if (resultCode != Activity.RESULT_OK || data?.data == null) {
                callback.success(null)
                return
            }

            val treeUri = data.data!!
            try {
                val flags = data.flags and
                    (Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION)
                val persistFlags = if (flags != 0) {
                    flags
                } else {
                    Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION
                }
                contentResolver.takePersistableUriPermission(treeUri, persistFlags)
                callback.success(
                    mapOf(
                        "uri" to treeUri.toString(),
                        "displayName" to formatDisplayName(treeUri),
                    ),
                )
            } catch (e: SecurityException) {
                callback.error("PERMISSION_DENIED", e.message, null)
            }
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    private fun runOnIo(result: MethodChannel.Result, block: () -> Any?) {
        ioExecutor.execute {
            try {
                val value = block()
                mainHandler.post { result.success(value) }
            } catch (e: SecurityException) {
                mainHandler.post {
                    result.error(
                        "PERMISSION_DENIED",
                        "Storage permission was revoked. Re-select the folder in Settings.",
                        null,
                    )
                }
            } catch (e: FileNotFoundException) {
                mainHandler.post {
                    result.error(
                        "NOT_FOUND",
                        "Folder or file could not be found.",
                        null,
                    )
                }
            } catch (e: Exception) {
                mainHandler.post {
                    result.error("IO_ERROR", e.message ?: "Storage operation failed.", null)
                }
            }
        }
    }

    private fun requireTreeUri(call: MethodCall): Uri {
        val raw = call.argument<String>("treeUri")
            ?: throw IllegalArgumentException("Missing treeUri")
        return Uri.parse(raw)
    }

    private fun requireSegments(call: MethodCall): List<String> {
        val list = call.argument<List<String>>("segments")
        if (list == null || list.isEmpty()) {
            throw IllegalArgumentException("Missing path segments")
        }
        return list
    }

    private fun getRootDocId(treeUri: Uri): String {
        return DocumentsContract.getTreeDocumentId(treeUri)
    }

    private fun checkTreeAccess(treeUri: Uri): Boolean {
        return try {
            val rootUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, getRootDocId(treeUri))
            contentResolver.query(
                rootUri,
                arrayOf(DocumentsContract.Document.COLUMN_DOCUMENT_ID),
                null,
                null,
                null,
            )?.use { cursor -> cursor.moveToFirst() } ?: false
        } catch (_: Exception) {
            false
        }
    }

    private data class ChildEntry(val docId: String, val name: String, val isDirectory: Boolean)

    private fun listChildren(treeUri: Uri, parentDocId: String): List<ChildEntry> {
        val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(treeUri, parentDocId)
        val projection = arrayOf(
            DocumentsContract.Document.COLUMN_DOCUMENT_ID,
            DocumentsContract.Document.COLUMN_DISPLAY_NAME,
            DocumentsContract.Document.COLUMN_MIME_TYPE,
        )
        val entries = mutableListOf<ChildEntry>()
        contentResolver.query(childrenUri, projection, null, null, null)?.use { cursor ->
            val idIdx = cursor.getColumnIndex(DocumentsContract.Document.COLUMN_DOCUMENT_ID)
            val nameIdx = cursor.getColumnIndex(DocumentsContract.Document.COLUMN_DISPLAY_NAME)
            val mimeIdx = cursor.getColumnIndex(DocumentsContract.Document.COLUMN_MIME_TYPE)
            while (cursor.moveToNext()) {
                val id = if (idIdx >= 0) cursor.getString(idIdx) else null
                val name = if (nameIdx >= 0) cursor.getString(nameIdx) else null
                val mime = if (mimeIdx >= 0) cursor.getString(mimeIdx) else null
                if (id != null && name != null) {
                    entries.add(
                        ChildEntry(
                            docId = id,
                            name = name,
                            isDirectory = mime == DocumentsContract.Document.MIME_TYPE_DIR,
                        ),
                    )
                }
            }
        }
        return entries
    }

    private fun findChild(treeUri: Uri, parentDocId: String, name: String): ChildEntry? {
        return listChildren(treeUri, parentDocId).firstOrNull { it.name == name }
    }

    private fun ensureDirectory(treeUri: Uri, parentDocId: String, name: String): String {
        val existing = findChild(treeUri, parentDocId, name)
        if (existing != null && existing.isDirectory) {
            return existing.docId
        }
        val parentUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, parentDocId)
        val createdUri = DocumentsContract.createDocument(
            contentResolver,
            parentUri,
            DocumentsContract.Document.MIME_TYPE_DIR,
            name,
        ) ?: throw IllegalStateException("Could not create folder $name")
        return DocumentsContract.getDocumentId(createdUri)
    }

    private fun writeBytesAtPath(
        treeUri: Uri,
        segments: List<String>,
        bytes: ByteArray,
        mimeType: String,
    ) {
        var parentDocId = getRootDocId(treeUri)
        for (i in 0 until segments.size - 1) {
            parentDocId = ensureDirectory(treeUri, parentDocId, segments[i])
        }
        val fileName = segments.last()
        val existing = findChild(treeUri, parentDocId, fileName)
        val targetUri = if (existing != null && !existing.isDirectory) {
            DocumentsContract.buildDocumentUriUsingTree(treeUri, existing.docId)
        } else {
            val parentUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, parentDocId)
            DocumentsContract.createDocument(contentResolver, parentUri, mimeType, fileName)
                ?: throw IllegalStateException("Could not create file $fileName")
        }
        contentResolver.openOutputStream(targetUri, "wt")?.use { out ->
            out.write(bytes)
            out.flush()
        } ?: throw IllegalStateException("Could not open output stream for $fileName")
    }

    private fun readBytesAtPath(treeUri: Uri, segments: List<String>): ByteArray? {
        var currentDocId = getRootDocId(treeUri)
        for (i in 0 until segments.size - 1) {
            val dir = findChild(treeUri, currentDocId, segments[i]) ?: return null
            if (!dir.isDirectory) return null
            currentDocId = dir.docId
        }
        val file = findChild(treeUri, currentDocId, segments.last()) ?: return null
        if (file.isDirectory) return null
        val fileUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, file.docId)
        return contentResolver.openInputStream(fileUri)?.use { it.readBytes() }
    }

    private fun listFilesAtPath(treeUri: Uri, segments: List<String>): List<String> {
        var currentDocId = getRootDocId(treeUri)
        for (segment in segments) {
            val dir = findChild(treeUri, currentDocId, segment) ?: return emptyList()
            if (!dir.isDirectory) return emptyList()
            currentDocId = dir.docId
        }
        return listChildren(treeUri, currentDocId)
            .filter { !it.isDirectory }
            .map { it.name }
            .sorted()
    }

    private fun deleteFileAtPath(treeUri: Uri, segments: List<String>) {
        var currentDocId = getRootDocId(treeUri)
        for (i in 0 until segments.size - 1) {
            val dir = findChild(treeUri, currentDocId, segments[i]) ?: return
            if (!dir.isDirectory) return
            currentDocId = dir.docId
        }
        val file = findChild(treeUri, currentDocId, segments.last()) ?: return
        val fileUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, file.docId)
        DocumentsContract.deleteDocument(contentResolver, fileUri)
    }

    private fun formatDisplayName(treeUri: Uri): String {
        val docId = runCatching { DocumentsContract.getTreeDocumentId(treeUri) }.getOrNull()
        if (!docId.isNullOrEmpty()) {
            val colon = docId.indexOf(':')
            if (colon >= 0 && colon + 1 < docId.length) {
                return docId.substring(colon + 1)
            }
            return docId
        }
        return Uri.decode(treeUri.toString())
    }

    override fun onDestroy() {
        ioExecutor.shutdown()
        super.onDestroy()
    }
}
