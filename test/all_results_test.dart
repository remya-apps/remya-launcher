import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_launcher/features/apps/apps_client.dart';
import 'package:remya_launcher/features/clipboard/clipboard_launcher.dart';
import 'package:remya_launcher/features/files/files_client.dart';
import 'package:remya_launcher/features/files/files_preferences.dart';
import 'package:remya_launcher/features/files/files_results.dart';
import 'package:remya_launcher/features/launcher/all_results.dart';
import 'package:remya_launcher/features/web/web_client.dart';

import 'helpers/launcher_test_helpers.dart';

class _Apps extends AppsClient {
  double score = 1.2;
  final opened = <String?>[];

  @override
  Future<AppsSearch> search(String query, {required bool packages}) async =>
      AppsSearch(
        total: 1,
        matched: 1,
        apps: [
          if (query.isNotEmpty)
            LauncherAppEntry.fromJson({
              'id': 'app.desktop',
              'name': 'Example app',
              'score': score,
              'windows': [
                {'id': '0x1', 'title': 'Open draft', 'workspace': '2'},
              ],
            }),
        ],
      );

  @override
  Future<String?> perform(
    String action, {
    String? appId,
    String query = '',
    String? target,
    String? packageId,
    String? source,
  }) async {
    opened.add(appId);
    return null;
  }
}

class _Web extends WebClient {
  Completer<void>? gate;
  final opened = <(String?, String?)>[];
  final menuRequests = <String>[];

  @override
  bool get available => true;

  @override
  Future<List<WebEngine>> engines() async => const [];

  @override
  Future<WebSearchResult> search(
    String query, {
    String? engineId,
    List<String>? profileIds,
    int? limit,
  }) async {
    await gate?.future;
    return const WebSearchResult(
      groups: [
        WebGroup(
          kind: 'pages',
          items: [
            WebResult(
              entryId: 'page',
              title: 'Example page',
              url: 'https://example.org/',
              score: 1.6,
            ),
            WebResult(
              entryId: 'noise',
              title: 'Noise page',
              url: 'https://example.org/noise',
              score: 0.1,
            ),
          ],
        ),
      ],
    );
  }

  @override
  Future<List<WebAction>> actions(String entryId) async {
    menuRequests.add(entryId);
    return const [];
  }

  @override
  Future<void> perform(
    String action, {
    String? entryId,
    String? url,
    String? engineId,
    String? browserId,
    String? profileId,
    String? eventId,
    String? query,
  }) async => opened.add((entryId, query));
}

class _Files extends FilesClient {
  final calls = <Map<String, Object?>>[];

  @override
  Future<Map<String, dynamic>> request(
    String op, [
    Map<String, Object?> arguments = const {},
    void Function(Map<String, dynamic>)? onPartial,
  ]) async {
    if (op == 'action') {
      calls.add(arguments);
      return {'dispatched': true};
    }
    if (op != 'search' || arguments['query'] == '') {
      return {'mode': 'empty', 'entries': <Object>[]};
    }
    return {
      'mode': 'names',
      'entries': [
        for (final (name, group, score) in [
          ('visited', 'recent', 1.4),
          ('plain', 'results', 0.7),
        ])
          {
            'id': name,
            'name': 'example-$name',
            'path': '/srv/example-$name',
            'kind': 'directory',
            'group': group,
            'score': score,
          },
      ],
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

typedef _Launcher = ({_Apps apps, _Web web, _Files files});

Future<_Launcher> _render(WidgetTester tester, {Completer<void>? web}) async {
  await tester.binding.setSurfaceSize(const Size(1000, 780));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final clients = (apps: _Apps(), web: _Web()..gate = web, files: _Files());
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: ClipboardLauncher(
          client: StubClipboardClient(),
          platform: FakeClipboardPlatform(),
          appsClient: clients.apps,
          webClient: clients.web,
          filesClient: clients.files,
          filesPreferences: _Preferences(),
        ),
      ),
    ),
  );
  await tester.pump();
  // Stop the apps refresh timer before the test ends.
  addTearDown(() => tester.pumpWidget(const SizedBox()));
  return clients;
}

Future<void> _type(WidgetTester tester, String text, {int settle = 120}) async {
  await tester.enterText(find.byType(TextFormField).first, text);
  await tester.pump(Duration(milliseconds: settle));
  await tester.pump();
}

