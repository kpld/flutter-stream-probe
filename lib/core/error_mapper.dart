class ErrorPresentation {
  const ErrorPresentation({
    required this.category,
    required this.title,
    required this.hint,
  });

  final String category;
  final String title;
  final String hint;
}

class ErrorMapper {
  static ErrorPresentation describe(String category, {bool zh = false}) {
    switch (category.trim().toLowerCase()) {
      case 'network_unreachable':
        return ErrorPresentation(
          category: 'network_unreachable',
          title: zh ? '网络不可达' : 'Network Unreachable',
          hint: zh
              ? '请检查网络连接、DNS 或流地址主机是否可达。'
              : 'Check network connectivity, host reachability, or cleartext/firewall rules.',
        );
      case 'http_404':
        return ErrorPresentation(
          category: 'http_404',
          title: zh ? '资源不存在 (404)' : 'Stream Not Found (404)',
          hint: zh
              ? '服务器返回 404，请确认流地址路径或令牌是否有效。'
              : 'The server returned HTTP 404. Verify the stream URL or token.',
        );
      case 'unsupported_format':
        return ErrorPresentation(
          category: 'unsupported_format',
          title: zh ? '格式不支持' : 'Unsupported Format',
          hint: zh
              ? '封装或清单格式无法解析，请确认协议类型（HLS/DASH/RTSP/MP4）。'
              : 'Manifest or container could not be parsed. Verify protocol type.',
        );
      case 'decoder_error':
        return ErrorPresentation(
          category: 'decoder_error',
          title: zh ? '解码失败' : 'Decoder Error',
          hint: zh
              ? '设备解码器初始化或解码失败，可尝试在设置中关闭硬件解码优先。'
              : 'Media codec failed to initialize or decode. Try disabling hardware decoder preference in Settings.',
        );
      case 'timeout':
        return ErrorPresentation(
          category: 'timeout',
          title: zh ? '连接超时' : 'Connection Timeout',
          hint: zh
              ? '拉流响应超时，服务端可能过载或端口受阻。'
              : 'Timed out waiting for stream data. The server may be unreachable or slow.',
        );
      default:
        return ErrorPresentation(
          category: 'unknown',
          title: zh ? '未知播放错误' : 'Unknown Playback Error',
          hint: zh
              ? '播放器发生未分类错误，可复制原始错误码排查。'
              : 'An unclassified playback error occurred. Copy the raw error code for diagnosis.',
        );
    }
  }
}
