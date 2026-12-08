import 'dart:async';
import 'dart:typed_data';
import 'package:flutter_pcm_sound/flutter_pcm_sound.dart';
import 'package:audio_session/audio_session.dart';
import '../../../shared/constants/enums.dart';
import '../../../shared/constants/tonic_catalog.dart';
import '../../storage/storage_service.dart';
import '../../analytics/analytics_service.dart';
import 'package:flutter/foundation.dart';
import '../generators/noise_generator.dart';
import '../generators/white_noise_generator.dart';
import '../generators/pink_noise_generator.dart';
import '../generators/brown_noise_generator.dart';
import '../generators/rain_generator.dart';
import '../generators/ocean_generator.dart';
import '../generators/wind_generator.dart';
import 'audio_service.dart';
import 'audio_service_handler.dart';
import 'playback_state.dart';

/// Implementation of the Tonic audio service.
/// Handles real-time PCM noise generation and background audio playback.
class TonicAudioService implements TonicAudioServiceInterface {
  TonicAudioService({
    required this.audioHandler,
    required this.storageService,
  }) {
    // Wire up system media control callbacks
    audioHandler.onPlayPressed = resume;
    audioHandler.onPausePressed = pause;
    audioHandler.onStopPressed = cap;
  }

  final TonicAudioHandler audioHandler;
  final StorageService storageService;

  final _stateController = StreamController<PlaybackState>.broadcast();
  PlaybackState _state = PlaybackState.initial;

  NoiseGenerator? _currentGenerator;
  Timer? _countdownTimer;
  Timer? _feedTimer;
  DateTime? _sessionStartTime;
  DateTime? _lastCountdownUpdate; // Track when we last updated countdown

  bool _isInitialized = false;
  bool _isPreview = false;
  bool _qualified = false;
  bool _isDisposed = false;

  @override
  Stream<PlaybackState> get stateStream => _stateController.stream;

  @override
  PlaybackState get currentState => _state;

  /// Initialize the audio system
  Future<void> _initializeAudio() async {
    if (_isInitialized) return;

    // Disable PCM sound package logging
    await FlutterPcmSound.setLogLevel(LogLevel.none);

    // Configure audio session for playback
    final session = await AudioSession.instance;
    await session.configure(
      const AudioSessionConfiguration(
        avAudioSessionCategory: AVAudioSessionCategory.playback,
        avAudioSessionCategoryOptions: AVAudioSessionCategoryOptions.duckOthers,
        avAudioSessionMode: AVAudioSessionMode.defaultMode,
        androidAudioAttributes: AndroidAudioAttributes(
          contentType: AndroidAudioContentType.music,
          usage: AndroidAudioUsage.media,
        ),
        androidAudioFocusGainType: AndroidAudioFocusGainType.gain,
      ),
    );

    // Initialize PCM sound with background audio enabled
    await FlutterPcmSound.setup(
      sampleRate: NoiseGenerator.sampleRate,
      channelCount: 1,
      iosAllowBackgroundAudio: true, // Enable background audio on iOS
    );

    // Set up native feed callback for background-safe audio feeding
    // This callback is triggered by the native audio system when more samples are needed
    FlutterPcmSound.setFeedCallback(_onNativeFeedRequest);

    // Set threshold for when to request more audio (larger buffer for background resilience)
    // ~500ms buffer ensures smooth playback during app state transitions
    _isInitialized = true;
    await FlutterPcmSound.setFeedThreshold(NoiseGenerator.sampleRate ~/ 2);
  }

  /// Native callback when audio system needs more samples
  /// This is called by the native layer and works even when app is backgrounded
  void _onNativeFeedRequest(int remainingFrames) {
    if (_currentGenerator == null ||
        _state.status != PlaybackStatus.dispensing ||
        !_isInitialized) {
      return;
    }

    // Feed a larger buffer for background resilience (~200ms)
    _feedBuffer(sampleCount: NoiseGenerator.sampleRate ~/ 5);
  }

  Future<void> _pendingCommand = Future.value();
  String? playbackError;

