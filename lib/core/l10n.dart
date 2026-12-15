class AppStrings {
  const AppStrings(this.isZh);

  final bool isZh;

  String t(String en, String zh) => isZh ? zh : en;

  String get appTitle => 'StreamProbe';
  String get searchHint => t('Search channels or URLs...', '搜索频道名称或地址...');
  String get favorites => t('Favorites', '收藏');
  String get recentlyPlayed => t('Recently Played', '最近播放');
  String get allChannels => t('All Channels', '全部频道');
  String get addStream => t('Add Stream', '添加地址');
  String get importM3u => t('Import M3U', '导入 M3U');
  String get settings => t('Settings', '设置');
  String get edit => t('Edit', '编辑');
  String get delete => t('Delete', '删除');
  String get copyUrl => t('Copy URL', '复制地址');
  String get copyMaskedUrl => t('Copy Sanitized URL', '复制脱敏地址');
  String get favorite => t('Favorite', '收藏');
  String get unfavorite => t('Remove Favorite', '取消收藏');
  String get copied => t('Copied to clipboard', '已复制到剪贴板');
  String get noChannels => t('No channels match your filter.', '没有匹配的频道。');
  String get play => t('Play', '播放');
  String get pause => t('Pause', '暂停');
  String get retry => t('Retry', '重试');
  String get cancel => t('Cancel', '取消');
  String get save => t('Save', '保存');
  String get testPlay => t('Test Play', '测试播放');
  String get diagnostics => t('Diagnostics', '诊断面板');
  String get copyDiagnostics => t('Copy Diagnostics', '复制诊断信息');
  String get tracks => t('Tracks', '音轨 / 字幕');
  String get audioTracks => t('Audio Tracks', '音轨');
  String get subtitleTracks => t('Subtitles', '字幕');
  String get disableSubtitles => t('Off', '关闭字幕');
  String get noTracksAvailable => t('No selectable tracks reported yet.', '暂无可选轨道信息。');
  String get live => 'LIVE';
  String get fit => t('Fit', '适应');
  String get fill => t('Fill', '填充');
  String get stretch => t('Stretch', '拉伸');
  String get fullscreen => t('Fullscreen', '全屏');
  String get exitFullscreen => t('Exit Fullscreen', '退出全屏');
  String get nextPlaybackNote => t('Takes effect on next playback', '改动后下次播放生效');
}
