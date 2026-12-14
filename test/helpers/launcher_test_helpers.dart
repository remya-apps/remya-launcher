import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:remya_client/remya_client.dart';
import 'package:remya_launcher/features/calculator/calculator_client.dart';
import 'package:remya_launcher/features/clipboard/clipboard_client.dart';
import 'package:remya_launcher/features/clipboard/clipboard_platform.dart';
import 'package:remya_launcher/features/emoji/emoji_settings.dart';
import 'package:remya_launcher/features/launcher/startup_mode.dart';

class FakeClipboardPlatform extends ClipboardPlatform {
  FakeClipboardPlatform({
    this.pasteResult = false,
    this.canPasteToPrevious = false,
    this.onPaste,
  });

  final bool pasteResult;
  final bool canPasteToPrevious;
  final void Function()? onPaste;
  int closeCalls = 0;
  int pasteCalls = 0;

  bool get closed => closeCalls > 0;

  @override
  bool get canPasteToPreviousWindow => canPasteToPrevious;

  @override
  Future<void> close() async => closeCalls++;

  @override
  Future<bool> pasteToPreviousWindow() async {
    pasteCalls++;
    onPaste?.call();
    return pasteResult;
  }
}

Future<void> sendCtrlShortcut(
  WidgetTester tester,
  LogicalKeyboardKey key, {
  LogicalKeyboardKey modifier = LogicalKeyboardKey.controlLeft,
  bool settle = true,
}) async {
  await tester.sendKeyDownEvent(modifier);
  try {
    await tester.sendKeyEvent(key);
  } finally {
    await tester.sendKeyUpEvent(modifier);
  }
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
}

class StubClipboardClient extends ClipboardClient {
  StubClipboardClient({
    this.publishAvailable = true,
    this.clearAvailable = true,
  });

  bool publishAvailable;
  bool clearAvailable;
  final List<String> publishedTexts = [];
  int clears = 0;

  @override
  Future<List<ClipboardEntry>> list({String? query}) async => const [];

  @override
  Future<bool> isEnabled() async => true;

  @override
  Stream<void> watch() => const Stream<void>.empty();

  @override
  Future<void> publishText(String text) async {
    if (!publishAvailable) {
      throw const ClipboardServiceException('Clipboard service is unavailable');
    }
    publishedTexts.add(text);
  }

  @override
  Future<void> clear() async {
    if (!clearAvailable) {
      throw const ClipboardServiceException(
        'Clipboard service is unavailable.',
      );
    }
    clears++;
  }
}

class FakeSettingsClient extends SettingsClient {
  FakeSettingsClient({
    Map<String, Object?> initialValues = const {},
    Map<String, String> initialRevisions = const {},
    this.readFailure,
    this.writeFailure,
    this.omitRevisionOnGet = false,
    this.defaultValue,
  }) : values = Map<String, Object?>.from(initialValues),
       revisions = Map<String, String>.from(initialRevisions);

  final signals = StreamController<SettingsChange>.broadcast();
  final owners = StreamController<bool>.broadcast();
  final calls = <(String method, List<String> arguments)>[];
  final writes = <List<String>>[];
  final Map<String, dynamic> values;
  final Map<String, String> revisions;
  final Object? defaultValue;
  int _revCounter = 1;
  int closeCount = 0;
  Object? readFailure;
  Object? writeFailure;
  bool omitRevisionOnGet;

  @override
  Stream<SettingsChange> get changes => signals.stream;

  @override
  Stream<bool> get serviceAvailableChanges => owners.stream;

  @override
  Future<void> close() async {
    closeCount++;
  }

  @override
  Future<Map<String, dynamic>> call(
    String method, [
    List<String> arguments = const [],
  ]) async {
    calls.add((method, List<String>.from(arguments)));
    final id = arguments.first;
    final key = id.startsWith('remya-launcher.')
        ? id.substring('remya-launcher.'.length)
        : id;

    if (method == 'Get') {
      if (readFailure case final failure?) throw failure;
      if (id == 'theme') {
        return {
          'version': 1,
          'theme': {
            'style_variant': 'tonal_spot',
            'theme_mode': 'light',
            'contrast': 'standard',
          },
        };
      }
      if (id == 'accent') {
        return {'source': 'custom', 'color': '#8054C9'};
      }
      final stored = values.containsKey(key) ? values[key] : defaultValue;
      if (!values.containsKey(key) && defaultValue == null) {
        throw StateError('Unknown key $id');
      }
      return {
        'id': id,
        'availability': 'available',
        'value': _cloneValue(stored),
        if (!omitRevisionOnGet && revisions.containsKey(key))
          'revision': revisions[key],
      };
    }

    if (method == 'Set') {
      if (writeFailure case final failure?) throw failure;
      final copy = List<String>.from(arguments);
      writes.add(copy);
      final next = jsonDecode(arguments.last);
      values[key] = next;
      return {
        'id': id,
        'availability': 'available',
        'value': _cloneValue(next),
      };
    }

    if (method == 'Replace') {
      if (writeFailure case final failure?) throw failure;
      final expectedRevision = arguments[2];
      final currentRevision = revisions[key];
      if (currentRevision != expectedRevision) {
        throw StateError('Changed in another view. Reopen the editor.');
      }
      final next = jsonDecode(arguments[1]);
      values[key] = _cloneValue(next);
      final nextRev = 'rev-$key-${++_revCounter}';
      revisions[key] = nextRev;
      return {
        'id': id,
        'availability': 'available',
        'value': _cloneValue(next),
        'revision': nextRev,
      };
    }

    throw StateError('Unexpected Core method: $method');
  }

  void externalUpdate(String id, Object? nextValue) {
    values[id] = _cloneValue(nextValue);
    revisions[id] = 'rev-$id-${++_revCounter}';
  }

  static Object? _cloneValue(Object? value) =>
      value == null ? null : jsonDecode(jsonEncode(value));
}

FakeSettingsClient createLauncherSettingsClient({
  bool available = true,
  Map<String, Object?> extraValues = const {},
  Map<String, String> extraRevisions = const {},
}) => FakeSettingsClient(
  initialValues: {
    'clipboard-history': true,
    'clipboard-max-items': 500,
    'clipboard-retention-days': 30,
    emojiAutoPasteKey: false,
    emojiRecentsKey: false,
    residentStartupKey: false,
    ...extraValues,
  },
  initialRevisions: extraRevisions,
  readFailure: available
      ? null
      : StateError('Unavailable: remyad is not running'),
);

typedef CalculatorRequestHandler = Future<Map<String, Object?>> Function(
  String op,
  Map<String, Object?> fields,
);

class FakeCalculatorClient extends CalculatorClient {
  FakeCalculatorClient(this.handler);

  final CalculatorRequestHandler handler;
  final List<(String op, Map<String, Object?> fields)> calls = [];
  bool closed = false;

  @override
  Future<Map<String, Object?>> request(
    String op, [
    Map<String, Object?> fields = const {},
  ]) {
    calls.add((op, Map<String, Object?>.from(fields)));
    return handler(op, fields);
  }

  @override
  Future<void> close() async {
    closed = true;
  }
}

Map<String, Object?> calculatorEnvelope(
  Map<String, Object?> data, {
  int? revision,
  bool ok = true,
}) => {'v': 1, 'id': 'test', 'ok': ok, 'revision': ?revision, 'data': data};