  Future<void> _runCommand(Future<void> Function() command) {
    final result = _pendingCommand.then((_) async {
      if (!_isDisposed) await command();
    });
    _pendingCommand = result.catchError((Object error, StackTrace stack) {
      debugPrint('[TonicAudioService] $error\n$stack');
    });
    return result;
  }

  @override
  Future<void> dispenseTonic(
    Tonic tonic, {
    bool isPreview = false,
    int dosageMinutes = 30,
    double strength = 0.5,
  }) => _runCommand(
    () => _start(
      PlaybackState(currentTonic: tonic, dosageMinutes: dosageMinutes),
      _createGenerator(tonic.noiseType),
      strength,
      isPreview: isPreview,
    ),
  );

  @override
  Future<void> dispenseBotanical(
    Botanical botanical, {
    int dosageMinutes = 30,
    double strength = 0.5,
  }) => _runCommand(
    () => _start(
      PlaybackState(currentBotanical: botanical, dosageMinutes: dosageMinutes),
      _createBotanicalGenerator(botanical.botanicalType),
      strength,
    ),
  );

  Future<void> _start(
    PlaybackState selection,
    NoiseGenerator generator,
    double strength, {
    bool isPreview = false,
  }) async {
    playbackError = null;
    try {
      if (!_state.isIdle) await _cap(reason: 'sound_switched');
      await _initializeAudio();
      generator.reset();
      _currentGenerator = generator;
      final playing = selection.copyWith(
        status: PlaybackStatus.dispensing,
        strength: strength,
        remainingSeconds: selection.dosageMinutes * 60,
        safetyLevel: getSafetyLevel(strength),
      );
      await _feedSamples(generator, playing, NoiseGenerator.sampleRate);
      _isPreview = isPreview;
      _qualified = false;
      _sessionStartTime = DateTime.now();
      _updateState(playing);
      audioHandler.onPlaybackStarted(
        title: selection.currentTonic?.name ?? selection.currentBotanical!.name,
        subtitle:
            selection.currentTonic?.tagline ??
            selection.currentBotanical!.tagline,
        duration: Duration(minutes: playing.dosageMinutes),
      );
      if (!isPreview) {
        AnalyticsService.instance.trackPlaybackStarted(
          soundId: playing.currentTonic?.id ?? playing.currentBotanical!.id,
          soundType: playing.currentTonic != null
              ? SoundType.tonic
              : SoundType.botanical,
          dosageMinutes: playing.dosageMinutes,
          strength: strength,
        );
      }
      _startPcmFeed();
      _startCountdownTimer();
    } catch (error) {
      await _recoverAudio(error);
    }
  }

  Future<void> _recoverAudio(Object error) async {
    debugPrint('[TonicAudioService] Audio failed: $error');
    try {
      await _stopPlayback();
    } catch (cleanupError) {
      debugPrint('[TonicAudioService] Audio cleanup failed: $cleanupError');
    } finally {
      _sessionStartTime = null;
      playbackError = 'Sound couldn’t play. Tap the bottle to try again.';
      _updateState(PlaybackState.initial);
      audioHandler.onPlaybackStopped();
    }
  }

  @override
  Future<void> cap() => _runCommand(() => _cap(reason: 'manual'));

  Future<void> _cap({required String reason}) async {
    final stopped = _state;
    final startTime = _sessionStartTime;
    try {
      await _stopPlayback();
    } catch (error) {
      playbackError =
          'Sound couldn’t stop cleanly. Tap the bottle to try again.';
      rethrow;
    } finally {
      _sessionStartTime = null;
      _updateState(PlaybackState.initial);
      audioHandler.onPlaybackStopped();
    }
    if (startTime == null || _isPreview) return;

    final elapsedMinutes =
        (stopped.dosageMinutes * 60 - stopped.remainingSeconds) / 60;
    final completed = reason == 'timer_expired';
    AnalyticsService.instance.trackPlaybackStopped(
      soundId: stopped.currentTonic?.id ?? stopped.currentBotanical!.id,
      soundType: stopped.currentTonic != null
          ? SoundType.tonic
          : SoundType.botanical,
      elapsedMinutes: elapsedMinutes,
      intendedDosageMinutes: stopped.dosageMinutes,
      completedDosage: completed,
      stopReason: reason,
    );
    try {
      await storageService.recordSession(
        stopped.toSession(
          startTime: startTime,
          endTime: DateTime.now(),
          completedFullDosage: completed,
        ),
      );
    } catch (error) {
      debugPrint(
        '[TonicAudioService] Could not save listening history: $error',
      );
    }
  }

