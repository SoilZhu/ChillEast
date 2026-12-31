package su.soilzhu.chilleast

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.OpenableColumns
import android.util.Log
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream

class MainActivity : FlutterActivity() {
    companion object {
        private const val TAG = "MainActivity"
        private const val LIVE_CHANNEL = "course_live"
        private const val FLYME_CHANNEL = "flyme_live"
        private const val ALARM_CHANNEL = "live_alarm"
        private const val WIDGET_CHANNEL = "home_widget"
        private const val SHARE_CHANNEL = "share_intent"
        private const val MAX_SHARED_FILE_BYTES = 20L * 1024L * 1024L
        private const val SHARED_CACHE_DIR = "shared_attachments"
        private val ALLOWED_EXTENSIONS = setOf(
            "png", "jpg", "jpeg", "webp", "gif", "bmp", "docx", "xlsx"
        )

        /** 桌面小组件点进来的待处理动作，Flutter 侧取走后清空（进程死亡自动失效） */
        @Volatile
        var pendingWidgetAction: String? = null
            private set

        /** 外部分享进来的待处理附件，Flutter 侧取走后清空 */
        @Volatile
        var pendingSharedAttachments: List<Map<String, Any>> = emptyList()
            private set

        fun consumeWidgetAction(): String? {
            val action = pendingWidgetAction
            pendingWidgetAction = null
            return action
        }

        fun consumeSharedAttachments(): List<Map<String, Any>> {
            val items = pendingSharedAttachments
            pendingSharedAttachments = emptyList()
            return items
        }

        private fun storeWidgetIntent(intent: android.content.Intent?) {
            val action = intent?.getStringExtra(WidgetIntents.EXTRA_ACTION)
            if (!action.isNullOrEmpty()) {
                pendingWidgetAction = action
            }
        }
    }

    private var shareChannel: MethodChannel? = null

