import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_launcher/features/clipboard/clipboard_client.dart';
import 'package:remya_launcher/features/clipboard/clipboard_launcher.dart';

import 'helpers/launcher_test_helpers.dart';

import 'package:remya_launcher/features/files/files_client.dart';
import 'package:remya_launcher/features/files/files_actions_menu.dart';
import 'package:remya_launcher/features/files/files_preferences.dart';
import 'package:remya_launcher/features/files/files_preview.dart';
import 'package:remya_launcher/features/files/files_query.dart';
import 'package:remya_launcher/features/launcher/launcher_panel.dart';
import 'package:remya_ui/preview_ui.dart';

const _folder = {
  'id': 'folder',
  'name': 'Work',
  'path': '/home/test/Work',
  'displayPath': '~/Work',
  'parent': '~',
  'completion': '/home/test/Work/',
  'kind': 'directory',
  'group': 'results',
  'version': 'folder-version',
};

const _file = {
  'id': 'file',
  'name': 'todo.md',
  'path': '/home/test/Work/todo.md',
  'displayPath': '~/Work/todo.md',
  'parent': '~/Work',
  'completion': '/home/test/Work/todo.md',
  'kind': 'file',
  'group': 'results',
  'version': 'file-version',
  'score': 1.0,
};

class _Files extends FilesClient {
  final calls = <(String, Map<String, Object?>)>[];

  @override
  Future<Map<String, dynamic>> request(
    String op, [
    Map<String, Object?> arguments = const {},
    void Function(Map<String, dynamic>)? onPartial,
  ]) async {
    calls.add((op, {...arguments}));
    if (op == 'action') {
      return switch (arguments['action']) {
        'applications' => {
          'applications': [
            {'id': 'editor.desktop', 'name': 'Test Editor'},
          ],
          'editable': true,
        },
        'createDirectory' => {
          'path': '/home/test/Work/new',
          'entryId': 'new',
          'undoId': 'undo',
        },
        'undo' => {},
        _ => {'dispatched': true},
      };
    }
    if (op != 'search') return {};
    final query = arguments['query'] as String;
    return switch ((arguments['mode'], query)) {
      ('contents', '') => {'mode': 'contents', 'entries': []},
      ('contents', _) => {
        'mode': 'contents',
        'entries': [
          {
            ..._file,
            'hitCount': 4,
            'hits': [
              for (var line = 41; line <= 44; line++)
                {'line': line, 'snippet': 'todo $line'},
            ],
          },
        ],
      },
      (_, '~/Wo') => {
        'mode': 'path',
        'entries': [_folder],
        'createName': 'Wo',
        'createRelative': 'Wo',
        'createPath': '/home/test/Wo',
      },
      (_, '~/Work/') => {
        'mode': 'path',
        'directoryId': 'folder',
        'entries': [_file],
      },
      (_, '~/Work/new/') => {
        'mode': 'path',
        'entries': [],
        'directoryId': 'folder',
        'directoryVersion': 'folder-version',
        'createName': 'new',
        'createRelative': 'new',
        'createPath': '/home/test/Work/new',
        'createDirectoryOnly': true,
      },
      (_, 'crowded') => {
        'mode': 'names',
        'entries': [
          for (var i = 0; i < 16; i++)
            {..._file, 'id': 'file-$i', 'name': 'Entry $i'},
        ],
      },
      (_, final text) when text.startsWith('~/') || text.startsWith('/') => {
        'mode': 'path',
        'entries': [_file],
      },
      (_, '') => {'mode': 'empty', 'entries': []},
      _ => {
        'mode': 'names',
        'entries': [_file],
      },
    };
  }
}

class _Preferences extends FilesPreferences {
  @override
  Stream<Map<String, dynamic>> watch(String id) => const Stream.empty();

  @override
  Future<Map<String, Map<String, dynamic>>> read() async => {
    for (final entry in FilesPreferences.defaults.entries)
      entry.key: {...entry.value},
  };
}

Finder get _search => find.byType(TextFormField).first;
String _query(WidgetTester tester) =>
    tester.widget<TextFormField>(_search).controller!.text;

