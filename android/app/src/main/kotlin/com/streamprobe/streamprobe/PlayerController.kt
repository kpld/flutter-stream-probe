package com.streamprobe.streamprobe

import android.content.Context
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import androidx.annotation.OptIn
import androidx.media3.common.C
import androidx.media3.common.MediaItem
import androidx.media3.common.PlaybackException
import androidx.media3.common.Player
import androidx.media3.common.TrackSelectionOverride
import androidx.media3.common.Tracks
import androidx.media3.common.util.UnstableApi
import androidx.media3.datasource.DefaultDataSource
import androidx.media3.exoplayer.DefaultLoadControl
import androidx.media3.exoplayer.DefaultRenderersFactory
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.analytics.AnalyticsListener
import androidx.media3.exoplayer.dash.DashMediaSource
import androidx.media3.exoplayer.hls.HlsMediaSource
import androidx.media3.exoplayer.mediacodec.MediaCodecSelector
import androidx.media3.exoplayer.rtsp.RtspMediaSource
import androidx.media3.exoplayer.source.DefaultMediaSourceFactory
import androidx.media3.exoplayer.source.MediaSource
import androidx.media3.exoplayer.source.ProgressiveMediaSource
import androidx.media3.exoplayer.upstream.DefaultBandwidthMeter
import androidx.media3.ui.AspectRatioFrameLayout
import androidx.media3.ui.PlayerView
import io.flutter.plugin.common.EventChannel
import kotlin.math.max
import kotlin.math.min

@OptIn(UnstableApi::class)
class PlayerController(private val appContext: Context) {

    private val mainHandler = Handler(Looper.getMainLooper())
    private var eventSink: EventChannel.EventSink? = null

    private var player: ExoPlayer? = null
    private var bandwidthMeter: DefaultBandwidthMeter? = null
    private var attachedView: PlayerView? = null
    private var currentResizeMode: Int = AspectRatioFrameLayout.RESIZE_MODE_FIT

    // Current media session parameters
    private var currentUrl: String? = null
    private var currentType: String = "auto"
    private var currentAutoPlay: Boolean = true
    private var currentMinBufferMs: Int = 15_000
    private var currentMaxBufferMs: Int = 50_000
    private var currentPreferHardwareDecoder: Boolean = true
    private var currentVolume: Float = 1.0f
    private var isMuted: Boolean = false

    // Lifecycle resume state
    private var pausedByLifecycle: Boolean = false
    private var resumePositionMs: Long = C.TIME_UNSET
    private var wasPlayingBeforePause: Boolean = false
    private var wasLiveBeforePause: Boolean = false

    // Reconnect policy & state
    private var maxReconnectAttempts: Int = 3
    private var reconnectDelaysMs: List<Long> = listOf(2_000L, 5_000L, 10_000L)
    private var currentReconnectAttempt: Int = 0
    private var reconnectRunnable: Runnable? = null

    // Continuous session stats (preserved across reconnects)
    private var loadCommandRealtimeMs: Long = 0L
    private var firstFrameRecorded: Boolean = false
    private var startupMs: Long? = null
    private var bufferCount: Int = 0
    private var totalBufferDurationMs: Long = 0L
    private var bufferingStartRealtimeMs: Long? = null
    private var totalDroppedFrames: Long = 0L
    private var lastErrorMap: Map<String, Any?>? = null

    // 1 Hz rendered FPS window tracking
    private var framesInWindow: Long = 0L
    private var lastStatsRealtimeMs: Long = 0L

    private val statsTicker = object : Runnable {
        override fun run() {
            if (player != null) {
                emitStats()
                mainHandler.postDelayed(this, 1_000L)
            }
        }
    }

    private val playerListener = object : Player.Listener {
        override fun onPlaybackStateChanged(playbackState: Int) {
            handleBufferingTransition(playbackState)
            if (playbackState == Player.STATE_READY) {
                currentReconnectAttempt = 0
                cancelReconnectTimer()
            }
            emitState()
        }

        override fun onIsPlayingChanged(isPlaying: Boolean) {
            emitState()
        }

        override fun onTracksChanged(tracks: Tracks) {
            emitTracks(tracks)
        }

        override fun onPlayerError(error: PlaybackException) {
            handlePlayerError(error)
        }
    }