  @override
  Future<void> pause() => _runCommand(() async {
    if (!_state.isPlaying) return;
    _countdownTimer?.cancel();
    _feedTimer?.cancel();
    _updateState(_state.copyWith(status: PlaybackStatus.paused));
    audioHandler.onPlaybackPaused();
    if (!_isPreview) {
      AnalyticsService.instance.trackPlaybackPaused(
        soundId: _state.currentTonic?.id ?? _state.currentBotanical!.id,
        elapsedMinutes:
            (_state.dosageMinutes * 60 - _state.remainingSeconds) / 60,
      );
    }
  });

  @override
  Future<void> resume() => _runCommand(() async {
    if (!_state.isPaused) return;
    try {
      final playing = _state.copyWith(status: PlaybackStatus.dispensing);
      await _feedSamples(
        _currentGenerator!,
        playing,
        NoiseGenerator.sampleRate ~/ 5,
      );
      _updateState(playing);
      _startPcmFeed();
      _startCountdownTimer();
      audioHandler.onPlaybackResumed();
      if (!_isPreview) {
        AnalyticsService.instance.trackPlaybackResumed(
          soundId: playing.currentTonic?.id ?? playing.currentBotanical!.id,
          elapsedMinutes:
              (playing.dosageMinutes * 60 - playing.remainingSeconds) / 60,
        );
      }
    } catch (error) {
      await _recoverAudio(error);
    }
  });

  @override
  Future<void> setStrength(double strength) async {
    final clampedStrength = strength.clamp(0.0, 1.0);

    _updateState(
      _state.copyWith(
        strength: clampedStrength,
        safetyLevel: getSafetyLevel(clampedStrength),
      ),
    );

    // Volume will be applied on next buffer generation
  }

  @override
  void setStrengthImmediate(double strength) {
    final clampedStrength = strength.clamp(0.0, 1.0);

    // Update state directly without stream notification to avoid double rebuilds
    // This is used during real-time slider dragging for responsive volume changes
    _state = _state.copyWith(
      strength: clampedStrength,
      safetyLevel: getSafetyLevel(clampedStrength),
    );

    // Volume will be applied on next buffer generation (within 25ms)
  }

  @override
  SafetyLevel getSafetyLevel(double strength) {
    if (strength <= 0.6) return SafetyLevel.safe;
    if (strength <= 0.8) return SafetyLevel.moderate;
    return SafetyLevel.high;
  }

  @override
  Future<void> dispose() => _runCommand(() async {
    if (_isDisposed) return;

    _isDisposed = true;

    await _stopPlayback();
    await _stateController.close();
  });

  // Private methods

  NoiseGenerator _createGenerator(NoiseType type) {
    switch (type) {
      case NoiseType.white:
        return WhiteNoiseGenerator();
      case NoiseType.pink:
        return PinkNoiseGenerator();
      case NoiseType.brown:
        return BrownNoiseGenerator();
    }
  }

  NoiseGenerator _createBotanicalGenerator(BotanicalType type) {
    switch (type) {
      case BotanicalType.rain:
        return RainGenerator();
      case BotanicalType.ocean:
        return OceanGenerator();
      case BotanicalType.wind:
        return WindGenerator();
    }
  }

  void _startPcmFeed() {
    _feedTimer = Timer.periodic(
      const Duration(milliseconds: 100),
      (_) => _feedBuffer(sampleCount: NoiseGenerator.sampleRate ~/ 10),
    );
  }

  Future<void> _feedBuffer({required int sampleCount}) async {
    final generator = _currentGenerator;
    if (generator == null || !_state.isPlaying || !_isInitialized) return;
    try {
      await _feedSamples(generator, _state, sampleCount);
    } catch (error) {
      await _runCommand(() async {
        if (identical(generator, _currentGenerator)) await _recoverAudio(error);
      });
    }
  }

