package com.streamprobe.streamprobe

import androidx.annotation.OptIn
import androidx.media3.common.PlaybackException
import androidx.media3.common.util.UnstableApi
import androidx.media3.datasource.HttpDataSource
import java.net.SocketTimeoutException
import java.net.UnknownHostException

data class ClassifiedError(
    val category: String,
    val code: String,
    val message: String,
    val retryable: Boolean
)

object ErrorClassifier {
    @OptIn(UnstableApi::class)
    fun classify(error: PlaybackException): ClassifiedError {
        val codeName = PlaybackException.getErrorCodeName(error.errorCode)
        val rawCode = "$codeName (${error.errorCode})"
        val cause = error.cause

        val category = when {
            cause is HttpDataSource.InvalidResponseCodeException && cause.responseCode == 404 ->
                "http_404"
            error.errorCode == PlaybackException.ERROR_CODE_IO_BAD_HTTP_STATUS &&
                (cause as? HttpDataSource.InvalidResponseCodeException)?.responseCode == 404 ->
                "http_404"
            error.errorCode == PlaybackException.ERROR_CODE_IO_NETWORK_CONNECTION_TIMEOUT ||
                error.errorCode == PlaybackException.ERROR_CODE_TIMEOUT ||
                cause is SocketTimeoutException ->
                "timeout"
            error.errorCode == PlaybackException.ERROR_CODE_IO_NETWORK_CONNECTION_FAILED ||
                error.errorCode == PlaybackException.ERROR_CODE_IO_CLEARTEXT_NOT_PERMITTED ||
                error.errorCode == PlaybackException.ERROR_CODE_IO_UNSPECIFIED ||
                cause is UnknownHostException ->
                "network_unreachable"
            error.errorCode in PlaybackException.ERROR_CODE_PARSING_CONTAINER_MALFORMED..PlaybackException.ERROR_CODE_PARSING_MANIFEST_UNSUPPORTED ->
                "unsupported_format"
            error.errorCode in PlaybackException.ERROR_CODE_DECODER_INIT_FAILED..PlaybackException.ERROR_CODE_DECODING_FORMAT_UNSUPPORTED ||
                error.errorCode == PlaybackException.ERROR_CODE_AUDIO_TRACK_INIT_FAILED ||
                error.errorCode == PlaybackException.ERROR_CODE_AUDIO_TRACK_WRITE_FAILED ->
                "decoder_error"
            else -> "unknown"
        }

        val retryable = when (category) {
            "network_unreachable", "timeout", "unknown" -> true
            "http_404", "unsupported_format", "decoder_error" -> false
            else -> false
        }

        val cleanMessage = UrlSanitizer.sanitize(error.message ?: cause?.message ?: codeName)
        return ClassifiedError(
            category = category,
            code = rawCode,
            message = cleanMessage,
            retryable = retryable
        )
    }
}