Future<void> _render(
  WidgetTester tester,
  _Files files,
  FakeClipboardPlatform platform,
) async {
  await tester.binding.setSurfaceSize(const Size(1000, 780));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: ClipboardLauncher(
          client: const ClipboardClient(),
          platform: platform,
          filesClient: files,
          filesPreferences: _Preferences(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _type(WidgetTester tester, String value) async {
  await tester.enterText(_search, value);
  await tester.pump(const Duration(milliseconds: 220));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Files preview and menu share the results viewport height', (
    tester,
  ) async {
    await _render(tester, _Files(), FakeClipboardPlatform());
    await sendCtrlShortcut(tester, LogicalKeyboardKey.digit3);
    await _type(tester, 'crowded');
    final panel = find.byType(LauncherPanel);
    final preview = find.byType(FilesPreview);
    final actions = find.byType(FilesActionsMenu);
    final results = find.byType(ListView);
    ScrollPosition positionOf(Finder scrollView) => tester
        .state<ScrollableState>(
          find.descendant(
            of: scrollView,
            matching: find.byWidgetPredicate(
              (widget) => widget is Scrollable && widget.axisDirection == .down,
            ),
          ),
        )
        .position;

    for (final width in [1000.0, 680.0]) {
      await tester.binding.setSurfaceSize(Size(width, 780));
      await tester.pumpAndSettle();
      final expectedPanel = tester.getRect(panel);
      final expectedPreview = tester.getRect(preview);
      final expectedResults = tester.getRect(results);
      expect(tester.getRect(find.byType(RemyaFilePreview)), expectedPreview);
      expect(expectedPanel.width, width == 1000 ? 960 : 648);
      expect(expectedPreview.width, width == 1000 ? 344 : 314);
      expect(expectedPreview.bottom, expectedResults.bottom);
      expect(expectedResults.height, greaterThan(390));

      await sendCtrlShortcut(tester, LogicalKeyboardKey.keyK);
      expect(preview, findsNothing);
      expect(tester.getRect(panel), expectedPanel);
      final menuScroll = find.ancestor(
        of: actions,
        matching: find.byType(SingleChildScrollView),
      );
      expect(tester.getRect(menuScroll), expectedPreview);
      expect(tester.getRect(results), expectedResults);
      final menuOffset = positionOf(menuScroll).pixels;
      final listOffset = positionOf(results).pixels;
      final scrollDown = listOffset < positionOf(results).maxScrollExtent;
      await tester.sendEventToBinding(
        PointerScrollEvent(
          position: tester.getCenter(results),
          scrollDelta: Offset(0, scrollDown ? 200 : -200),
        ),
      );
      await tester.pumpAndSettle();
      expect(positionOf(results).pixels, isNot(listOffset));
      expect(positionOf(menuScroll).pixels, menuOffset);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(tester.getRect(preview), expectedPreview);
    }

    await tester.binding.setSurfaceSize(const Size(340, 440));
    await tester.pumpAndSettle();
    expect(find.byType(RemyaFilePreview), findsNothing);
    await sendCtrlShortcut(tester, LogicalKeyboardKey.keyK);
    expect(tester.getRect(actions).width, tester.getRect(panel).width - 16);
    final lastAction = find.text('Move to trash…');
    expect(lastAction.hitTestable(), findsNothing);
    for (var i = 0; i < 12; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
    }
    expect(lastAction.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test(
    'filter tokens leave exact path whitespace and invalid filters editable',
    () {
      expect(
        filesCommitFilters('~/folder with  two spaces/ ext:md mod:7d '),
        isA<(String, List<String>)>()
            .having((value) => value.$1, 'query', '~/folder with  two spaces/')
            .having((value) => value.$2, 'filters', ['ext:md', 'mod:7d']),
      );
      expect(
        filesCommitFilters('size:10M mod:>2026-02-31 '),
        isA<(String, List<String>)>()
            .having((value) => value.$1, 'query', 'size:10M mod:>2026-02-31 ')
            .having((value) => value.$2, 'filters', isEmpty),
      );
    },
  );

  testWidgets('Right Arrow commits the focused filter candidate', (
    tester,
  ) async {
    final files = _Files();
    await _render(tester, files, FakeClipboardPlatform());
    await sendCtrlShortcut(tester, LogicalKeyboardKey.digit3);
    await _type(tester, 'type:');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    final args = files.calls.lastWhere((call) => call.$1 == 'search').$2;
    expect(args['filters'], ['type:dir']);
  });

  testWidgets('Ctrl+3 keeps the query and filters travel as separate tokens', (
    tester,
  ) async {
    final files = _Files();
    await _render(tester, files, FakeClipboardPlatform());
    expect(find.text('Search files and folders'), findsOneWidget);
    expect(find.text('Launcher Settings'), findsOneWidget);
    await _type(tester, 'todo');
    expect(find.text('Launcher Settings'), findsNothing);
    expect(find.textContaining('.md', findRichText: true), findsOneWidget);
    await sendCtrlShortcut(tester, LogicalKeyboardKey.digit3);
    expect(_query(tester), 'todo');
    await _type(tester, 'todo ext:md ');
    expect(_query(tester).trim(), 'todo');
    final args = files.calls.lastWhere((call) => call.$1 == 'search').$2;
    expect(args['filters'], ['ext:md']);
    expect((args['query'] as String).trim(), 'todo');
  });

  testWidgets(
    'path prefix, Right Arrow, create and Undo use verified sidecar IDs',
    (tester) async {
      final files = _Files();
      await _render(tester, files, FakeClipboardPlatform());
      await _type(tester, '~/Wo');
      expect(find.text('→'), findsWidgets);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(_query(tester), '~/Work/');
      await _type(tester, '~/Work/new/');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(_query(tester), '/home/test/Work/new/');
      final create = files.calls
          .lastWhere((call) => call.$2['action'] == 'createDirectory')
          .$2;
      expect(create['entryId'], 'folder');
      expect(create['version'], 'folder-version');
      expect(create['name'], 'new');
      await sendCtrlShortcut(tester, LogicalKeyboardKey.keyZ);
      expect(
        files.calls
            .lastWhere((call) => call.$2['action'] == 'undo')
            .$2['undoId'],
        'undo',
      );
    },
  );

  testWidgets(
    'contents exposes file and hit rows and opens a hit at its line',
    (tester) async {
      final files = _Files();
      final platform = FakeClipboardPlatform();
      await _render(tester, files, platform);
      await sendCtrlShortcut(tester, LogicalKeyboardKey.digit3);
      await _type(tester, 'rg todo');
      expect(_query(tester), 'todo');
      expect(find.text('+1 more'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      final action = files.calls.lastWhere((call) => call.$1 == 'action').$2;
      expect(action['action'], 'editor');
      expect(action['entryId'], 'file');
      expect(action['line'], 41);
      expect(action['operationId'], isA<String>());
      expect(platform.closeCalls, 1);
    },
  );
}