    private val analyticsListener = object : AnalyticsListener {
        override fun onRenderedFirstFrame(
            eventTime: AnalyticsListener.EventTime,
            output: Any,
            renderTimeMs: Long
        ) {
            if (!firstFrameRecorded && loadCommandRealtimeMs > 0L) {
                val elapsed = max(0L, SystemClock.elapsedRealtime() - loadCommandRealtimeMs)
                startupMs = elapsed
                firstFrameRecorded = true
                sendEvent(
                    mapOf(
                        "type" to "firstFrame",
                        "startupMs" to elapsed
                    )
                )
            }
        }

        override fun onDroppedVideoFrames(
            eventTime: AnalyticsListener.EventTime,
            droppedFrames: Int,
            elapsedMs: Long
        ) {
            if (droppedFrames > 0) {
                totalDroppedFrames += droppedFrames
            }
        }

        override fun onVideoFrameProcessingOffset(
            eventTime: AnalyticsListener.EventTime,
            totalProcessingOffsetUs: Long,
            frameCount: Int
        ) {
            if (frameCount > 0) {
                framesInWindow += frameCount
            }
        }
    }

    fun setEventSink(sink: EventChannel.EventSink?) {
        eventSink = sink
        if (sink != null && player != null) {
            emitState()
            emitStats()
            player?.currentTracks?.let { emitTracks(it) }
        }
    }

    fun attachView(view: PlayerView) {
        attachedView?.player = null
        attachedView = view
        view.resizeMode = currentResizeMode
        view.player = player
    }

    fun detachView(view: PlayerView) {
        if (attachedView === view) {
            view.player = null
            attachedView = null
        }
    }

    fun load(
        url: String,
        type: String,
        autoPlay: Boolean,
        minBufferMs: Int?,
        maxBufferMs: Int?,
        preferHardwareDecoder: Boolean?,
        startPositionMs: Long?
    ) {
        cancelReconnectTimer()
        pausedByLifecycle = false

        currentUrl = url
        currentType = type.lowercase()
        currentAutoPlay = autoPlay
        currentMinBufferMs = (minBufferMs ?: currentMinBufferMs).coerceIn(2_000, 120_000)
        currentMaxBufferMs = (maxBufferMs ?: currentMaxBufferMs).coerceIn(currentMinBufferMs, 180_000)
        currentPreferHardwareDecoder = preferHardwareDecoder ?: currentPreferHardwareDecoder

        resetSessionStats()
        currentReconnectAttempt = 0

        prepareAndStart(startPositionMs ?: C.TIME_UNSET, autoPlay)
    }

    private fun prepareAndStart(startPositionMs: Long, autoPlay: Boolean) {
        val url = currentUrl ?: return

        releasePlayerOnly()

        val bm = DefaultBandwidthMeter.Builder(appContext).build()
        bandwidthMeter = bm

        val playbackBufferMs = min(2_500, currentMinBufferMs)
        val rebufferMs = min(5_000, currentMinBufferMs)
        val loadControl = DefaultLoadControl.Builder()
            .setBufferDurationsMs(
                currentMinBufferMs,
                currentMaxBufferMs,
                playbackBufferMs,
                rebufferMs
            )
            .build()

        val renderersFactory = DefaultRenderersFactory(appContext)
            .setEnableDecoderFallback(true)
            .setMediaCodecSelector(buildMediaCodecSelector(currentPreferHardwareDecoder))

        val exo = ExoPlayer.Builder(appContext, renderersFactory)
            .setLoadControl(loadControl)
            .setBandwidthMeter(bm)
            .build()

        exo.addListener(playerListener)
        exo.addAnalyticsListener(analyticsListener)
        exo.volume = if (isMuted) 0f else currentVolume

        player = exo
        attachedView?.let { view ->
            view.resizeMode = currentResizeMode
            view.player = exo
        }

        val mediaSource = createMediaSource(url, currentType)
        if (startPositionMs != C.TIME_UNSET && startPositionMs > 0L) {
            exo.setMediaSource(mediaSource, startPositionMs)
        } else {
            exo.setMediaSource(mediaSource)
        }
        exo.playWhenReady = autoPlay
        exo.prepare()

        lastStatsRealtimeMs = SystemClock.elapsedRealtime()
        framesInWindow = 0L
        startStatsTicker()
        emitState()
    }

