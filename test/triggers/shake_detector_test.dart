import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:net_inspector/net_inspector.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const infoChannel = MethodChannel('dev.ritikpatle.net_inspector/shake_info');

  late List<FlutterErrorDetails> errors;
  late void Function(FlutterErrorDetails)? previousHandler;

  setUp(() {
    errors = [];
    previousHandler = FlutterError.onError;
    FlutterError.onError = errors.add;
  });

  tearDown(() {
    FlutterError.onError = previousHandler;
    debugDefaultTargetPlatformOverride = null;
    messenger.setMockMethodCallHandler(infoChannel, null);
  });

  ShakeDetector detector({
    required Stream<Object?> events,
    Future<bool> Function()? available,
    VoidCallback? onShake,
    int debounceMs = 0,
  }) => ShakeDetector(
    onShake: onShake ?? () {},
    shakeDebounceTimeMs: debounceMs,
    debugEvents: events,
    debugIsAvailable: available ?? () async => true,
  );

  Future<void> pump() => Future<void>.delayed(Duration.zero);

  group('no native plugin (the "no red errors" rule)', () {
    test(
      'availability becomes unavailable and no FlutterError is reported',
      () async {
        final d = ShakeDetector(
          onShake: () {},
        ); // real channels, nothing mocked
        await d.startListening();
        await pump();
        expect(d.availability, ShakeAvailability.unavailable);
        expect(d.isListening, isFalse);
        expect(errors, isEmpty);
      },
    );

    test('isSupportedOnThisDevice is false and does not throw', () async {
      expect(await ShakeDetector.isSupportedOnThisDevice(), isFalse);
      expect(errors, isEmpty);
    });

    test('isAvailable throwing a PlatformException is handled', () async {
      messenger.setMockMethodCallHandler(infoChannel, (call) async {
        throw PlatformException(code: 'boom');
      });
      final d = ShakeDetector(onShake: () {});
      await d.startListening();
      expect(d.availability, ShakeAvailability.unavailable);
      expect(errors, isEmpty);
    });

    test('isAvailable returning false means unavailable', () async {
      messenger.setMockMethodCallHandler(infoChannel, (call) async => false);
      final d = ShakeDetector(onShake: () {});
      await d.startListening();
      expect(d.availability, ShakeAvailability.unavailable);
      expect(await ShakeDetector.isSupportedOnThisDevice(), isFalse);
    });

    test('isAvailable returning true means supported', () async {
      messenger.setMockMethodCallHandler(infoChannel, (call) async => true);
      expect(await ShakeDetector.isSupportedOnThisDevice(), isTrue);
    });

    test('desktop and web are unsupported without touching channels', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      var channelCalls = 0;
      messenger.setMockMethodCallHandler(infoChannel, (call) async {
        channelCalls++;
        return true;
      });
      final d = ShakeDetector(onShake: () {});
      await d.startListening();
      expect(d.availability, ShakeAvailability.unsupported);
      expect(await ShakeDetector.isSupportedOnThisDevice(), isFalse);
      expect(channelCalls, 0);
    });
  });

  group('events', () {
    test('listening then shake calls onShake and marks available', () async {
      final events = StreamController<Object?>.broadcast();
      var shakes = 0;
      final d = detector(events: events.stream, onShake: () => shakes++);
      await d.startListening();
      events.add('listening');
      events.add('shake');
      await pump();
      expect(d.availability, ShakeAvailability.available);
      expect(shakes, 1);
      d.stopListening();
      await events.close();
    });

    test('debounce: two quick shakes count once', () async {
      final events = StreamController<Object?>.broadcast();
      var shakes = 0;
      final d = detector(
        events: events.stream,
        onShake: () => shakes++,
        debounceMs: 60000,
      );
      await d.startListening();
      events.add('shake');
      events.add('shake');
      await pump();
      expect(shakes, 1);
      d.stopListening();
      await events.close();
    });

    test(
      'an onShake that throws is swallowed and detection continues',
      () async {
        final events = StreamController<Object?>.broadcast();
        var calls = 0;
        final d = detector(
          events: events.stream,
          onShake: () {
            calls++;
            throw StateError('app bug');
          },
        );
        await d.startListening();
        events.add('shake');
        events.add('shake');
        await pump();
        expect(calls, 2);
        expect(d.isListening, isTrue);
        expect(errors, isEmpty);
        d.stopListening();
        await events.close();
      },
    );

    test('an "unavailable" event stops listening', () async {
      final events = StreamController<Object?>.broadcast();
      final d = detector(events: events.stream);
      await d.startListening();
      events.add('unavailable');
      await pump();
      expect(d.availability, ShakeAvailability.unavailable);
      expect(d.isListening, isFalse);
      await events.close();
    });

    test('a stream error is swallowed and marks unavailable', () async {
      final events = StreamController<Object?>.broadcast();
      final d = detector(events: events.stream);
      await d.startListening();
      events.addError(StateError('native failure'));
      await pump();
      expect(d.availability, ShakeAvailability.unavailable);
      expect(d.isListening, isFalse);
      expect(errors, isEmpty);
      await events.close();
    });

    test('unknown events are ignored', () async {
      final events = StreamController<Object?>.broadcast();
      var shakes = 0;
      final d = detector(events: events.stream, onShake: () => shakes++);
      await d.startListening();
      events
        ..add(42)
        ..add(null)
        ..add('wat');
      await pump();
      expect(shakes, 0);
      expect(d.isListening, isTrue);
      d.stopListening();
      await events.close();
    });
  });

  group('start and stop', () {
    test('stopping while the sensor check is running never starts listening (FIX-02)', () async {
      final gate = Completer<bool>();
      final events = StreamController<Object?>.broadcast();
      final d = detector(events: events.stream, available: () => gate.future);
      final starting = d.startListening();
      d.stopListening();
      gate.complete(true);
      await starting;
      expect(d.isListening, isFalse);
      expect(events.hasListener, isFalse);
      await events.close();
    });

    test(
      'stop then start again during the check: only the new start listens',
      () async {
        final gates = <Completer<bool>>[];
        final events = StreamController<Object?>.broadcast();
        final d = detector(
          events: events.stream,
          available: () {
            final c = Completer<bool>();
            gates.add(c);
            return c.future;
          },
        );
        final first = d.startListening();
        d.stopListening();
        final second = d.startListening();
        gates[0].complete(true);
        gates[1].complete(true);
        await Future.wait([first, second]);
        expect(d.isListening, isTrue);
        expect(events.hasListener, isTrue);
        d.stopListening();
        expect(events.hasListener, isFalse);
        await events.close();
      },
    );

    test('stop twice, and stop before start, never throw', () async {
      final d = ShakeDetector(onShake: () {});
      d.stopListening();
      d.stopListening();
      expect(d.isListening, isFalse);
    });

    test('starting twice does not subscribe twice', () async {
      final events = StreamController<Object?>.broadcast();
      final d = detector(events: events.stream);
      await d.startListening();
      await d.startListening();
      expect(events.hasListener, isTrue);
      d.stopListening();
      expect(events.hasListener, isFalse);
      await events.close();
    });
  });
}
