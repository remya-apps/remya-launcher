import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_client/remya_client.dart';
import 'package:remya_launcher/features/clipboard/clipboard_client.dart';
import 'package:remya_launcher/features/clipboard/clipboard_launcher.dart';
import 'package:remya_launcher/features/clipboard/clipboard_settings.dart';
import 'package:remya_launcher/features/shortcuts/global_shortcuts_controller.dart';
import 'package:remya_launcher/features/shortcuts/launcher_shortcuts.dart';
import 'package:remya_launcher/features/shortcuts/shortcut_binding.dart';
import 'package:remya_launcher/features/shortcuts/shortcuts_preferences.dart';
import 'package:remya_launcher/main.dart' show parseSettingsPage;

import 'helpers/launcher_test_helpers.dart';

class _InputFakeSettingsClient extends FakeSettingsClient {
  _InputFakeSettingsClient({
    super.initialValues,
    Map<String, dynamic>? inputState,
  }) : inputState =
           inputState ??
           {
             'shortcuts': [
               {
                 'keys': 'SUPER + SUPER_L',
                 'modifiers': ['SUPER'],
                 'key': 'SUPER_L',
                 'label': 'Super',
                 'submap': '',
                 'description': 'Remya: Toggle launcher',
                 'actions': ['Run a command'],
                 'release': true,
                 'custom': false,
               },
               {
                 'keys': 'SUPER + V',
                 'modifiers': ['SUPER'],
                 'key': 'V',
                 'label': 'V',
                 'submap': '',
                 'description': 'Remya: Open clipboard history',
                 'actions': ['Run a command'],
                 'release': false,
                 'custom': false,
               },
               {
                 'keys': 'SUPER + Q',
                 'modifiers': ['SUPER'],
                 'key': 'Q',
                 'label': 'Q',
                 'submap': '',
                 'description': 'Window: Close window',
                 'actions': ['Close window'],
                 'release': false,
                 'custom': false,
               },
             ],
             'custom': <Map<String, dynamic>>[],
             'disabled': <Map<String, dynamic>>[],
             'conflict': false,
             'write_blocked': null,
             'error': null,
           };

  final Map<String, dynamic> inputState;
  final List<bool> recordingStates = [];

  @override
  Future<Map<String, dynamic>> call(
    String method, [
    List<String> arguments = const [],
  ]) async {
    final id = arguments.first;
    if (method == 'Get' && id == 'input') {
      calls.add((method, List<String>.from(arguments)));
      return Map<String, dynamic>.from(inputState);
    }
    if (method == 'Get' && id.startsWith('keyboard-shortcuts.lookup:')) {
      calls.add((method, List<String>.from(arguments)));
      final req = jsonDecode(
        id.substring('keyboard-shortcuts.lookup:'.length),
      ) as Map<String, dynamic>;
      final keys = req['keys'] as String;
      final release = req['release'] == true;
      final normalized = keys
          .replaceAll('code:65', 'space')
          .replaceAll('code:24', 'q');
      final parts = normalized.split('+').map((p) => p.trim()).toList();
      final key = parts.last;
      final mods = parts.sublist(0, parts.length - 1);
      final conflicts = [
        for (final s
            in (inputState['shortcuts'] as List).cast<Map<String, dynamic>>())
          if (s['keys'].toString().toLowerCase() == normalized.toLowerCase() &&
              (s['release'] == true) == release)
            s,
      ];
      return {
        'keys': normalized,
        'modifiers': mods,
        'label': key == 'space' ? 'Space' : key.toUpperCase(),
        'release': release,
        'conflicts': conflicts,
      };
    }
    if (method == 'Set' && id == recordShortcutId) {
      calls.add((method, List<String>.from(arguments)));
      recordingStates.add(jsonDecode(arguments.last) as bool);
      return Map<String, dynamic>.from(inputState);
    }
    if (method == 'Set' && id == addShortcutId) {
      calls.add((method, List<String>.from(arguments)));
      writes.add(List<String>.from(arguments));
      final payload = jsonDecode(arguments.last) as Map<String, dynamic>;
      final keys = payload['keys'] as String;
      final release = payload['release'] == true;
      final custom = (inputState['custom'] as List)
          .cast<Map<String, dynamic>>();
      final previous = payload['previous'] as String?;
      if (previous != null) {
        custom.removeWhere((item) => item['keys'] == previous);
      }
      final parts = keys.split('+').map((p) => p.trim()).toList();
      custom.add({
        'keys': keys,
        'modifiers': parts.sublist(0, parts.length - 1),
        'label': parts.last,
        'action': payload['action'],
        'command': payload['command'],
        'description': payload['description'],
        'release': release,
      });
      return Map<String, dynamic>.from(inputState);
    }
    if (method == 'Set' && id == removeShortcutId) {
      calls.add((method, List<String>.from(arguments)));
      writes.add(List<String>.from(arguments));
      final payload = jsonDecode(arguments.last) as Map<String, dynamic>;
      final custom = (inputState['custom'] as List)
          .cast<Map<String, dynamic>>();
      custom.removeWhere((item) => item['keys'] == payload['keys']);
      return Map<String, dynamic>.from(inputState);
    }
    if (method == 'Set' && id == disableShortcutId) {
      calls.add((method, List<String>.from(arguments)));
      writes.add(List<String>.from(arguments));
      final payload = jsonDecode(arguments.last) as Map<String, dynamic>;
      final keys = payload['keys'] as String;
      final disabled = payload['disabled'] == true;
      final list = (inputState['disabled'] as List)
          .cast<Map<String, dynamic>>();
      final live = (inputState['shortcuts'] as List)
          .cast<Map<String, dynamic>>();
      if (disabled) {
        live.removeWhere((item) => item['keys'] == keys);
        if (!list.any((item) => item['keys'] == keys)) {
          list.add({
            'keys': keys,
            'modifiers': ['SUPER'],
            'label': keys.split('+').last.trim(),
          });
        }
      } else {
        list.removeWhere((item) => item['keys'] == keys);
      }
      return Map<String, dynamic>.from(inputState);
    }
    if (method == 'Resolve' && id == 'input') {
      calls.add((method, List<String>.from(arguments)));
      inputState['conflict'] = false;
      return Map<String, dynamic>.from(inputState);
    }
    return super.call(method, arguments);
  }
}