    private fun extractSharedUris(intent: Intent?): List<Uri> {
        if (intent == null) return emptyList()
        return when (intent.action) {
            Intent.ACTION_SEND -> {
                val uri = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
                } else {
                    @Suppress("DEPRECATION")
                    intent.getParcelableExtra(Intent.EXTRA_STREAM)
                }
                if (uri != null) listOf(uri) else emptyList()
            }
            Intent.ACTION_SEND_MULTIPLE -> {
                val uris = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    intent.getParcelableArrayListExtra(Intent.EXTRA_STREAM, Uri::class.java)
                } else {
                    @Suppress("DEPRECATION")
                    intent.getParcelableArrayListExtra(Intent.EXTRA_STREAM)
                }
                uris ?: emptyList()
            }
            else -> emptyList()
        }
    }

    private fun cleanupOldSharedFiles(dir: File) {
        val cutoff = System.currentTimeMillis() - 24L * 60L * 60L * 1000L
        dir.listFiles()?.forEach { f ->
            if (f.isFile && f.lastModified() < cutoff) {
                f.delete()
            }
        }
    }

    private fun storeShareIntent(intent: Intent?, pushIfReady: Boolean = false) {
        val uris = extractSharedUris(intent)
        if (uris.isEmpty()) return

        val resolver = applicationContext.contentResolver
        val dir = File(applicationContext.cacheDir, SHARED_CACHE_DIR)
        if (!dir.exists()) dir.mkdirs()
        cleanupOldSharedFiles(dir)

        val copied = mutableListOf<Map<String, Any>>()
        val intentMime = intent?.type?.lowercase().orEmpty()

        for (uri in uris) {
            try {
                var displayName = ""
                var reportedSize = -1L
                resolver.query(uri, null, null, null, null)?.use { cursor ->
                    if (cursor.moveToFirst()) {
                        val nameIdx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                        if (nameIdx >= 0) {
                            displayName = cursor.getString(nameIdx).orEmpty()
                        }
                        val sizeIdx = cursor.getColumnIndex(OpenableColumns.SIZE)
                        if (sizeIdx >= 0 && !cursor.isNull(sizeIdx)) {
                            reportedSize = cursor.getLong(sizeIdx)
                        }
                    }
                }

                if (reportedSize > MAX_SHARED_FILE_BYTES) {
                    Log.w(TAG, "Skipped oversized shared file: $displayName ($reportedSize bytes)")
                    continue
                }

                val resolvedMime = resolver.getType(uri)?.lowercase() ?: intentMime
                if (displayName.isBlank()) {
                    val ext = when {
                        resolvedMime.contains("wordprocessingml") -> ".docx"
                        resolvedMime.contains("spreadsheetml") -> ".xlsx"
                        resolvedMime.contains("png") -> ".png"
                        resolvedMime.contains("webp") -> ".webp"
                        resolvedMime.contains("gif") -> ".gif"
                        resolvedMime.contains("jpeg") || resolvedMime.contains("jpg") -> ".jpg"
                        else -> ""
                    }
                    displayName = "shared_${System.currentTimeMillis()}$ext"
                }

                val ext = displayName.substringAfterLast('.', "").lowercase()
                val isImageMime = resolvedMime.startsWith("image/")
                val isDocMime = resolvedMime.contains("wordprocessingml") ||
                    resolvedMime.contains("spreadsheetml")
                if (!ALLOWED_EXTENSIONS.contains(ext) && !isImageMime && !isDocMime) {
                    Log.w(TAG, "Skipped unsupported shared file: $displayName ($resolvedMime)")
                    continue
                }

                val safeName = displayName.replace(Regex("[^a-zA-Z0-9._\\-\\u4e00-\\u9fa5]"), "_")
                val target = File(dir, "${System.currentTimeMillis()}_${copied.size}_$safeName")
                var totalBytes = 0L
                resolver.openInputStream(uri)?.use { input ->
                    FileOutputStream(target).use { output ->
                        val buffer = ByteArray(16 * 1024)
                        while (true) {
                            val read = input.read(buffer)
                            if (read <= 0) break
                            totalBytes += read
                            if (totalBytes > MAX_SHARED_FILE_BYTES) {
                                throw IllegalStateException("File exceeds size limit")
                            }
                            output.write(buffer, 0, read)
                        }
                    }
                } ?: continue

                copied.add(
                    mapOf(
                        "path" to target.absolutePath,
                        "name" to displayName,
                        "mimeType" to resolvedMime,
                        "sizeBytes" to totalBytes,
                    )
                )
            } catch (e: Exception) {
                Log.w(TAG, "Failed to copy shared URI $uri: ${e.message}")
            }
        }

        if (copied.isEmpty()) return
        if (pushIfReady && shareChannel != null) {
            shareChannel?.invokeMethod("onSharedAttachments", copied)
        } else {
            pendingSharedAttachments = pendingSharedAttachments + copied
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        storeWidgetIntent(intent)
        storeShareIntent(intent, pushIfReady = false)
        val defaultHandler = Thread.getDefaultUncaughtExceptionHandler()
        Thread.setDefaultUncaughtExceptionHandler { thread, throwable ->
            val isImagePickerCrash = throwable.stackTrace?.any {
                it.className.contains("io.flutter.plugins.imagepicker")
            } == true || throwable.cause?.stackTrace?.any {
                it.className.contains("io.flutter.plugins.imagepicker")
            } == true
            if (isImagePickerCrash) {
                Log.e(TAG, "Prevented crash from imagepicker on thread ${thread.name}: ${throwable.message}", throwable)
                return@setDefaultUncaughtExceptionHandler
            }
            defaultHandler?.uncaughtException(thread, throwable)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        shareChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SHARE_CHANNEL)
        shareChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "getInitialSharedAttachments" ->
                    result.success(consumeSharedAttachments())
                "clearSharedCache" -> {
                    val dir = File(applicationContext.cacheDir, SHARED_CACHE_DIR)
                    dir.listFiles()?.forEach { it.delete() }
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, WIDGET_CHANNEL)
            .setMethodCallHandler { call, result ->
                val ctx = applicationContext
                when (call.method) {
                    "updateWidgets" -> {
                        try {
                            val alarms = call.argument<List<Number>>("alarms")?.map { it.toLong() }
                            if (alarms != null) {
                                WidgetAlarmScheduler.schedule(ctx, alarms)
                            }
                            HomeWidgets.updateAll(ctx)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("UPDATE_FAILED", e.message, null)
                        }
                    }
                    "getInitialWidgetAction" ->
                        result.success(consumeWidgetAction())
                    "isRequestPinWidgetSupported" -> {
                        val supported = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            AppWidgetManager.getInstance(ctx).isRequestPinAppWidgetSupported
                        } else {
                            false
                        }
                        result.success(supported)
                    }
                    "requestPinWidget" -> {
                        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        val manager = AppWidgetManager.getInstance(ctx)
                        if (!manager.isRequestPinAppWidgetSupported) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        val providerClass: Class<*>? = when (call.argument<String>("type")) {
                            "agenda" -> AgendaWidgetProvider::class.java
                            "week" -> WeekWidgetProvider::class.java
                            "quick" -> QuickWidgetProvider::class.java
                            "combo" -> ComboWidgetProvider::class.java
                            "card_balance" -> CardBalanceWidgetProvider::class.java
                            "electricity" -> ElectricityWidgetProvider::class.java
                            "balance_combo" -> BalanceComboWidgetProvider::class.java
                            else -> null
                        }
                        if (providerClass == null) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        HomeWidgets.updateAll(ctx)
                        val ok = manager.requestPinAppWidget(
                            ComponentName(ctx, providerClass),
                            null,
                            null,
                        )
                        result.success(ok)
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, LIVE_CHANNEL)
            .setMethodCallHandler { call, result ->
                val ctx = applicationContext
                when (call.method) {
                    "isSupported" ->
                        result.success(CourseLiveManager.isSupported())
                    "areNotificationsEnabled" ->
                        result.success(CourseLiveManager.areNotificationsEnabled(ctx))
                    "canPostPromoted" ->
                        result.success(CourseLiveManager.canPostPromoted(ctx))
                    "openPromotedSettings" ->
                        result.success(CourseLiveManager.openPromotedSettings(ctx))
                    "openNotificationSettings" ->
                        result.success(CourseLiveManager.openNotificationSettings(ctx))
                    "upsert" -> {
                        try {
                            CourseLiveManager.upsert(
                                ctx,
                                (call.argument<Int>("id") ?: 910001),
                                (call.argument<String>("title") ?: ""),
                                (call.argument<String>("text") ?: ""),
                                (call.argument<String>("shortText") ?: ""),
                                (call.argument<Int>("progress") ?: 0),
                                (call.argument<Int>("total") ?: 100),
                                (call.argument<Number>("whenMs")?.toLong() ?: 0L),
                            )
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("UPSERT_FAILED", e.message, null)
                        }
                    }
                    "cancel" -> {
                        CourseLiveManager.cancel(ctx, (call.argument<Int>("id") ?: 910001))
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, FLYME_CHANNEL)
            .setMethodCallHandler { call, result ->
                val ctx = applicationContext
                when (call.method) {
                    "isSupported" ->
                        result.success(FlymeLiveManager.isSupported())
                    "flymeLabel" ->
                        result.success(
                            "Flyme ${FlymeLiveManager.flymeMajor()} · ${FlymeLiveManager.displayId()}",
                        )
                    "areNotificationsEnabled" ->
                        result.success(FlymeLiveManager.areNotificationsEnabled(ctx))
                    "openNotificationSettings" ->
                        result.success(FlymeLiveManager.openNotificationSettings(ctx))
                    "upsert" -> {
                        try {
                            FlymeLiveManager.upsert(
                                ctx,
                                (call.argument<Int>("id") ?: 920001),
                                (call.argument<String>("title") ?: ""),
                                (call.argument<String>("text") ?: ""),
                                (call.argument<String>("capsuleText") ?: ""),
                                (call.argument<String>("timeText") ?: ""),
                                (call.argument<Number>("startTs")?.toLong()
                                    ?: call.argument<Number>("whenMs")?.toLong()
                                    ?: 0L),
                            )
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("UPSERT_FAILED", e.message, null)
                        }
                    }
                    "cancel" -> {
                        FlymeLiveManager.cancel(ctx, (call.argument<Int>("id") ?: 920001))
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, ALARM_CHANNEL)
            .setMethodCallHandler { call, result ->
                val ctx = applicationContext
                when (call.method) {
                    "program" -> {
                        val count = LiveAlarmScheduler.program(
                            ctx, (call.argument<String>("events") ?: "[]"),
                        )
                        result.success(count)
                    }
                    "cancelAll" -> {
                        LiveAlarmScheduler.cancelAll(ctx)
                        result.success(true)
                    }
                    "cancelCard" -> {
                        LiveAlarmScheduler.cancelCard(
                            ctx, (call.argument<Int>("id") ?: 0),
                        )
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onNewIntent(intent: android.content.Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        storeWidgetIntent(intent)
        storeShareIntent(intent, pushIfReady = true)
    }
}