    private fun buildMediaCodecSelector(preferHardware: Boolean): MediaCodecSelector {
        if (preferHardware) {
            return MediaCodecSelector.DEFAULT
        }
        return MediaCodecSelector { mimeType, requiresSecureDecoder, requiresTunnelingDecoder ->
            val decoders = MediaCodecSelector.DEFAULT.getDecoderInfos(
                mimeType,
                requiresSecureDecoder,
                requiresTunnelingDecoder
            )
            // Sort software decoders before hardware decoders
            decoders.sortedBy { if (it.hardwareAccelerated) 1 else 0 }
        }
    }

    private fun createMediaSource(url: String, type: String): MediaSource {
        val mediaItem = MediaItem.fromUri(Uri.parse(url))
        val effectiveType = if (type == "auto") detectProtocol(url) else type
        val dataSourceFactory = DefaultDataSource.Factory(appContext)

        return when (effectiveType) {
            "hls" -> HlsMediaSource.Factory(dataSourceFactory).createMediaSource(mediaItem)
            "dash" -> DashMediaSource.Factory(dataSourceFactory).createMediaSource(mediaItem)
            "rtsp" -> RtspMediaSource.Factory()
                // Use UDP first (required by VLC RTSP server which rejects TCP with 461),
                // and let Media3 automatically fall back to RTP-over-TCP when UDP is blocked by NAT.
                .setForceUseRtpTcp(false)
                .setTimeoutMs(4_000L)
                .createMediaSource(mediaItem)
            "mp4" -> ProgressiveMediaSource.Factory(dataSourceFactory).createMediaSource(mediaItem)
            else -> DefaultMediaSourceFactory(dataSourceFactory).createMediaSource(mediaItem)
        }
    }

    private fun detectProtocol(url: String): String {
        val lower = url.trim().lowercase()
        val pathOnly = lower.substringBefore('?').substringBefore('#')
        return when {
            lower.startsWith("rtsp://") || lower.startsWith("rtsps://") -> "rtsp"
            pathOnly.endsWith(".m3u8") -> "hls"
            pathOnly.endsWith(".mpd") -> "dash"
            pathOnly.endsWith(".mp4") || pathOnly.endsWith(".m4v") ||
                pathOnly.endsWith(".mkv") || pathOnly.endsWith(".webm") -> "mp4"
            else -> "auto"
        }
    }

    fun play() {
        player?.let {
            if (it.playbackState == Player.STATE_ENDED) {
                it.seekTo(0)
            }
            it.playWhenReady = true
            it.play()
        }
    }

    fun pause() {
        player?.let {
            it.playWhenReady = false
            it.pause()
        }
    }

    fun stop() {
        cancelReconnectTimer()
        pausedByLifecycle = false
        stopStatsTicker()
        player?.stop()
        emitState()
    }

    fun seekTo(positionMs: Long) {
        val exo = player ?: return
        if (exo.isCurrentMediaItemLive) return
        exo.seekTo(max(0L, positionMs))
        emitState()
    }

    fun setVolume(volume: Float) {
        currentVolume = volume.coerceIn(0f, 1f)
        if (!isMuted) {
            player?.volume = currentVolume
        }
    }

    fun setMuted(muted: Boolean) {
        isMuted = muted
        player?.volume = if (isMuted) 0f else currentVolume
    }

    fun setResizeMode(mode: String) {
        currentResizeMode = when (mode.lowercase()) {
            "fill" -> AspectRatioFrameLayout.RESIZE_MODE_ZOOM
            "stretch" -> AspectRatioFrameLayout.RESIZE_MODE_FILL
            else -> AspectRatioFrameLayout.RESIZE_MODE_FIT
        }
        attachedView?.resizeMode = currentResizeMode
    }

    fun selectTrack(groupIndex: Int, trackIndex: Int) {
        val exo = player ?: return
        val groups = exo.currentTracks.groups
        if (groupIndex < 0 || groupIndex >= groups.size) return

        val group = groups[groupIndex]
        val builder = exo.trackSelectionParameters.buildUpon()
        if (trackIndex < 0) {
            builder.clearOverridesOfType(group.type)
            if (group.type == C.TRACK_TYPE_TEXT) {
                builder.setTrackTypeDisabled(C.TRACK_TYPE_TEXT, true)
            }
        } else if (trackIndex < group.length) {
            builder.setTrackTypeDisabled(group.type, false)
            builder.setOverrideForType(
                TrackSelectionOverride(group.mediaTrackGroup, trackIndex)
            )
        }
        exo.trackSelectionParameters = builder.build()
    }