class _PinSpyClipboardClient extends StubClipboardClient {
  final List<(String id, bool pinned)> pinCalls = [];
  final StreamController<void> _changes = StreamController<void>.broadcast();

  @override
  Stream<void> watch() => _changes.stream;

  void dispose() => unawaited(_changes.close());

  @override
  Future<List<ClipboardEntry>> list({String? query}) async => [
    ClipboardEntry.fromJson({
      'id': 'entry-1',
      'kind': 'text',
      'title': 'Hello world',
      'summary': '11 chars',
      'pinned': false,
      'copiedAt': DateTime(2026, 12, 28).millisecondsSinceEpoch,
      'timesCopied': 1,
      'mimeTypes': const ['text/plain'],
      'thumbnailOnly': false,
    }),
  ];

  @override
  Future<ClipboardDetail> detail(String id) async => ClipboardDetail.fromJson({
    'text': 'Hello world',
    'files': const <String>[],
  });

  @override
  Future<void> setPinned(String id, bool pinned) async {
    pinCalls.add((id, pinned));
  }
}

void main() {
  test('remya-launcher.json declares shortcuts page and every action ID', () {
    final manifest = jsonDecode(
      File('linux/packaging/remya-launcher.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final pages = {
      for (final page
          in (manifest['pages'] as List).cast<Map<String, dynamic>>())
        page['id'] as String: page,
    };
    expect(pages.containsKey(shortcutsSettingsPageId), isTrue);

    final settings = manifest['settings'] as Map<String, dynamic>;
    final setting = settings[launcherShortcutsKey] as Map<String, dynamic>;
    expect(setting['page'], shortcutsSettingsPageId);
    expect(setting['default'], isEmpty);

    final schema = setting['schema'] as Map<String, dynamic>;
    expect(schema['\$schema'], 'https://json-schema.org/draft/2020-12/schema');
    expect(schema['type'], 'object');
    expect(schema['additionalProperties'], isFalse);

    final properties = schema['properties'] as Map<String, dynamic>;
    expect(
      properties.keys.toSet(),
      ShortcutAction.values.map((action) => action.id).toSet(),
    );

    final pattern = RegExp(
      ((schema['\$defs'] as Map<String, dynamic>)['binding']
              as Map<String, dynamic>)['pattern']
          as String,
    );
    expect(pattern.hasMatch(''), isTrue);
    for (final action in ShortcutAction.values) {
      final serialized = action.defaultBinding.serialize();
      expect(
        pattern.hasMatch(serialized),
        isTrue,
        reason: '${action.id} default "$serialized" must match schema pattern',
      );
    }
    expect(parseSettingsPage(['--settings', 'shortcuts']), 'shortcuts');
  });

  test(
    'LauncherShortcut parses, serializes, formats keycaps, and validates',
    () {
      const ctrlK = LauncherShortcut(LogicalKeyboardKey.keyK, ctrl: true);
      expect(ctrlK.serialize(), 'Ctrl+K');
      expect(ctrlK.keycaps, ['Ctrl', 'K']);
      expect(LauncherShortcut.parse('Ctrl+K'), ctrlK);
      expect(ctrlK.validationError(), isNull);

      const shiftDel = LauncherShortcut(LogicalKeyboardKey.delete, shift: true);
      expect(shiftDel.serialize(), 'Shift+Delete');
      expect(shiftDel.keycaps, ['⇧', 'Del']);
      expect(LauncherShortcut.parse('Shift+Delete'), shiftDel);
      expect(shiftDel.validationError(), isNull);

      const ctrlEnter = LauncherShortcut(LogicalKeyboardKey.enter, ctrl: true);
      expect(ctrlEnter.keycaps, ['Ctrl', '↵']);
      expect(
        ctrlEnter.matchesPressed(
          LogicalKeyboardKey.numpadEnter,
          ctrl: true,
          shift: false,
          alt: false,
        ),
        isTrue,
      );

      // Invalid combinations
      expect(
        const LauncherShortcut(LogicalKeyboardKey.keyA).validationError(),
        isNotNull,
      );
      expect(
        const LauncherShortcut(LogicalKeyboardKey.enter).validationError(),
        isNotNull,
      );
      expect(
        const LauncherShortcut(
          LogicalKeyboardKey.tab,
          shift: true,
        ).validationError(),
        isNotNull,
      );
      expect(
        const LauncherShortcut(
          LogicalKeyboardKey.digit1,
          alt: true,
        ).validationError(),
        isNotNull,
      );
      expect(
        const LauncherShortcut(LogicalKeyboardKey.controlLeft)
            .validationError(),
        isNotNull,
      );
      expect(
        const LauncherShortcut(LogicalKeyboardKey.f2).validationError(),
        isNull,
      );
    },
  );

  test('LauncherShortcuts tracks scope-aware conflicts and sparse JSON', () {
    const defaults = LauncherShortcuts.defaults();
    expect(defaults.hasCustomizations, isFalse);
    expect(defaults.toJson(), isEmpty);

    // Cross-scope same key (Ctrl+D in apps and files) is not a conflict.
    expect(
      defaults.conflictsFor(
        .filesPin,
        const LauncherShortcut(LogicalKeyboardKey.keyD, ctrl: true),
      ),
      isEmpty,
    );

    // General shortcut conflicts with every scope.
    expect(
      defaults.conflictsFor(
        .openActions,
        const LauncherShortcut(LogicalKeyboardKey.keyD, ctrl: true),
      ),
      containsAll([
        ShortcutAction.appsPin,
        ShortcutAction.filesPin,
        ShortcutAction.webPin,
        ShortcutAction.calculatorPinHistory,
        ShortcutAction.clipboardPin,
      ]),
    );

    // Same-scope conflict clears the conflicting action when replacing.
    final custom = defaults.withBinding(
      .clipboardPin,
      const LauncherShortcut(LogicalKeyboardKey.keyE, ctrl: true),
      clearConflicts: true,
    );
    expect(custom.bindingOf(.clipboardPin)?.serialize(), 'Ctrl+E');
    expect(custom.bindingOf(.clipboardEdit), isNull);
    expect(custom.toJson(), {'clipboard.pin': 'Ctrl+E', 'clipboard.edit': ''});

    final roundTrip = LauncherShortcuts.fromJson(custom.toJson());
    expect(roundTrip, custom);
    expect(roundTrip.bindingOf(.clipboardEdit), isNull);

    // Resetting back to default drops the override.
    final reset = roundTrip
        .resetAction(.clipboardPin)
        .resetAction(.clipboardEdit);
    expect(reset.hasCustomizations, isFalse);
    expect(reset.toJson(), isEmpty);
  });

  test(
    'GlobalShortcutsController reads, assigns, clears, and restores binds',
    () async {
      final core = _InputFakeSettingsClient(
        initialValues: {launcherShortcutsKey: const <String, String>{}},
      );
      final controller = GlobalShortcutsController(
        client: core,
        commandBuilder: (flag) =>
            '"/home/test/.local/bin/remya_launcher" $flag',
      );
      await controller.reload();

      expect(controller.bindingsFor(.toggle), hasLength(1));
      expect(controller.bindingsFor(.toggle).single.release, isTrue);
      expect(controller.bindingsFor(.clipboard).single.keys, 'SUPER + V');
      expect(controller.bindingsFor(.characters), isEmpty);

      final assigned = await controller.assign(
        .clipboard,
        keys: 'SUPER + Shift + V',
        release: false,
        replace: false,
      );
      expect(assigned, isTrue);
      expect(
        core.writes.any(
          (w) => w.first == disableShortcutId && w.last.contains('SUPER + V'),
        ),
        isTrue,
      );
      expect(
        core.writes.any((w) {
          if (w.first != addShortcutId) return false;
          final payload = jsonDecode(w.last) as Map<String, dynamic>;
          final command = payload['command'] as String? ?? '';
          return command.contains('remya_launcher') &&
              command.contains('--clipboard');
        }),
        isTrue,
      );

      final cleared = await controller.clear(.toggle);
      expect(cleared, isTrue);
      expect(controller.bindingsFor(.toggle), isEmpty);
      expect(
        controller.disabledShortcuts.any((d) => d.keys == 'SUPER + SUPER_L'),
        isTrue,
      );

      final restored = await controller.restoreDisabled('SUPER + SUPER_L');
      expect(restored, isTrue);
      expect(
        controller.disabledShortcuts.any((d) => d.keys == 'SUPER + SUPER_L'),
        isFalse,
      );
      controller.dispose();
    },
  );

  testWidgets(
    'ClipboardLauncher applies custom shortcuts and updates key hints',
    (tester) async {
      final clipboard = _PinSpyClipboardClient();
      addTearDown(clipboard.dispose);
      final customShortcuts = const LauncherShortcuts.defaults()
          .withBinding(
            .scopeClipboard,
            const LauncherShortcut(LogicalKeyboardKey.keyP, ctrl: true),
            clearConflicts: true,
          )
          .withBinding(
            .clipboardPin,
            const LauncherShortcut(LogicalKeyboardKey.keyP, alt: true),
            clearConflicts: true,
          );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ClipboardLauncher(
              initialScope: .all,
              client: clipboard,
              platform: FakeClipboardPlatform(),
              listenForWindowRequests: false,
              shortcuts: customShortcuts,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Custom scope shortcut keycap is displayed on the Clipboard row.
      expect(find.text('P'), findsOneWidget);

      // Pressing Ctrl+P switches directly to Clipboard scope.
      await sendCtrlShortcut(tester, LogicalKeyboardKey.keyP);
      expect(find.text('Hello world'), findsWidgets);

      // Pressing Alt+P pins the selected clipboard item using the custom shortcut.
      await sendCtrlShortcut(
        tester,
        LogicalKeyboardKey.keyP,
        modifier: LogicalKeyboardKey.altLeft,
      );
      expect(clipboard.pinCalls, [('entry-1', true)]);
    },
  );

  testWidgets('Shortcuts settings page edits global and in-app shortcuts', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final core = _InputFakeSettingsClient(
      initialValues: {
        'clipboard-history': true,
        'clipboard-max-items': 500,
        'clipboard-retention-days': 30,
        'emoji-auto-paste': false,
        'emoji-recents': false,
        'resident-startup': false,
        launcherShortcutsKey: const <String, String>{},
      },
    );

    await tester.pumpWidget(
      MaterialApp(
        home: ClipboardSettingsWindow(
          initialPage: shortcutsSettingsPageId,
          client: core,
          clipboard: StubClipboardClient(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Global shortcuts are displayed.
    expect(find.text('Global shortcuts'), findsOneWidget);
    expect(find.text('Toggle launcher'), findsOneWidget);
    expect(find.text('Open clipboard history'), findsOneWidget);
    expect(find.text('Open characters'), findsOneWidget);

    // Edit the global Characters shortcut via the recording dialog.
    await tester.tap(find.byKey(const ValueKey('global-change-characters')));
    await tester.pumpAndSettle();
    expect(core.recordingStates, [true]);

    // Tap Super_L (press + release) to record a release shortcut.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.pump();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pumpAndSettle();
    expect(core.recordingStates, [true, false]);

    await tester.tap(find.byKey(const ValueKey('global-shortcut-save')));
    await tester.pumpAndSettle();
    expect(
      core.writes.any((w) {
        if (w.first != addShortcutId) return false;
        final payload = jsonDecode(w.last) as Map<String, dynamic>;
        final command = payload['command'] as String? ?? '';
        return payload['release'] == true &&
            command.contains('remya_launcher') &&
            command.contains('--characters');
      }),
      isTrue,
    );

    // Filter in-app shortcuts and rebind "Open actions menu" to Ctrl+P.
    await tester.enterText(
      find.byKey(const ValueKey('shortcuts-search')),
      'Open actions menu',
    );
    await tester.pumpAndSettle();
    final changeActions = find.byKey(
      const ValueKey('change-general.openActions'),
    );
    expect(changeActions, findsOneWidget);
    await tester.ensureVisible(changeActions);
    await tester.tap(changeActions);
    await tester.pumpAndSettle();

    await sendCtrlShortcut(tester, LogicalKeyboardKey.keyP);
    await tester.tap(find.byKey(const ValueKey('inapp-shortcut-save')));
    await tester.pumpAndSettle();

    expect(core.values[launcherShortcutsKey], {
      'general.openActions': 'Ctrl+P',
    });
    expect(
      find.byKey(const ValueKey('reset-general.openActions')),
      findsOneWidget,
    );

    // Resetting restores the default binding.
    await tester.tap(find.byKey(const ValueKey('reset-general.openActions')));
    await tester.pumpAndSettle();
    expect(core.values[launcherShortcutsKey], isEmpty);
  });
}
