package com.phigros.phigros_toolbox

import android.content.pm.PackageManager
import android.os.Bundle
import android.os.ParcelFileDescriptor
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import moe.shizuku.server.IShizukuService
import rikka.shizuku.Shizuku

/**
 * 读取 Phigros 本地存档（shared_prefs）。
 *
 * Android 应用私有目录（/data/data/...）无法直接访问，
 * 支持两种方式：Root（su）或 Shizuku（免 root，社区常用方案）。
 *
 * 注意：通过 ADB 启动的 Shizuku 以 shell 身份运行，通常无权读取
 * 其他应用的 /data/data 私有目录；只有 Root 启动的 Shizuku 或 Root 才能读。
 */
class MainActivity : FlutterActivity() {
    private val channelName = "phigros_toolbox/save"
    private val requestCode = 1001
    private var pendingResult: MethodChannel.Result? = null

    private var lastErrors = mutableListOf<String>()

    private val savePaths = listOf(
        // 内部私有目录（Android 9+ 常用）
        "/data/data/com.PigeonGames.Phigros/shared_prefs/com.PigeonGames.Phigros.v2.playerprefs.xml",
        "/data/user/0/com.PigeonGames.Phigros/shared_prefs/com.PigeonGames.Phigros.v2.playerprefs.xml",
        // 外部存储（部分机型 / 部分版本）
        "/storage/emulated/0/Android/data/com.PigeonGames.Phigros/shared_prefs/com.PigeonGames.Phigros.v2.playerprefs.xml",
        "/storage/emulated/0/Android/data/com.PigeonGames.Phigros/files/com.PigeonGames.Phigros.v2.playerprefs.xml",
        "/sdcard/Android/data/com.PigeonGames.Phigros/shared_prefs/com.PigeonGames.Phigros.v2.playerprefs.xml",
    )

    private val permissionListener =
        Shizuku.OnRequestPermissionResultListener { code, grantResult ->
            if (code == requestCode) {
                val granted = grantResult == PackageManager.PERMISSION_GRANTED
                pendingResult?.success(granted)
                pendingResult = null
            }
        }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        try {
            Shizuku.addRequestPermissionResultListener(permissionListener)
        } catch (_: Throwable) {
            // Shizuku 未安装或版本不支持时忽略。
        }
    }

    override fun onDestroy() {
        try {
            Shizuku.removeRequestPermissionResultListener(permissionListener)
        } catch (_: Throwable) {
            // ignore
        }
        super.onDestroy()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "fetch" -> fetchSave(result)
                    "requestPermission" -> requestShizukuPermission(result)
                    "status" -> result.success(
                        mapOf(
                            "root" to hasRoot(),
                            "shizuku" to shizukuState(),
                        ),
                    )
                    else -> result.notImplemented()
                }
            }
    }

    private fun fetchSave(result: MethodChannel.Result) {
        Thread {
            lastErrors = mutableListOf()
            val state = shizukuState()

            // 1) Root：逐个路径尝试
            for (path in savePaths) {
                val (content, error) = readViaRoot(path)
                if (content != null) {
                    runOnUiThread {
                        result.success(
                            mapOf(
                                "status" to "success",
                                "source" to "root",
                                "content" to content,
                                "path" to path,
                            ),
                        )
                    }
                    return@Thread
                }
                if (error != null) lastErrors.add("Root $path: $error")
            }

            // 2) Shizuku：逐个路径尝试
            if (state == "ready") {
                for (path in savePaths) {
                    val (content, error) = readViaShizuku(path)
                    if (content != null) {
                        runOnUiThread {
                            result.success(
                                mapOf(
                                    "status" to "success",
                                    "source" to "shizuku",
                                    "content" to content,
                                    "path" to path,
                                ),
                            )
                        }
                        return@Thread
                    }
                    if (error != null) lastErrors.add("Shizuku $path: $error")
                }
            }

            runOnUiThread {
                result.success(
                    mapOf(
                        "status" to "unavailable",
                        "shizuku" to state,
                        "path" to savePaths[0],
                        "message" to lastErrors.take(4).joinToString("\n"),
                    ),
                )
            }
        }.start()
    }

    private fun requestShizukuPermission(result: MethodChannel.Result) {
        try {
            if (!Shizuku.pingBinder()) {
                result.success(false)
                return
            }
            if (Shizuku.checkSelfPermission() == PackageManager.PERMISSION_GRANTED) {
                result.success(true)
                return
            }
            pendingResult = result
            Shizuku.requestPermission(requestCode)
        } catch (e: Throwable) {
            result.success(false)
        }
    }

    private fun shizukuState(): String {
        return try {
            when {
                !Shizuku.pingBinder() -> "not_running"
                Shizuku.checkSelfPermission() == PackageManager.PERMISSION_GRANTED -> "ready"
                else -> "no_permission"
            }
        } catch (e: Throwable) {
            "error"
        }
    }

    private fun hasRoot(): Boolean {
        return try {
            val process = Runtime.getRuntime().exec(arrayOf("su", "-c", "id"))
            val output = process.inputStream.bufferedReader().readText()
            process.waitFor() == 0 && output.contains("uid=0")
        } catch (e: Throwable) {
            false
        }
    }

    private fun readViaRoot(path: String): Pair<String?, String?> {
        return try {
            val process = Runtime.getRuntime().exec(arrayOf("su", "-c", "cat '$path'"))
            val output = process.inputStream.bufferedReader().readText()
            val error = process.errorStream.bufferedReader().readText()
            val code = process.waitFor()
            if (code == 0 && output.contains("<map")) {
                Pair(output, null)
            } else {
                Pair(
                    null,
                    if (error.isNotBlank()) error.trim() else "exit code $code",
                )
            }
        } catch (e: Throwable) {
            Pair(null, e.message ?: e.toString())
        }
    }

    /**
     * 通过 Shizuku 服务执行 `cat`。
     *
     * 不能用 Shizuku.newProcess（新版为 private），
     * 直接调用服务端 IShizukuService.newProcess 并读取 ParcelFileDescriptor。
     */
    private fun readViaShizuku(path: String): Pair<String?, String?> {
        return try {
            val binder = Shizuku.getBinder() ?: return Pair(null, "Shizuku binder 不可用")
            val service = IShizukuService.Stub.asInterface(binder)
            val remote = service.newProcess(arrayOf("cat", path), null, null)
            val content = ParcelFileDescriptor.AutoCloseInputStream(remote.inputStream)
                .bufferedReader()
                .readText()
            val error = ParcelFileDescriptor.AutoCloseInputStream(remote.errorStream)
                .bufferedReader()
                .readText()
            val code = remote.waitFor()
            if (code == 0 && content.contains("<map")) {
                Pair(content, null)
            } else {
                Pair(
                    null,
                    if (error.isNotBlank()) error.trim() else "exit code $code",
                )
            }
        } catch (e: Throwable) {
            Pair(null, e.message ?: e.toString())
        }
    }
}
