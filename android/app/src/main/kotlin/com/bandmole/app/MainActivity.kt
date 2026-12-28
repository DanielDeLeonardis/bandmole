package com.bandmole.app

import android.content.Intent
import android.net.Uri
import android.provider.DocumentsContract
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.FileOutputStream
import java.util.ArrayDeque
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
	private val channelName = "bandmole/android_library"
	private val pickRootRequestCode = 4101
	private var pendingPickResult: MethodChannel.Result? = null
	private val ioExecutor: ExecutorService = Executors.newSingleThreadExecutor()

	override fun onDestroy() {
		ioExecutor.shutdown()
		super.onDestroy()
	}

	override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
		super.configureFlutterEngine(flutterEngine)
		MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
			.setMethodCallHandler { call, result ->
				when (call.method) {
					"pickRoot" -> {
						if (pendingPickResult != null) {
							result.error("BUSY", "Folder picker is already open", null)
							return@setMethodCallHandler
						}
						pendingPickResult = result
						@Suppress("DEPRECATION")
						startActivityForResult(
							Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
								addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION)
								addFlags(Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION)
								call.argument<String>("initialUri")
									?.takeIf { it.startsWith("content://") }
									?.let {
										putExtra("android.provider.extra.INITIAL_URI", Uri.parse(it))
									}
							},
							pickRootRequestCode,
						)
					}
					"scan" -> {
						val treeUri = call.argument<String>("treeUri")
						ioExecutor.execute { scan(treeUri, result) }
					}
					"read" -> {
						val uri = call.argument<String>("uri")
						ioExecutor.execute { read(uri, result) }
					}
					"writeSong" -> {
						val uri = call.argument<String>("uri")
						val treeUri = call.argument<String>("treeUri")
						val relativePath = call.argument<String>("relativePath")
						val text = call.argument<String>("text")
						val overwrite = call.argument<Boolean>("overwrite") ?: false
						val createSubfolders = call.argument<Boolean>("createSubfolders") ?: false
						if (text == null) {
							result.error("INVALID_TEXT", "Missing song text", null)
						} else {
							ioExecutor.execute {
								writePayload(
									uriString = uri,
									treeUriString = treeUri,
									relativePath = relativePath,
									bytes = text.toByteArray(Charsets.UTF_8),
									overwrite = overwrite,
									createSubfolders = createSubfolders,
									result = result,
								)
							}
						}
					}
					"writeBytes" -> {
						val uri = call.argument<String>("uri")
						val treeUri = call.argument<String>("treeUri")
						val relativePath = call.argument<String>("relativePath")
						val bytes = call.argument<ByteArray>("bytes")
						val overwrite = call.argument<Boolean>("overwrite") ?: false
						val createSubfolders = call.argument<Boolean>("createSubfolders") ?: false
						if (bytes == null) {
							result.error("INVALID_BYTES", "Missing song bytes", null)
						} else {
							ioExecutor.execute {
								writePayload(
									uriString = uri,
									treeUriString = treeUri,
									relativePath = relativePath,
									bytes = bytes,
									overwrite = overwrite,
									createSubfolders = createSubfolders,
									result = result,
								)
							}
						}
					}
					"deleteDocument" -> {
						val uri = call.argument<String>("uri")
						ioExecutor.execute { deleteDocument(uri, result) }
					}
					"openUrl" -> {
						val rawUrl = call.argument<String>("url")?.trim()
						if (rawUrl == null || (!rawUrl.startsWith("http://") && !rawUrl.startsWith("https://"))) {
							result.success(false)
						} else {
							try {
								val intent = Intent(Intent.ACTION_VIEW, Uri.parse(rawUrl)).apply {
									addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
								}
								startActivity(intent)
								result.success(true)
							} catch (_: Exception) {
								result.success(false)
							}
						}
					}
					else -> result.notImplemented()
				}
			}
	}

	private fun postSuccess(result: MethodChannel.Result, value: Any?) {
		runOnUiThread { result.success(value) }
	}

	private fun postError(result: MethodChannel.Result, code: String, message: String?, details: Any?) {
		runOnUiThread { result.error(code, message, details) }
	}

	@Deprecated("Deprecated in Java")
	override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
		@Suppress("DEPRECATION")
		super.onActivityResult(requestCode, resultCode, data)
		if (requestCode != pickRootRequestCode) return
		val result = pendingPickResult ?: return
		pendingPickResult = null
		if (resultCode != RESULT_OK || data?.data == null) {
			result.success(null)
			return
		}
		val uri = data.data!!
		val grantedFlags = data.flags and (Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION)
		if ((grantedFlags and Intent.FLAG_GRANT_READ_URI_PERMISSION) == 0) {
			result.error("PERMISSION", "Read permission was not granted for the selected library", null)
			return
		}
		try {
			contentResolver.takePersistableUriPermission(uri, grantedFlags)
			result.success(uri.toString())
		} catch (error: SecurityException) {
			result.error("PERMISSION", "Unable to retain library access", error.message)
		}
	}

	private fun scan(treeUriString: String?, result: MethodChannel.Result) {
		if (treeUriString == null) {
			postError(result, "INVALID_URI", "Missing library URI", null)
			return
		}
		try {
			val rootUri = Uri.parse(treeUriString)
			val rootId = DocumentsContract.getTreeDocumentId(rootUri)
			val queue = ArrayDeque<Pair<String, String>>()
			queue.add(rootId to "")
			val files = mutableListOf<Map<String, String>>()
			val warnings = mutableListOf<String>()
			while (queue.isNotEmpty()) {
				val (parentId, relativePath) = queue.removeFirst()
				val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(rootUri, parentId)
				try {
					contentResolver.query(
						childrenUri,
						arrayOf(
							DocumentsContract.Document.COLUMN_DOCUMENT_ID,
							DocumentsContract.Document.COLUMN_DISPLAY_NAME,
							DocumentsContract.Document.COLUMN_MIME_TYPE,
						),
						null,
						null,
						null,
					)?.use { cursor ->
						val idIndex = cursor.getColumnIndexOrThrow(DocumentsContract.Document.COLUMN_DOCUMENT_ID)
						val nameIndex = cursor.getColumnIndexOrThrow(DocumentsContract.Document.COLUMN_DISPLAY_NAME)
						val mimeIndex = cursor.getColumnIndexOrThrow(DocumentsContract.Document.COLUMN_MIME_TYPE)
						while (cursor.moveToNext()) {
							val id = cursor.getString(idIndex) ?: continue
							val name = cursor.getString(nameIndex) ?: continue
							val mime = cursor.getString(mimeIndex) ?: ""
							val childPath = if (relativePath.isEmpty()) name else "$relativePath/$name"
							if (mime == DocumentsContract.Document.MIME_TYPE_DIR) {
								queue.add(id to childPath)
							} else if (supported(name)) {
								files.add(mapOf(
									"uri" to DocumentsContract.buildDocumentUriUsingTree(rootUri, id).toString(),
									"displayPath" to childPath,
								))
							}
						}
					}
				} catch (folderError: Exception) {
					if (relativePath.isEmpty()) {
						throw folderError
					}
					warnings.add("Unable to read folder '$relativePath': ${folderError.message ?: folderError.javaClass.simpleName}")
				}
			}
			postSuccess(
				result,
				mapOf(
					"songs" to files.sortedBy { it["displayPath"]!!.lowercase() },
					"warnings" to warnings,
				),
			)
		} catch (error: Exception) {
			postError(result, "ACCESS", "Unable to read library", error.message)
		}
	}

	private fun read(uriString: String?, result: MethodChannel.Result) {
		if (uriString == null) {
			postError(result, "INVALID_URI", "Missing document URI", null)
			return
		}
		try {
			contentResolver.openInputStream(Uri.parse(uriString)).use { input ->
				postSuccess(result, input?.readBytes())
			}
		} catch (error: Exception) {
			postError(result, "ACCESS", "Unable to read song", error.message)
		}
	}

	private fun writePayload(
		uriString: String?,
		treeUriString: String?,
		relativePath: String?,
		bytes: ByteArray,
		overwrite: Boolean,
		createSubfolders: Boolean,
		result: MethodChannel.Result,
	) {
		var createdUri: Uri? = null
		try {
			val destination = if (uriString != null) {
				if (!overwrite) {
					postError(result, "EXISTS", "Song file already exists", null)
					return
				}
				Uri.parse(uriString)
			} else {
				if (treeUriString == null || relativePath == null) {
					postError(result, "INVALID_URI", "Missing song destination", null)
					return
				}
				val components = relativePath.split("/")
				if (components.isEmpty() || components.any { it.isEmpty() || it == "." || it == ".." } ||
					!supported(components.last())) {
					postError(result, "INVALID_PATH", "Invalid song destination", null)
					return
				}
				val treeUri = Uri.parse(treeUriString)
				var parentId = DocumentsContract.getTreeDocumentId(treeUri)
				for (folder in components.dropLast(1)) {
					val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(treeUri, parentId)
					var foundId: String? = null
					contentResolver.query(
						childrenUri,
						arrayOf(
							DocumentsContract.Document.COLUMN_DOCUMENT_ID,
							DocumentsContract.Document.COLUMN_DISPLAY_NAME,
							DocumentsContract.Document.COLUMN_MIME_TYPE,
						),
						null,
						null,
						null,
					)?.use { cursor ->
						val idIndex = cursor.getColumnIndexOrThrow(DocumentsContract.Document.COLUMN_DOCUMENT_ID)
						val nameIndex = cursor.getColumnIndexOrThrow(DocumentsContract.Document.COLUMN_DISPLAY_NAME)
						val mimeIndex = cursor.getColumnIndexOrThrow(DocumentsContract.Document.COLUMN_MIME_TYPE)
						while (cursor.moveToNext()) {
							val name = cursor.getString(nameIndex) ?: continue
							val mime = cursor.getString(mimeIndex) ?: ""
							if (name.equals(folder, ignoreCase = true) && mime == DocumentsContract.Document.MIME_TYPE_DIR) {
								foundId = cursor.getString(idIndex)
								break
							}
						}
					}
					parentId = foundId ?: if (createSubfolders) {
						val parentUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, parentId)
						val createdDir = DocumentsContract.createDocument(
							contentResolver,
							parentUri,
							DocumentsContract.Document.MIME_TYPE_DIR,
							folder,
						) ?: throw IllegalStateException("Unable to create subfolder")
						DocumentsContract.getDocumentId(createdDir)
					} else {
						postError(result, "FOLDER_UNAVAILABLE", "Song folder '$folder' is unavailable", null)
						return
					}
				}
				val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(treeUri, parentId)
				var existingDocumentId: String? = null
				contentResolver.query(
					childrenUri,
					arrayOf(DocumentsContract.Document.COLUMN_DOCUMENT_ID, DocumentsContract.Document.COLUMN_DISPLAY_NAME),
					null,
					null,
					null,
				)?.use { cursor ->
					val idIndex = cursor.getColumnIndexOrThrow(DocumentsContract.Document.COLUMN_DOCUMENT_ID)
					val nameIndex = cursor.getColumnIndexOrThrow(DocumentsContract.Document.COLUMN_DISPLAY_NAME)
					while (cursor.moveToNext()) {
						val name = cursor.getString(nameIndex) ?: continue
						if (name.equals(components.last(), ignoreCase = true)) {
							existingDocumentId = cursor.getString(idIndex)
							break
						}
					}
				}
				if (existingDocumentId != null) {
					if (!overwrite) {
						postError(result, "EXISTS", "Song file already exists", null)
						return
					}
					DocumentsContract.buildDocumentUriUsingTree(treeUri, existingDocumentId)
				} else {
					val parentUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, parentId)
					val mimeType = if (components.last().lowercase().endsWith(".txt")) {
						"text/plain"
					} else {
						"application/octet-stream"
					}
					val created = DocumentsContract.createDocument(
						contentResolver,
						parentUri,
						mimeType,
						components.last(),
					) ?: throw IllegalStateException("Unable to create song")
					createdUri = created
					created
				}
			}
			writeTruncatedBytes(destination, bytes)
			postSuccess(result, destination.toString())
		} catch (error: SecurityException) {
			createdUri?.let {
				try { DocumentsContract.deleteDocument(contentResolver, it) } catch (_: Exception) {}
			}
			postError(result, "PERMISSION", "Write permission required for song library", error.message)
		} catch (error: Exception) {
			createdUri?.let {
				try { DocumentsContract.deleteDocument(contentResolver, it) } catch (_: Exception) {}
			}
			postError(result, "WRITE", "Unable to save song", error.message)
		}
	}

	private fun writeTruncatedBytes(destination: Uri, bytes: ByteArray) {
		val stream = try {
			contentResolver.openOutputStream(destination, "wt")
		} catch (_: UnsupportedOperationException) {
			null
		} catch (_: IllegalArgumentException) {
			null
		}
		if (stream != null) {
			stream.use { output ->
				output.write(bytes)
				output.flush()
			}
			return
		}
		// Fallback for providers that reject "wt": explicitly truncate via FileChannel so shorter
		// overwrites on Android 10+ never leave stale trailing bytes.
		val pfd = contentResolver.openFileDescriptor(destination, "rw")
			?: throw IllegalStateException("Unable to open song for writing")
		pfd.use { descriptor ->
			FileOutputStream(descriptor.fileDescriptor).use { output ->
				output.channel.truncate(0)
				output.write(bytes)
				output.flush()
			}
		}
	}

	private fun deleteDocument(uriString: String?, result: MethodChannel.Result) {
		if (uriString == null) {
			postError(result, "INVALID_URI", "Missing document URI", null)
			return
		}
		try {
			val deleted = DocumentsContract.deleteDocument(contentResolver, Uri.parse(uriString))
			postSuccess(result, deleted)
		} catch (error: Exception) {
			postError(result, "DELETE", "Unable to delete song", error.message)
		}
	}

	private fun supported(name: String): Boolean {
		val lower = name.lowercase()
		return lower.endsWith(".cho") ||
			lower.endsWith(".crd") ||
			lower.endsWith(".chopro") ||
			lower.endsWith(".chordpro") ||
			lower.endsWith(".pro") ||
			lower.endsWith(".txt")
	}
}
