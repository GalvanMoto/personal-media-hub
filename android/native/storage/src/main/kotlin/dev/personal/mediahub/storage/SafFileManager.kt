package dev.personal.mediahub.storage

import android.app.Activity
import android.app.RecoverableSecurityException
import android.content.ClipData
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.DocumentsContract
import android.provider.MediaStore
import androidx.documentfile.provider.DocumentFile

data class SafFolderInfo(
    val uri: String,
    val displayName: String,
    val canWrite: Boolean,
    val persistedAtMs: Long,
)

data class SafEntryInfo(
    val uri: String,
    val name: String,
    val mimeType: String,
    val isDirectory: Boolean,
    val sizeBytes: Long,
    val lastModifiedMs: Long,
)

/**
 * Real Android Storage Access Framework, MediaStore delete approval,
 * Open With, and Android Sharesheet (content:// URIs only) handler.
 */
class SafFileManager(private val context: Context) {
    private var activeActivity: Activity? = null
    private var pendingSafPick: ((SafFolderInfo?) -> Unit)? = null
    private var pendingDeleteCallback: ((Boolean) -> Unit)? = null

    companion object {
        const val REQUEST_CODE_OPEN_TREE = 4201
        const val REQUEST_CODE_DELETE_MEDIA = 4202
    }

    fun attachActivity(activity: Activity?) {
        activeActivity = activity
    }

