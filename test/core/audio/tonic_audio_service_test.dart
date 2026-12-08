import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:tonic_sound/core/audio/services/audio_service_handler.dart';
import 'package:tonic_sound/core/audio/services/tonic_audio_service.dart';
import 'package:tonic_sound/core/storage/storage_service.dart';
import 'package:tonic_sound/shared/constants/tonic_catalog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pcm = MethodChannel('flutter_pcm_sound/methods');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late Directory storageDirectory;
  late StorageService storage;
  late TonicAudioService audio;

  setUp(() async {
    storageDirectory = await Directory.systemTemp.createTemp(
      'tonic-audio-test',
    );
    Hive.init(storageDirectory.path);
    storage = StorageService();
    await storage.initialize();
    audio = TonicAudioService(
      audioHandler: TonicAudioHandler(),
      storageService: storage,
    );
  });

  tearDown(() async {
    await audio.dispose();
    messenger.setMockMethodCallHandler(pcm, null);
    await storage.close();
    await storageDirectory.delete(recursive: true);
  });

  test('a new session waits for the preview to stop', () async {
    final releaseStarted = Completer<void>();
    final finishRelease = Completer<void>();
    var setups = 0;
    messenger.setMockMethodCallHandler(pcm, (call) async {
      if (call.method == 'setup') setups++;
      if (call.method == 'release' && !releaseStarted.isCompleted) {
        releaseStarted.complete();
        await finishRelease.future;
      }
      return null;
    });

    await audio.dispenseTonic(Tonic.defaultTonic, isPreview: true);
    final stopPreview = audio.cap();
    final playBedtime = audio.dispenseTonic(Tonic.byId('rest')!);
    await releaseStarted.future;
    expect(setups, 1);
    finishRelease.complete();
    await stopPreview;
    await playBedtime;

    expect(audio.currentState.isPlaying, isTrue);
    expect(audio.currentState.currentTonic?.id, 'rest');
    expect(storage.getSessions(), isEmpty);
  });

  test('an initial feed failure leaves the player ready to retry', () async {
    var rejectFeed = true;
    messenger.setMockMethodCallHandler(pcm, (call) async {
      if (call.method == 'feed' && rejectFeed) {
        throw PlatformException(code: 'feed-failed');
      }
      return null;
    });

    await audio.dispenseTonic(Tonic.defaultTonic);
    expect(audio.currentState.isIdle, isTrue);
    expect(audio.playbackError, isNotNull);

    rejectFeed = false;
    await audio.dispenseTonic(Tonic.defaultTonic);
    expect(audio.currentState.isPlaying, isTrue);
    expect(audio.playbackError, isNull);
  });

  test('timer expiry records a completed session', () async {
    messenger.setMockMethodCallHandler(pcm, (_) async => null);
    final recorded = Completer<void>();
    final subscription = audio.stateStream.listen((state) {
      if (state.isIdle && !recorded.isCompleted) recorded.complete();
    });
    addTearDown(subscription.cancel);

    await audio.dispenseTonic(Tonic.defaultTonic, dosageMinutes: 0);
    await recorded.future.timeout(const Duration(seconds: 5));
    await audio.cap();
    expect(storage.getSessions().single.completedFullDosage, isTrue);
  });

  test(
    'reopening before completing onboarding is not a first session',
    () async {
      expect((await storage.recordNewSession())['isFirstSession'], isTrue);
      expect(storage.getPreferences().onboardingComplete, isFalse);
      final reopened = await storage.recordNewSession();
      expect(reopened['isFirstSession'], isFalse);
      expect(reopened['sessionNumber'], 2);
    },
  );

  test('clearing storage removes listening history', () async {
    messenger.setMockMethodCallHandler(pcm, (_) async => null);
    await audio.dispenseTonic(Tonic.defaultTonic);
    await audio.cap();
    expect(storage.getSessions(), hasLength(1));

    await storage.clearAll();
    expect(storage.getSessions(), isEmpty);
  });
}