  Future<void> _feedSamples(
    NoiseGenerator generator,
    PlaybackState state,
    int count,
  ) async {
    // Apply fade-out if in last 5 minutes
    var effectiveStrength = state.strength;
    if (state.isFadingOut) {
      final fadeProgress = state.remainingSeconds / (5 * 60);
      effectiveStrength *= fadeProgress;
    }

    // Generate samples (use provided count or default)
    final rawSamples = generator.generate(count);

    // Apply volume
    final scaledSamples = Int16List(rawSamples.length);
    for (var i = 0; i < rawSamples.length; i++) {
      scaledSamples[i] = (rawSamples[i] * effectiveStrength).round();
    }

    // Feed to audio output
    await FlutterPcmSound.feed(PcmArrayInt16.fromList(scaledSamples.toList()));
  }

  void _startCountdownTimer() {
    _lastCountdownUpdate = DateTime.now();

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      // Calculate actual elapsed time (handles background suspension)
      final now = DateTime.now();
      final actualElapsed = now.difference(_lastCountdownUpdate!).inSeconds;
      _lastCountdownUpdate = _lastCountdownUpdate!.add(
        Duration(seconds: actualElapsed),
      );

      // Subtract actual elapsed time (usually 1 second, but more if app was backgrounded)
      final newRemaining = (_state.remainingSeconds - actualElapsed).clamp(
        0,
        _state.dosageMinutes * 60,
      );

      final elapsed = (_state.dosageMinutes * 60) - newRemaining;
      if (elapsed >= 60 && !_isPreview && !_qualified) {
        _qualified = true;
        final playing = _state;
        _runCommand(() => _recordQualifiedPlayback(elapsed, playing, now));
      }

      if (newRemaining <= 0) {
        timer.cancel();
        _updateState(_state.copyWith(remainingSeconds: 0));
        final generator = _currentGenerator;
        _runCommand(() async {
          if (identical(generator, _currentGenerator)) {
            await _cap(reason: 'timer_expired');
          }
        });
        return;
      }

      // Check for fade-out (last 5 minutes = 300 seconds)
      final shouldFadeOut = newRemaining <= 300 && !_state.isFadingOut;

      _updateState(
        _state.copyWith(
          remainingSeconds: newRemaining,
          isFadingOut: _state.isFadingOut || shouldFadeOut,
        ),
      );

      // Update lock screen position
      audioHandler.updatePosition(Duration(seconds: elapsed));
    });
  }

  Future<void> _recordQualifiedPlayback(
    int elapsedSeconds,
    PlaybackState playing,
    DateTime qualifiedAt,
  ) async {
    final soundId = playing.currentTonic?.id ?? playing.currentBotanical!.id;
    final soundType = playing.currentTonic != null
        ? SoundType.tonic
        : SoundType.botanical;
    final analytics = AnalyticsService.instance;
    final sessionNumber = storageService.getSessionCount();
    analytics.trackPlaybackQualified(
      soundId: soundId,
      soundType: soundType,
      elapsedSeconds: elapsedSeconds,
      sessionNumber: sessionNumber,
      qualifiedAt: qualifiedAt,
    );
    if (!storageService.isFirstPlaybackCompleted()) {
      await storageService.markFirstPlaybackCompleted();
      analytics.trackFirstPlaybackCompleted(
        soundId: soundId,
        soundType: soundType,
        elapsedMinutes: elapsedSeconds / 60,
        daysSinceInstall: storageService.getDaysSinceInstall(),
        sessionNumber: sessionNumber,
      );
    }
    analytics.flush();
  }

  Future<void> _stopPlayback() async {
    _countdownTimer?.cancel();
    _countdownTimer = null;

    _feedTimer?.cancel();
    _feedTimer = null;

    _currentGenerator = null;

    if (_isInitialized) {
      _isInitialized = false;
      await FlutterPcmSound.release();
    }
  }

  void _updateState(PlaybackState newState) {
    _state = newState;
    if (!_stateController.isClosed) {
      _stateController.add(newState);
    }
  }
}