    fun openWithSystem(contentUriString: String, mimeType: String): Boolean {
        val uri = runCatching { Uri.parse(contentUriString) }.getOrNull() ?: return false
        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, mimeType.ifBlank { "*/*" })
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        return runCatching {
            val chooser = Intent.createChooser(intent, "Open with").apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            context.startActivity(chooser)
            true
        }.getOrDefault(false)
    }

    fun shareContentUris(uris: List<String>, mimeType: String, title: String?): Boolean {
        if (uris.isEmpty()) return false
        val parsed = uris.mapNotNull { runCatching { Uri.parse(it) }.getOrNull() }
        if (parsed.isEmpty()) return false

        val intent = if (parsed.size == 1) {
            Intent(Intent.ACTION_SEND).apply {
                type = mimeType.ifBlank { "*/*" }
                putExtra(Intent.EXTRA_STREAM, parsed.first())
                clipData = ClipData.newUri(context.contentResolver, title ?: "Media", parsed.first())
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
        } else {
            val clip = ClipData.newUri(context.contentResolver, title ?: "Media", parsed.first())
            parsed.drop(1).forEach { clip.addItem(ClipData.Item(it)) }
            Intent(Intent.ACTION_SEND_MULTIPLE).apply {
                type = mimeType.ifBlank { "*/*" }
                putParcelableArrayListExtra(Intent.EXTRA_STREAM, ArrayList(parsed))
                clipData = clip
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
        }

        return runCatching {
            val chooser = Intent.createChooser(intent, title ?: "Share").apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            context.startActivity(chooser)
            true
        }.getOrDefault(false)
    }

    fun pickSafFolder(callback: (SafFolderInfo?) -> Unit) {
        val activity = activeActivity
        if (activity == null) {
            callback(null)
            return
        }
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
            addFlags(
                Intent.FLAG_GRANT_READ_URI_PERMISSION or
                    Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                    Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION or
                    Intent.FLAG_GRANT_PREFIX_URI_PERMISSION,
            )
        }
        pendingSafPick = callback
        runCatching {
            @Suppress("DEPRECATION")
            activity.startActivityForResult(intent, REQUEST_CODE_OPEN_TREE)
        }.onFailure {
            pendingSafPick = null
            callback(null)
        }
    }

    fun getGrantedSafFolders(): List<SafFolderInfo> {
        return context.contentResolver.persistedUriPermissions
            .filter { it.isReadPermission }
            .map { perm ->
                val doc = DocumentFile.fromTreeUri(context, perm.uri)
                SafFolderInfo(
                    uri = perm.uri.toString(),
                    displayName = doc?.name ?: perm.uri.lastPathSegment ?: "Folder",
                    canWrite = perm.isWritePermission,
                    persistedAtMs = perm.persistedTime,
                )
            }
    }

    fun revokeSafFolder(treeUriString: String) {
        val uri = runCatching { Uri.parse(treeUriString) }.getOrNull() ?: return
        runCatching {
            context.contentResolver.releasePersistableUriPermission(
                uri,
                Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION,
            )
        }
    }

    fun listSafDirectory(treeUriString: String, parentDocumentUriString: String?): List<SafEntryInfo> {
        val treeUri = runCatching { Uri.parse(treeUriString) }.getOrNull() ?: return emptyList()
        val effectiveParentUri = if (parentDocumentUriString != null) {
            Uri.parse(parentDocumentUriString)
        } else {
            DocumentsContract.buildDocumentUriUsingTree(
                treeUri,
                DocumentsContract.getTreeDocumentId(treeUri),
            )
        }
        val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(
            treeUri,
            DocumentsContract.getDocumentId(effectiveParentUri),
        )
        val projection = arrayOf(
            DocumentsContract.Document.COLUMN_DOCUMENT_ID,
            DocumentsContract.Document.COLUMN_DISPLAY_NAME,
            DocumentsContract.Document.COLUMN_MIME_TYPE,
            DocumentsContract.Document.COLUMN_SIZE,
            DocumentsContract.Document.COLUMN_LAST_MODIFIED,
        )
        val out = ArrayList<SafEntryInfo>()
        runCatching {
            context.contentResolver.query(childrenUri, projection, null, null, null)?.use { c ->
                val idIdx = c.getColumnIndexOrThrow(DocumentsContract.Document.COLUMN_DOCUMENT_ID)
                val nameIdx = c.getColumnIndex(DocumentsContract.Document.COLUMN_DISPLAY_NAME)
                val mimeIdx = c.getColumnIndex(DocumentsContract.Document.COLUMN_MIME_TYPE)
                val sizeIdx = c.getColumnIndex(DocumentsContract.Document.COLUMN_SIZE)
                val modIdx = c.getColumnIndex(DocumentsContract.Document.COLUMN_LAST_MODIFIED)
                while (c.moveToNext()) {
                    val docId = c.getString(idIdx)
                    val docUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, docId)
                    val mime = if (mimeIdx >= 0 && !c.isNull(mimeIdx)) c.getString(mimeIdx) else "*/*"
                    out.add(
                        SafEntryInfo(
                            uri = docUri.toString(),
                            name = if (nameIdx >= 0 && !c.isNull(nameIdx)) c.getString(nameIdx) else docId,
                            mimeType = mime,
                            isDirectory = mime == DocumentsContract.Document.MIME_TYPE_DIR,
                            sizeBytes = if (sizeIdx >= 0 && !c.isNull(sizeIdx)) c.getLong(sizeIdx) else 0L,
                            lastModifiedMs = if (modIdx >= 0 && !c.isNull(modIdx)) c.getLong(modIdx) else 0L,
                        ),
                    )
                }
            }
        }
        return out.sortedWith(compareByDescending<SafEntryInfo> { it.isDirectory }.thenBy { it.name.lowercase() })
    }

    fun deleteMediaUris(contentUris: List<String>, callback: (Boolean) -> Unit) {
        val uris = contentUris.mapNotNull { runCatching { Uri.parse(it) }.getOrNull() }
        if (uris.isEmpty()) {
            callback(false)
            return
        }
        val activity = activeActivity
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R && activity != null) {
            runCatching {
                val pendingIntent = MediaStore.createDeleteRequest(context.contentResolver, uris)
                pendingDeleteCallback = callback
                activity.startIntentSenderForResult(
                    pendingIntent.intentSender,
                    REQUEST_CODE_DELETE_MEDIA,
                    null,
                    0,
                    0,
                    0,
                )
            }.onFailure {
                pendingDeleteCallback = null
                callback(false)
            }
            return
        }

        val deleted = runCatching {
            uris.all { context.contentResolver.delete(it, null, null) > 0 }
        }.getOrElse { error ->
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q && error is RecoverableSecurityException && activity != null) {
                pendingDeleteCallback = callback
                runCatching {
                    activity.startIntentSenderForResult(
                        error.userAction.actionIntent.intentSender,
                        REQUEST_CODE_DELETE_MEDIA,
                        null,
                        0,
                        0,
                        0,
                    )
                }.onFailure {
                    pendingDeleteCallback = null
                    callback(false)
                }
                return
            }
            false
        }
        callback(deleted)
    }

    fun deleteSafDocument(documentUriString: String): Boolean {
        val uri = runCatching { Uri.parse(documentUriString) }.getOrNull() ?: return false
        return runCatching { DocumentsContract.deleteDocument(context.contentResolver, uri) }.getOrDefault(false)
    }

    fun renameSafDocument(documentUriString: String, newName: String): String? {
        val uri = runCatching { Uri.parse(documentUriString) }.getOrNull() ?: return null
        return runCatching {
            DocumentsContract.renameDocument(context.contentResolver, uri, newName)?.toString()
        }.getOrNull()
    }

    private fun resolveParentDocumentUri(uriString: String): Uri? {
        val uri = runCatching { Uri.parse(uriString) }.getOrNull() ?: return null
        val docId = runCatching { DocumentsContract.getDocumentId(uri) }.getOrNull()
        if (docId != null) return uri
        return runCatching {
            DocumentsContract.buildDocumentUriUsingTree(
                uri,
                DocumentsContract.getTreeDocumentId(uri),
            )
        }.getOrNull()
    }

    fun createSafFolder(parentDocumentUriString: String, name: String): String? {
        val parentUri = resolveParentDocumentUri(parentDocumentUriString) ?: return null
        return runCatching {
            DocumentsContract.createDocument(
                context.contentResolver,
                parentUri,
                DocumentsContract.Document.MIME_TYPE_DIR,
                name,
            )?.toString()
        }.getOrNull()
    }

    fun copySafDocument(
        sourceUriString: String,
        destinationFolderUriString: String,
        displayName: String,
        mimeType: String,
    ): String? {
        val src = runCatching { Uri.parse(sourceUriString) }.getOrNull() ?: return null
        val destFolder = resolveParentDocumentUri(destinationFolderUriString) ?: return null
        var createdDoc: Uri? = null
        return runCatching {
            val destDoc = DocumentsContract.createDocument(
                context.contentResolver,
                destFolder,
                mimeType.ifBlank { "application/octet-stream" },
                displayName,
            ) ?: return null
            createdDoc = destDoc
            context.contentResolver.openInputStream(src)?.use { input ->
                context.contentResolver.openOutputStream(destDoc)?.use { output ->
                    input.copyTo(output)
                } ?: throw IllegalStateException("Unable to open destination output stream.")
            } ?: throw IllegalStateException("Unable to open source input stream.")
            destDoc.toString()
        }.getOrElse {
            createdDoc?.let { uri ->
                runCatching { DocumentsContract.deleteDocument(context.contentResolver, uri) }
            }
            null
        }
    }

    fun moveSafDocument(
        sourceUriString: String,
        destinationFolderUriString: String,
        displayName: String,
        mimeType: String,
    ): String? {
        val copied = copySafDocument(sourceUriString, destinationFolderUriString, displayName, mimeType)
            ?: return null
        val deleted = deleteSafDocument(sourceUriString)
        if (!deleted) {
            // Keep original intact and clean up incomplete duplicate so move never lies.
            deleteSafDocument(copied)
            return null
        }
        return copied
    }

    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        when (requestCode) {
            REQUEST_CODE_OPEN_TREE -> {
                val callback = pendingSafPick
                pendingSafPick = null
                if (resultCode != Activity.RESULT_OK || data?.data == null) {
                    callback?.invoke(null)
                    return
                }
                val treeUri = data.data!!
                val flags = data.flags and (
                    Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION
                    )
                runCatching {
                    context.contentResolver.takePersistableUriPermission(treeUri, flags)
                }
                val doc = DocumentFile.fromTreeUri(context, treeUri)
                callback?.invoke(
                    SafFolderInfo(
                        uri = treeUri.toString(),
                        displayName = doc?.name ?: treeUri.lastPathSegment ?: "Folder",
                        canWrite = (flags and Intent.FLAG_GRANT_WRITE_URI_PERMISSION) != 0,
                        persistedAtMs = System.currentTimeMillis(),
                    ),
                )
            }
            REQUEST_CODE_DELETE_MEDIA -> {
                val callback = pendingDeleteCallback
                pendingDeleteCallback = null
                callback?.invoke(resultCode == Activity.RESULT_OK)
            }
        }
    }
}
