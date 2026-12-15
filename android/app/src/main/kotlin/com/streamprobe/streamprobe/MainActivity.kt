package com.streamprobe.streamprobe

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.BufferedReader
import java.io.InputStreamReader

class MainActivity : FlutterActivity() {

    companion object {
        private const val METHOD_CHANNEL = "streamprobe/player"
        private const val EVENT_CHANNEL = "streamprobe/player_events"
        private const val PLATFORM_VIEW_TYPE = "streamprobe/player_view"
        private const val REQUEST_PICK_M3U = 4109
    }

    private lateinit var playerController: PlayerController
    private var pendingFilePickResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        playerController = PlayerController(applicationContext)

        flutterEngine.platformViewsController.registry.registerViewFactory(
            PLATFORM_VIEW_TYPE,
            PlayerViewFactory(playerController)
        )

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    playerController.setEventSink(events)
                }

                override fun onCancel(arguments: Any?) {
                    playerController.setEventSink(null)
                }
            })

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
            .setMethodCallHandler { call, result ->
                handleMethodCall(call, result)
            }
    }

    private fun handleMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "load" -> {
                val url = call.argument<String>("url")
                if (url.isNullOrBlank()) {
                    result.error("INVALID_ARGS", "Missing stream url", null)
                    return
                }
                val type = call.argument<String>("type") ?: "auto"
                val autoPlay = call.argument<Boolean>("autoPlay") ?: true
                val minBufferMs = call.argument<Int>("minBufferMs")
                val maxBufferMs = call.argument<Int>("maxBufferMs")
                val preferHardwareDecoder = call.argument<Boolean>("preferHardwareDecoder")
                val startPositionMs = call.argument<Number>("startPositionMs")?.toLong()

                playerController.load(
                    url = url,
                    type = type,
                    autoPlay = autoPlay,
                    minBufferMs = minBufferMs,
                    maxBufferMs = maxBufferMs,
                    preferHardwareDecoder = preferHardwareDecoder,
                    startPositionMs = startPositionMs
                )
                result.success(null)
            }

            "play" -> {
                playerController.play()
                result.success(null)
            }

            "pause" -> {
                playerController.pause()
                result.success(null)
            }

            "stop" -> {
                playerController.stop()
                result.success(null)
            }

            "seekTo" -> {
                val positionMs = call.argument<Number>("positionMs")?.toLong() ?: 0L
                playerController.seekTo(positionMs)
                result.success(null)
            }

            "setVolume" -> {
                val volume = call.argument<Number>("volume")?.toFloat() ?: 1.0f
                playerController.setVolume(volume)
                result.success(null)
            }

            "setMuted" -> {
                val muted = call.argument<Boolean>("muted") ?: false
                playerController.setMuted(muted)
                result.success(null)
            }

            "setResizeMode" -> {
                val mode = call.argument<String>("mode") ?: "fit"
                playerController.setResizeMode(mode)
                result.success(null)
            }

            "selectTrack" -> {
                val groupIndex = call.argument<Int>("groupIndex") ?: -1
                val trackIndex = call.argument<Int>("trackIndex") ?: -1
                playerController.selectTrack(groupIndex, trackIndex)
                result.success(null)
            }

            "setReconnectPolicy" -> {
                val maxAttempts = call.argument<Int>("maxAttempts") ?: 3
                val delaysRaw = call.argument<List<*>>("delaysMs")
                val delays = delaysRaw?.mapNotNull { (it as? Number)?.toLong() }
                    ?: listOf(2_000L, 5_000L, 10_000L)
                playerController.setReconnectPolicy(maxAttempts, delays)
                result.success(null)
            }

            "cancelReconnect" -> {
                playerController.cancelReconnect()
                result.success(null)
            }

            "onAppPaused" -> {
                val keepAudio = call.argument<Boolean>("keepAudio") ?: false
                playerController.onAppPaused(keepAudio)
                result.success(null)
            }

            "onAppResumed" -> {
                playerController.onAppResumed()
                result.success(null)
            }

            "pickM3uFile" -> {
                launchM3uFilePicker(result)
            }

            "dispose" -> {
                playerController.dispose()
                result.success(null)
            }

            else -> result.notImplemented()
        }
    }

    private fun launchM3uFilePicker(result: MethodChannel.Result) {
        if (pendingFilePickResult != null) {
            result.error("BUSY", "A file picker request is already active", null)
            return
        }
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "*/*"
            putExtra(
                Intent.EXTRA_MIME_TYPES,
                arrayOf("audio/x-mpegurl", "application/vnd.apple.mpegurl", "text/plain", "*/*")
            )
        }
        if (intent.resolveActivity(packageManager) == null) {
            result.error("NO_FILE_PICKER", "No file picker available on this device", null)
            return
        }
        pendingFilePickResult = result
        @Suppress("DEPRECATION")
        startActivityForResult(intent, REQUEST_PICK_M3U)
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != REQUEST_PICK_M3U) return

        val pending = pendingFilePickResult ?: return
        pendingFilePickResult = null

        if (resultCode != Activity.RESULT_OK || data?.data == null) {
            pending.success(null)
            return
        }

        val uri: Uri = data.data!!
        try {
            val fileName = resolveDisplayName(uri) ?: "playlist.m3u"
            val content = contentResolver.openInputStream(uri)?.use { stream ->
                BufferedReader(InputStreamReader(stream, Charsets.UTF_8)).readText()
            } ?: ""
            pending.success(mapOf("name" to fileName, "content" to content))
        } catch (e: Exception) {
            pending.error("READ_FAILED", e.message ?: "Failed to read file", null)
        }
    }

    private fun resolveDisplayName(uri: Uri): String? {
        contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { c ->
            if (c.moveToFirst()) {
                val idx = c.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (idx >= 0) return c.getString(idx)
            }
        }
        return uri.lastPathSegment
    }

    override fun onDestroy() {
        if (::playerController.isInitialized) {
            playerController.dispose()
        }
        super.onDestroy()
    }
}
