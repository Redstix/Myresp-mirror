import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

enum VoicePlaybackStatus { idle, loading, playing, error }

abstract class VoiceMessagePlayer extends ChangeNotifier {
  String? get activeId;
  VoicePlaybackStatus get status;
  Duration get position;
  Duration get duration;
  String get errorMessage;

  bool isActive(String id) => activeId == id;

  Future<void> toggle({required String id, required String url});

  Future<void> stop();
}

class PlatformVoiceMessagePlayer extends VoiceMessagePlayer {
  PlatformVoiceMessagePlayer._({AudioPlayer? audioPlayer})
    : _audioPlayer = audioPlayer ?? AudioPlayer() {
    _stateSub = _audioPlayer.onPlayerStateChanged.listen(_handleStateChanged);
    _durationSub = _audioPlayer.onDurationChanged.listen((duration) {
      _duration = duration;
      notifyListeners();
    });
    _positionSub = _audioPlayer.onPositionChanged.listen((position) {
      _position = position;
      notifyListeners();
    });
    _completeSub = _audioPlayer.onPlayerComplete.listen((_) {
      _resetPlayback();
    });
  }

  static final PlatformVoiceMessagePlayer instance =
      PlatformVoiceMessagePlayer._();

  final AudioPlayer _audioPlayer;
  late final StreamSubscription<PlayerState> _stateSub;
  late final StreamSubscription<Duration> _durationSub;
  late final StreamSubscription<Duration> _positionSub;
  late final StreamSubscription<void> _completeSub;

  String? _activeId;
  VoicePlaybackStatus _status = VoicePlaybackStatus.idle;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  String _errorMessage = '';

  @override
  String? get activeId => _activeId;

  @override
  VoicePlaybackStatus get status => _status;

  @override
  Duration get position => _position;

  @override
  Duration get duration => _duration;

  @override
  String get errorMessage => _errorMessage;

  @override
  Future<void> toggle({required String id, required String url}) async {
    final sourceUrl = url.trim();
    if (sourceUrl.isEmpty) {
      _activeId = id;
      _status = VoicePlaybackStatus.error;
      _errorMessage = '语音文件地址为空';
      notifyListeners();
      return;
    }

    if (_activeId == id &&
        (_status == VoicePlaybackStatus.loading ||
            _status == VoicePlaybackStatus.playing)) {
      await stop();
      return;
    }

    await _audioPlayer.stop();
    _activeId = id;
    _status = VoicePlaybackStatus.loading;
    _position = Duration.zero;
    _duration = Duration.zero;
    _errorMessage = '';
    notifyListeners();

    try {
      await _audioPlayer.play(_sourceFor(sourceUrl));
    } catch (_) {
      if (_activeId != id) return;
      _status = VoicePlaybackStatus.error;
      _errorMessage = '语音播放失败';
      notifyListeners();
    }
  }

  @override
  Future<void> stop() async {
    await _audioPlayer.stop();
    _resetPlayback();
  }

  @override
  void dispose() {
    unawaited(_stateSub.cancel());
    unawaited(_durationSub.cancel());
    unawaited(_positionSub.cancel());
    unawaited(_completeSub.cancel());
    unawaited(_audioPlayer.dispose());
    super.dispose();
  }

  void _handleStateChanged(PlayerState state) {
    if (_activeId == null) return;
    switch (state) {
      case PlayerState.playing:
        _status = VoicePlaybackStatus.playing;
      case PlayerState.completed:
      case PlayerState.stopped:
        _status = VoicePlaybackStatus.idle;
      case PlayerState.paused:
        _status = VoicePlaybackStatus.idle;
      case PlayerState.disposed:
        return;
    }
    notifyListeners();
  }

  void _resetPlayback() {
    _activeId = null;
    _status = VoicePlaybackStatus.idle;
    _position = Duration.zero;
    _duration = Duration.zero;
    _errorMessage = '';
    notifyListeners();
  }

  Source _sourceFor(String url) {
    final uri = Uri.tryParse(url);
    if (uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty) {
      return UrlSource(url);
    }
    return DeviceFileSource(url);
  }
}
