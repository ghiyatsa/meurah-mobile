package com.ghiyatsa.meurah_mobile

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.MessageDigest

class MainActivity : FlutterActivity() {
    private val channelName = "com.ghiyatsa.meurah_mobile/updater"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getPrimaryAbi" -> {
                        val abi = Build.SUPPORTED_ABIS.firstOrNull() ?: "arm64-v8a"
                        result.success(abi)
                    }
                    "getCacheUpdatePath" -> {
                        val fileName = call.argument<String>("fileName") ?: "meurah-update.apk"
                        val dir = File(cacheDir, "updates").apply { mkdirs() }
                        dir.listFiles()?.forEach { existing ->
                            if (existing.name != fileName && existing.name.endsWith(".apk")) {
                                existing.delete()
                            }
                        }
                        result.success(File(dir, fileName).absolutePath)
                    }
                    "sha256File" -> {
                        val path = call.argument<String>("filePath")
                        if (path.isNullOrBlank()) {
                            result.error("INVALID_ARGS", "filePath wajib diisi.", null)
                            return@setMethodCallHandler
                        }
                        try {
                            val digest = MessageDigest.getInstance("SHA-256")
                            File(path).inputStream().use { input ->
                                val buffer = ByteArray(8192)
                                var read = input.read(buffer)
                                while (read != -1) {
                                    digest.update(buffer, 0, read)
                                    read = input.read(buffer)
                                }
                            }
                            val hex = digest.digest().joinToString("") { "%02x".format(it) }
                            result.success(hex)
                        } catch (e: Exception) {
                            result.error("HASH_ERROR", e.message, null)
                        }
                    }
                    "installApk" -> {
                        val path = call.argument<String>("filePath")
                        if (path.isNullOrBlank()) {
                            result.error("INVALID_ARGS", "filePath wajib diisi.", null)
                            return@setMethodCallHandler
                        }
                        val file = File(path)
                        if (!file.exists()) {
                            result.error("FILE_NOT_FOUND", "Berkas APK tidak ditemukan.", null)
                            return@setMethodCallHandler
                        }
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                            !packageManager.canRequestPackageInstalls()
                        ) {
                            val settingsIntent = Intent(
                                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                Uri.parse("package:$packageName")
                            ).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(settingsIntent)
                            result.success("needs_permission")
                            return@setMethodCallHandler
                        }
                        val uri = FileProvider.getUriForFile(
                            this,
                            "$packageName.fileprovider",
                            file
                        )
                        val intent = Intent(Intent.ACTION_VIEW).apply {
                            setDataAndType(uri, "application/vnd.android.package-archive")
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        }
                        startActivity(intent)
                        result.success("started")
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
