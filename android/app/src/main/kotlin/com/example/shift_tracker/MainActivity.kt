package com.example.shift_tracker

import android.app.Activity
import android.content.Intent
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.util.zip.ZipEntry
import java.util.zip.ZipOutputStream

class MainActivity : FlutterActivity() {
    private val channelName = "shift_tracker/files"
    private val pickFileRequestCode = 4012
    private var pendingPickResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "shareFile" -> {
                        val fileName = call.argument<String>("fileName") ?: "export.txt"
                        val content = call.argument<String>("content") ?: ""
                        val mimeType = call.argument<String>("mimeType") ?: "text/plain"
                        try {
                            shareFile(fileName, content, mimeType)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("SHARE_ERROR", e.message, null)
                        }
                    }
                    "shareZipFile" -> {
                        val fileName = call.argument<String>("fileName") ?: "export.xlsx"
                        val entries = call.argument<Map<String, String>>("entries") ?: emptyMap()
                        val mimeType = call.argument<String>("mimeType")
                            ?: "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
                        try {
                            shareZipFile(fileName, entries, mimeType)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("SHARE_ZIP_ERROR", e.message, null)
                        }
                    }
                    "pickFile" -> {
                        if (pendingPickResult != null) {
                            result.error("ALREADY_ACTIVE", "Выбор файла уже открыт", null)
                            return@setMethodCallHandler
                        }
                        pendingPickResult = result
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "*/*"
                        }
                        startActivityForResult(intent, pickFileRequestCode)
                    }
                    else -> result.notImplemented()
                }
            }
    }
    private fun shareFile(fileName: String, content: String, mimeType: String) {
        val file = File(cacheDir, fileName)
        file.writeText(content, Charsets.UTF_8)
        sendCachedFile(file, fileName, mimeType)
    }

    private fun shareZipFile(fileName: String, entries: Map<String, String>, mimeType: String) {
        val file = File(cacheDir, fileName)
        ZipOutputStream(FileOutputStream(file)).use { zip ->
            for ((path, xml) in entries) {
                zip.putNextEntry(ZipEntry(path))
                zip.write(xml.toByteArray(Charsets.UTF_8))
                zip.closeEntry()
            }
        }
        sendCachedFile(file, fileName, mimeType)
    }

    private fun sendCachedFile(file: File, fileName: String, mimeType: String) {
        val uri = FileProvider.getUriForFile(
            this,
            "${applicationContext.packageName}.fileprovider",
            file
        )

        val sendIntent = Intent(Intent.ACTION_SEND).apply {
            type = mimeType
            putExtra(Intent.EXTRA_STREAM, uri)
            putExtra(Intent.EXTRA_SUBJECT, fileName)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }

        val chooser = Intent.createChooser(sendIntent, "Отправить или сохранить файл")
        startActivity(chooser)
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == pickFileRequestCode) {
            val callback = pendingPickResult
            pendingPickResult = null
            if (resultCode == Activity.RESULT_OK && data?.data != null) {
                try {
                    val text = contentResolver.openInputStream(data.data!!)
                        ?.bufferedReader(Charsets.UTF_8)
                        ?.use { it.readText() }
                    callback?.success(text)
                } catch (e: Exception) {
                    callback?.error("READ_ERROR", e.message, null)
                }
            } else {
                callback?.success(null)
            }
        }
    }
}
