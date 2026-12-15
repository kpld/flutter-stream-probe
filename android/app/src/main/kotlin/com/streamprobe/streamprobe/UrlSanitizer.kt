package com.streamprobe.streamprobe

object UrlSanitizer {
    private val CREDENTIALS_REGEX = Regex("^([a-zA-Z][a-zA-Z0-9+.-]*://)([^/@\\s]+)@(.+)$")

    fun sanitize(rawUrl: String?): String {
        if (rawUrl.isNullOrBlank()) return ""
        val match = CREDENTIALS_REGEX.matchEntire(rawUrl.trim()) ?: return rawUrl
        val scheme = match.groupValues[1]
        val userInfo = match.groupValues[2]
        val remainder = match.groupValues[3]
        val maskedUserInfo = if (userInfo.contains(':')) "***:***" else "***"
        return "$scheme$maskedUserInfo@$remainder"
    }
}