List<Object> _keys(WidgetTester tester) => [
  for (final row
      in tester
          .widget<AllResultsView>(find.byType(AllResultsView))
          .results
          .rows)
    row.app?.app?.id ?? row.web?.entryId ?? row.file!.entry!.id,
];

void main() {
  testWidgets('right-click opens actions for the clicked result in All', (
    tester,
  ) async {
    final clients = await _render(tester);
    await _type(tester, 'example');

    Future<void> rightClick(Finder target) async {
      await tester.tap(target, buttons: kSecondaryMouseButton, kind: .mouse);
      await tester.pumpAndSettle();
    }

    await rightClick(
      find.byWidgetPredicate(
        (row) => row is FileChoiceRow && row.choice.entry?.id == 'plain',
      ),
    );
    expect(find.text('Reveal in file manager'), findsOneWidget);
    expect(clients.files.calls.single['action'], 'applications');
    expect(clients.files.calls.single['entryId'], 'plain');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Reveal in file manager'), findsNothing);

    await rightClick(find.text('Example app', findRichText: true));
    final filter = find.byType(TextField).last;
    expect(tester.widget<TextField>(filter).showCursor, isFalse);
    expect(find.text('Copy launch command'), findsOneWidget);
    expect(clients.apps.opened, isEmpty);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Copy launch command'), findsNothing);

    await rightClick(find.text('Example page', findRichText: true));
    expect(tester.widget<TextField>(filter).showCursor, isFalse);
    await tester.enterText(filter, 'markdown');
    await tester.pump();
    expect(tester.widget<TextField>(filter).showCursor, isTrue);
    expect(find.text('Copy URL'), findsNothing);
    await tester.enterText(filter, '');
    await tester.pump();
    expect(tester.widget<TextField>(filter).showCursor, isFalse);
    expect(find.text('Copy URL'), findsOneWidget);
    expect(clients.web.menuRequests, ['page']);
    expect(clients.web.opened, isEmpty);
  });

  testWidgets('All orders every source by score and drops weak matches', (
    tester,
  ) async {
    final clients = await _render(tester);
    await _type(tester, 'example');
    expect(_keys(tester), ['page', 'visited', 'app.desktop', 'plain']);
    for (final title in ['APPS', 'FILES', 'WEB HISTORY', 'Clipboard history']) {
      expect(find.text(title), findsNothing);
    }

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(clients.web.opened, [('page', 'example')]);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(clients.files.calls.single['entryId'], 'visited');
    expect(clients.files.calls.single['query'], 'example');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(clients.apps.opened, ['app.desktop']);

    await sendCtrlShortcut(
      tester,
      LogicalKeyboardKey.arrowRight,
      settle: false,
    );
    expect(find.text('Open draft'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(find.text('Open draft'), findsNothing);
  });

  testWidgets('Enter waits for the new query and late rows keep the leader', (
    tester,
  ) async {
    final gate = Completer<void>();
    final clients = await _render(tester, web: gate);
    await _type(tester, 'exam', settle: 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await _type(tester, 'example', settle: 0);
    await tester.pump(const Duration(milliseconds: 150));
    expect(_keys(tester), isEmpty);
    expect(clients.apps.opened, isEmpty);

    // Editing discarded the first Enter; a slow source cannot block this one.
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump(const Duration(milliseconds: 60));
    await tester.pump();
    expect(_keys(tester), ['visited', 'app.desktop', 'plain']);
    expect(clients.files.calls.single['entryId'], 'visited');
    expect(clients.apps.opened, isEmpty);

    gate.complete();
    await tester.pump();
    await tester.pump();
    expect(_keys(tester), ['visited', 'page', 'app.desktop', 'plain']);
  });

  testWidgets('Arrow keys pressed before the rows settle still apply', (
    tester,
  ) async {
    final gate = Completer<void>();
    final clients = await _render(tester, web: gate);
    await _type(tester, 'example', settle: 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump(const Duration(milliseconds: 210));
    await tester.pump();
    expect(_keys(tester), ['visited', 'app.desktop', 'plain']);
    expect(clients.files.calls, isEmpty);
    expect(clients.apps.opened, hasLength(1));
    gate.complete();
    await tester.pump();
  });
}
