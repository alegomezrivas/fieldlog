import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:field_repository/field_repository.dart';
import 'package:fieldlog/sync_issues/bloc/sync_issues_bloc.dart';
import 'package:fieldlog/sync_issues/view/sync_issues_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sync_engine/sync_engine.dart';

import '../helpers/helpers.dart';

void main() {
  late MockSyncIssueActions actions;
  late StreamController<List<SyncIssue>> issues;

  const conflict = SyncIssue(
    opId: 'op-1',
    kind: SyncIssueKind.conflict,
    record: RecordKey('plot', 'p1'),
    change: ChangeKind.update,
    local: {'name': 'Mine', 'crop': 'Citrus', 'areaHa': 4.5},
    remote: {'name': 'Theirs', 'crop': 'Citrus', 'areaHa': 4.5},
    remoteVersion: 3,
  );
  const deletedVisit = SyncIssue(
    opId: 'op-2',
    kind: SyncIssueKind.conflict,
    record: RecordKey('visit', 'v1'),
    change: ChangeKind.update,
    local: {
      'type': 'harvest',
      'notes': 'Ripe',
      'visitedAt': '2026-12-28T10:30:00.000Z',
    },
  );
  const rejected = SyncIssue(
    opId: 'op-3',
    kind: SyncIssueKind.rejected,
    record: RecordKey('photo', 'ph1'),
    change: ChangeKind.create,
    local: {'takenAt': '2026-12-28T10:30:00.000Z'},
    error: 'Refused by the demo panel',
  );

  setUp(() {
    actions = MockSyncIssueActions();
    issues = StreamController.broadcast();
    when(actions.watch).thenAnswer((_) => issues.stream);
    for (final action in [
      actions.keepMine,
      actions.keepTheirs,
      actions.retry,
      actions.discard,
    ]) {
      when(() => action(any())).thenAnswer((_) async {});
    }
  });

  tearDown(() => issues.close());

  group('SyncIssuesBloc', () {
    blocTest<SyncIssuesBloc, SyncIssuesState>(
      'lists the issues as they change',
      build: () => SyncIssuesBloc(actions: actions),
      act: (bloc) async {
        bloc.add(const SyncIssuesSubscriptionRequested());
        await Future<void>.delayed(Duration.zero);
        issues
          ..add([conflict])
          ..add([]);
      },
      expect: () => [
        const SyncIssuesState(loading: false, issues: [conflict]),
        const SyncIssuesState(loading: false),
      ],
    );

    for (final action in IssueAction.values) {
      blocTest<SyncIssuesBloc, SyncIssuesState>(
        'applies ${action.name}',
        build: () => SyncIssuesBloc(actions: actions),
        act: (bloc) => bloc.add(SyncIssueResolved('op-1', action)),
        verify: (_) {
          final call = switch (action) {
            IssueAction.keepMine => actions.keepMine,
            IssueAction.keepTheirs => actions.keepTheirs,
            IssueAction.retry => actions.retry,
            IssueAction.discard => actions.discard,
          };
          verify(() => call('op-1')).called(1);
        },
      );
    }

    blocTest<SyncIssuesBloc, SyncIssuesState>(
      'says when a choice fails',
      setUp: () =>
          when(() => actions.retry(any())).thenThrow(StateError('gone')),
      build: () => SyncIssuesBloc(actions: actions),
      act: (bloc) => bloc.add(const SyncIssueResolved('x', IssueAction.retry)),
      expect: () => [
        const SyncIssuesState(failed: true),
        const SyncIssuesState(),
      ],
      errors: () => [isA<StateError>()],
    );
  });

  group('SyncIssuesPage', () {
    Future<void> pump(WidgetTester tester) async {
      await tester.pumpApp(const SyncIssuesPage(), issues: actions);
      issues.add([conflict, deletedVisit, rejected]);
      await tester.pumpAndSettle();
    }

    testWidgets('compares both copies of a conflict', (tester) async {
      await pump(tester);

      expect(find.text('Plot · Mine'), findsOneWidget);
      expect(find.textContaining('Changed on another device'), findsOne);
      expect(find.text('Theirs'), findsOneWidget);
      expect(find.text('4.5 ha'), findsNWidgets(2));

      await tester.tap(find.text('Keep mine').first);
      await tester.tap(find.text("Use the server's").first);
      verify(() => actions.keepMine('op-1')).called(1);
      verify(() => actions.keepTheirs('op-1')).called(1);
    });

    testWidgets('shows a copy the server deleted', (tester) async {
      await pump(tester);

      expect(find.textContaining('Deleted on another device'), findsOne);
      expect(find.text('Harvest'), findsOneWidget);
      expect(find.text('Deleted'), findsNWidgets(3));
    });

    testWidgets('offers to retry or discard a rejection', (tester) async {
      await pump(tester);
      await tester.ensureVisible(find.text('Send again'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Photo ·'), findsOneWidget);
      expect(find.textContaining('Refused by the demo panel'), findsOne);
      await tester.tap(find.text('Discard'));
      await tester.tap(find.text('Send again'));
      verify(() => actions.discard('op-3')).called(1);
      verify(() => actions.retry('op-3')).called(1);
    });

    testWidgets('says when there is nothing to review', (tester) async {
      await tester.pumpApp(const SyncIssuesPage(), issues: actions);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      issues.add([]);
      await tester.pumpAndSettle();

      expect(find.textContaining('Nothing to review'), findsOneWidget);
    });

    testWidgets('tells the user when a choice fails', (tester) async {
      when(() => actions.keepMine(any())).thenThrow(StateError('gone'));
      await pump(tester);

      await tester.tap(find.text('Keep mine').first);
      await tester.pump();

      expect(find.textContaining('could not be applied'), findsOneWidget);
    });
  });
}
