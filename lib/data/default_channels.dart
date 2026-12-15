import '../models/channel.dart';
import '../models/stream_type.dart';

/// Built-in public test streams (no private/customer credentials).
List<Channel> buildDefaultChannels() => const [
      Channel(
        id: 'builtin-hls-mux',
        name: 'Mux Big Buck Bunny (HLS)',
        url: 'https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8',
        type: StreamType.hls,
        group: 'Public Test Streams',
        isBuiltIn: true,
        notes: 'Adaptive HLS multi-bitrate public test stream.',
      ),
      Channel(
        id: 'builtin-hls-apple',
        name: 'Apple BipBop Advanced (HLS)',
        url:
            'https://devstreaming-cdn.apple.com/videos/streaming/examples/img_bipbop_adv_example_fmp4/master.m3u8',
        type: StreamType.hls,
        group: 'Public Test Streams',
        isBuiltIn: true,
        notes: 'fMP4 HLS with multiple audio & subtitle tracks.',
      ),
      Channel(
        id: 'builtin-dash-bbb',
        name: 'DASH-IF Big Buck Bunny (DASH)',
        url: 'https://dash.akamaized.net/akamai/bbb_30fps/bbb_30fps.mpd',
        type: StreamType.dash,
        group: 'Public Test Streams',
        isBuiltIn: true,
        notes: 'Public MPEG-DASH reference manifest.',
      ),
      Channel(
        id: 'builtin-mp4-xgplayer',
        name: 'xgplayer Demo 720p (MP4)',
        url:
            'https://sf1-cdn-tos.huoshanstatic.com/obj/media-fe/xgplayer_doc_video/mp4/xgplayer-demo-720p.mp4',
        type: StreamType.mp4,
        group: 'Public Test Streams',
        isBuiltIn: true,
        notes: 'Progressive 720p MP4 public sample (CN & global friendly).',
      ),
      Channel(
        id: 'builtin-mp4-bbb',
        name: 'Big Buck Bunny 720p (MP4 - Global)',
        url:
            'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4',
        type: StreamType.mp4,
        group: 'Public Test Streams',
        isBuiltIn: true,
        notes: 'Progressive 720p MP4 public sample (Google Cloud Storage).',
      ),
      Channel(
        id: 'builtin-rtsp-wowza',
        name: 'Wowza Public Live (RTSP - Global)',
        url:
            'rtsp://9627b0bf2a7b.entrypoint.cloud.wowza.com:1935/app-p5260J38/66abe4b9_stream1',
        type: StreamType.rtsp,
        group: 'RTSP',
        isBuiltIn: true,
        notes: 'Public Wowza Cloud RTSP live test stream (H.264 864x480@30fps, global access).',
      ),
      Channel(
        id: 'builtin-rtsp-local',
        name: 'Local LAN RTSP (Edit Host)',
        url: 'rtsp://192.168.1.100:8554/live',
        type: StreamType.rtsp,
        group: 'RTSP',
        isBuiltIn: true,
        notes:
            'Edit with your local LAN MediaMTX / FFmpeg / VLC RTSP address (recommended in CN & for reconnect testing).',
      ),
    ];
