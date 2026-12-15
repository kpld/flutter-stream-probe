enum StreamType {
  auto('auto', 'Auto'),
  hls('hls', 'HLS'),
  dash('dash', 'DASH'),
  rtsp('rtsp', 'RTSP'),
  mp4('mp4', 'MP4');

  const StreamType(this.wireValue, this.label);

  final String wireValue;
  final String label;

  static StreamType fromWire(String? value) {
    final normalized = value?.trim().toLowerCase();
    for (final type in StreamType.values) {
      if (type.wireValue == normalized) {
        return type;
      }
    }
    return StreamType.auto;
  }
}
