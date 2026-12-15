package com.streamprobe.streamprobe

import android.content.Context
import android.view.LayoutInflater
import android.view.View
import androidx.media3.ui.PlayerView
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory

class PlayerPlatformView(
    context: Context,
    private val controller: PlayerController
) : PlatformView {

    private val playerView: PlayerView = LayoutInflater.from(context)
        .inflate(R.layout.streamprobe_player_view, null) as PlayerView

    init {
        controller.attachView(playerView)
    }

    override fun getView(): View = playerView

    override fun dispose() {
        controller.detachView(playerView)
    }
}

class PlayerViewFactory(
    private val controller: PlayerController
) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {

    override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
        return PlayerPlatformView(context, controller)
    }
}