    fun setReconnectPolicy(maxAttempts: Int, delaysMs: List<Long>) {
        maxReconnectAttempts = maxAttempts.coerceIn(0, 10)
        if (delaysMs.isNotEmpty()) {
            reconnectDelaysMs = delaysMs.map { it.coerceIn(500L, 60_000L) }
        }
    }

    fun cancelReconnect() {
        cancelReconnectTimer()
        emitState()
    }

    fun onAppPaused(keepAudio: Boolean) {
        val exo = player ?: return
        if (keepAudio) return

        wasPlayingBeforePause = exo.playWhenReady || exo.isPlaying
        wasLiveBeforePause = exo.isCurrentMediaItemLive
        resumePositionMs = if (wasLiveBeforePause) C.TIME_UNSET else max(0L, exo.currentPosition)
        pausedByLifecycle = true

        cancelReconnectTimer()
        stopStatsTicker()
        releasePlayerOnly()
        emitState()
    }

    fun onAppResumed() {
        if (!pausedByLifecycle) return
        pausedByLifecycle = false
        if (currentUrl == null) return

        val startPos = if (wasLiveBeforePause) C.TIME_UNSET else resumePositionMs
        prepareAndStart(startPos, wasPlayingBeforePause)
    }

    fun dispose() {
        cancelReconnectTimer()
        stopStatsTicker()
        pausedByLifecycle = false
        currentUrl = null
        releasePlayerOnly()
    }

    private fun releasePlayerOnly() {
        finalizeActiveBuffering()
        attachedView?.player = null
        player?.removeListener(playerListener)
        player?.removeAnalyticsListener(analyticsListener)
        player?.release()
        player = null
        bandwidthMeter = null
    }

    private fun resetSessionStats() {
        loadCommandRealtimeMs = SystemClock.elapsedRealtime()
        firstFrameRecorded = false
        startupMs = null
        bufferCount = 0
        totalBufferDurationMs = 0L
        bufferingStartRealtimeMs = null
        totalDroppedFrames = 0L
        lastErrorMap = null
        framesInWindow = 0L
        lastStatsRealtimeMs = SystemClock.elapsedRealtime()
    }

    private fun handleBufferingTransition(playbackState: Int) {
        if (playbackState == Player.STATE_BUFFERING) {
            if (bufferingStartRealtimeMs == null) {
                bufferCount += 1
                bufferingStartRealtimeMs = SystemClock.elapsedRealtime()
            }
        } else {
            finalizeActiveBuffering()
        }
    }

    private fun finalizeActiveBuffering() {
        val start = bufferingStartRealtimeMs ?: return
        val delta = max(0L, SystemClock.elapsedRealtime() - start)
        totalBufferDurationMs += delta
        bufferingStartRealtimeMs = null
    }

    private fun handlePlayerError(error: PlaybackException) {
        finalizeActiveBuffering()
        val classified = ErrorClassifier.classify(error)
        val nowEpochMs = System.currentTimeMillis()
        val willRetry = classified.retryable &&
            currentUrl != null &&
            currentReconnectAttempt < maxReconnectAttempts

        val nextAttempt = if (willRetry) currentReconnectAttempt + 1 else currentReconnectAttempt

        val errPayload = mapOf(
            "category" to classified.category,
            "code" to classified.code,
            "message" to classified.message,
            "timestampMs" to nowEpochMs
        )
        lastErrorMap = errPayload

        sendEvent(
            mapOf(
                "type" to "error",
                "category" to classified.category,
                "code" to classified.code,
                "message" to classified.message,
                "willRetry" to willRetry,
                "attempt" to nextAttempt,
                "timestampMs" to nowEpochMs
            )
        )

        if (willRetry) {
            scheduleReconnect()
        } else {
            emitStats()
        }
    }

    private fun scheduleReconnect() {
        cancelReconnectTimer()
        currentReconnectAttempt += 1
        val delayIndex = min(currentReconnectAttempt - 1, reconnectDelaysMs.lastIndex)
        val delayMs = reconnectDelaysMs[delayIndex]

        sendEvent(
            mapOf(
                "type" to "reconnecting",
                "attempt" to currentReconnectAttempt,
                "maxAttempts" to maxReconnectAttempts,
                "nextDelayMs" to delayMs
            )
        )

        val task = Runnable {
            reconnectRunnable = null
            val exo = player
            val resumePos = if (exo != null && !exo.isCurrentMediaItemLive) {
                max(0L, exo.currentPosition)
            } else {
                C.TIME_UNSET
            }
            // Keep continuous session stats (do NOT reset stats on reconnect)
            prepareAndStart(resumePos, true)
        }
        reconnectRunnable = task
        mainHandler.postDelayed(task, delayMs)
    }

    private fun cancelReconnectTimer() {
        reconnectRunnable?.let { mainHandler.removeCallbacks(it) }
        reconnectRunnable = null
    }

    private fun startStatsTicker() {
        stopStatsTicker()
        mainHandler.postDelayed(statsTicker, 1_000L)
    }

    private fun stopStatsTicker() {
        mainHandler.removeCallbacks(statsTicker)
    }

    private fun mapStateString(exo: ExoPlayer?): String {
        return when (exo?.playbackState) {
            Player.STATE_BUFFERING -> "buffering"
            Player.STATE_READY -> "ready"
            Player.STATE_ENDED -> "ended"
            else -> "idle"
        }
    }

    private fun emitState() {
        val exo = player
        val isLive = exo?.isCurrentMediaItemLive ?: false
        val duration = exo?.duration?.takeIf { it != C.TIME_UNSET && it >= 0L }
        val position = exo?.currentPosition?.takeIf { it >= 0L }
        val liveOffset = if (isLive && exo != null) {
            exo.currentLiveOffset.takeIf { it != C.TIME_UNSET && it >= 0L }
        } else {
            null
        }

        sendEvent(
            mapOf(
                "type" to "state",
                "state" to mapStateString(exo),
                "isPlaying" to (exo?.isPlaying ?: false),
                "isLive" to isLive,
                "positionMs" to position,
                "durationMs" to duration,
                "liveOffsetMs" to liveOffset
            )
        )
    }

    private fun emitStats() {
        val exo = player ?: return
        val now = SystemClock.elapsedRealtime()
        val windowMs = max(1L, now - lastStatsRealtimeMs)
        val renderedFps: Double? = if (framesInWindow > 0L) {
            (framesInWindow * 1000.0) / windowMs.toDouble()
        } else {
            null
        }
        framesInWindow = 0L
        lastStatsRealtimeMs = now

        val videoFormat = exo.videoFormat
        val audioFormat = exo.audioFormat

        val videoWidth = videoFormat?.width?.takeIf { it > 0 }
        val videoHeight = videoFormat?.height?.takeIf { it > 0 }
        val videoFrameRate = videoFormat?.frameRate?.takeIf { it > 0f }?.toDouble()
        val videoCodec = videoFormat?.codecs?.takeIf { it.isNotBlank() }
            ?: videoFormat?.sampleMimeType?.takeIf { it.isNotBlank() }
        val videoBitrate = videoFormat?.bitrate?.takeIf { it > 0 }

        val audioCodec = audioFormat?.codecs?.takeIf { it.isNotBlank() }
            ?: audioFormat?.sampleMimeType?.takeIf { it.isNotBlank() }
        val audioSampleRate = audioFormat?.sampleRate?.takeIf { it > 0 }
        val audioChannelCount = audioFormat?.channelCount?.takeIf { it > 0 }

        val isLive = exo.isCurrentMediaItemLive
        val duration = exo.duration.takeIf { it != C.TIME_UNSET && it >= 0L }
        val position = exo.currentPosition.takeIf { it >= 0L }
        val liveOffset = if (isLive) {
            exo.currentLiveOffset.takeIf { it != C.TIME_UNSET && it >= 0L }
        } else {
            null
        }

        val rawBufferedPos = exo.bufferedPosition
        val rawCurrentPos = exo.currentPosition
        val bufferedDurationMs: Long? = if (
            rawBufferedPos == C.TIME_UNSET ||
            rawBufferedPos == C.TIME_END_OF_SOURCE ||
            rawBufferedPos < 0L ||
            rawCurrentPos == C.TIME_UNSET ||
            rawCurrentPos == C.TIME_END_OF_SOURCE ||
            rawCurrentPos < 0L ||
            exo.playbackState == Player.STATE_ENDED
        ) {
            null
        } else {
            val ahead = rawBufferedPos - rawCurrentPos
            if (ahead in 0L..86_400_000L) ahead else null
        }
        val activeBufferDelta = bufferingStartRealtimeMs?.let { max(0L, now - it) } ?: 0L
        val currentTotalBufferMs = totalBufferDurationMs + activeBufferDelta

        val estimatedBandwidthBps = bandwidthMeter?.bitrateEstimate?.takeIf { it > 0L }
        val protocol = if (currentType == "auto") {
            detectProtocol(currentUrl.orEmpty())
        } else {
            currentType
        }

        sendEvent(
            mapOf(
                "type" to "stats",
                "protocol" to protocol,
                "url" to UrlSanitizer.sanitize(currentUrl),
                "state" to mapStateString(exo),
                "isPlaying" to exo.isPlaying,
                "isLive" to isLive,
                "positionMs" to position,
                "durationMs" to duration,
                "liveOffsetMs" to liveOffset,
                "videoWidth" to videoWidth,
                "videoHeight" to videoHeight,
                "videoFrameRate" to videoFrameRate,
                "videoCodec" to videoCodec,
                "videoBitrate" to videoBitrate,
                "audioCodec" to audioCodec,
                "audioSampleRate" to audioSampleRate,
                "audioChannelCount" to audioChannelCount,
                "bufferedDurationMs" to bufferedDurationMs,
                "bufferCount" to bufferCount,
                "totalBufferDurationMs" to currentTotalBufferMs,
                "startupMs" to startupMs,
                "droppedFrames" to totalDroppedFrames,
                "renderedFps" to renderedFps,
                "estimatedBandwidthBps" to estimatedBandwidthBps,
                "lastError" to lastErrorMap
            )
        )
    }

    private fun emitTracks(tracks: Tracks) {
        val groupsPayload = mutableListOf<Map<String, Any?>>()
        tracks.groups.forEachIndexed { groupIndex, group ->
            val trackTypeStr = when (group.type) {
                C.TRACK_TYPE_AUDIO -> "audio"
                C.TRACK_TYPE_TEXT -> "text"
                C.TRACK_TYPE_VIDEO -> "video"
                else -> return@forEachIndexed
            }

            val tracksPayload = mutableListOf<Map<String, Any?>>()
            for (i in 0 until group.length) {
                val format = group.getTrackFormat(i)
                val label = format.label?.takeIf { it.isNotBlank() }
                    ?: buildTrackLabel(trackTypeStr, format.language, format.codecs, format.channelCount, i)
                tracksPayload.add(
                    mapOf(
                        "trackIndex" to i,
                        "label" to label,
                        "language" to format.language,
                        "codecs" to (format.codecs ?: format.sampleMimeType),
                        "selected" to group.isTrackSelected(i),
                        "supported" to group.isTrackSupported(i)
                    )
                )
            }

            groupsPayload.add(
                mapOf(
                    "groupIndex" to groupIndex,
                    "trackType" to trackTypeStr,
                    "tracks" to tracksPayload
                )
            )
        }

        sendEvent(
            mapOf(
                "type" to "tracks",
                "groups" to groupsPayload
            )
        )
    }

    private fun buildTrackLabel(
        type: String,
        language: String?,
        codecs: String?,
        channels: Int,
        index: Int
    ): String {
        val parts = mutableListOf<String>()
        if (!language.isNullOrBlank() && language != "und") {
            parts.add(language.uppercase())
        } else {
            parts.add("${type.replaceFirstChar { it.uppercase() }} #${index + 1}")
        }
        if (channels > 0 && type == "audio") {
            parts.add("${channels}ch")
        }
        if (!codecs.isNullOrBlank()) {
            parts.add(codecs)
        }
        return parts.joinToString(" · ")
    }

    private fun sendEvent(payload: Map<String, Any?>) {
        if (Looper.myLooper() == Looper.getMainLooper()) {
            eventSink?.success(payload)
        } else {
            mainHandler.post { eventSink?.success(payload) }
        }
    }
}
