import 'package:field_repository/field_repository.dart';
import 'package:fieldlog/sync/bloc/sync_bloc.dart';
import 'package:fieldlog/sync/view/sync_status_button.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers/helpers.dart';

void main() {
  late MockSyncBloc bloc;

  setUp(() => bloc = MockSyncBloc());

  Future<void> pump(WidgetTester tester, SyncState state, {Locale? locale}) {
    when(() => bloc.state).thenReturn(state);
    return tester.pumpApp(
      Scaffold(appBar: AppBar(actions: const [SyncStatusButton()])),
      syncBloc: bloc,
      locale: locale ?? const Locale('en'),
    );
  }

  group('SyncStatusButton', () {
    testWidgets('shows that everything is sent', (tester) async {
      await pump(tester, const SyncState());

      expect(find.byIcon(Icons.cloud_done_outlined), findsOneWidget);
    });

    testWidgets('shows how many changes wait', (tester) async {
      await pump(tester, const SyncState(outbox: OutboxSummary(pending: 3)));

      expect(find.byIcon(Icons.cloud_upload_outlined), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
    });

    testWidgets('shows a round in progress', (tester) async {
      await pump(tester, const SyncState(phase: SyncPhase.syncing));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('shows when the server cannot be reached', (tester) async {
      await pump(tester, const SyncState(phase: SyncPhase.offline));

      expect(find.byIcon(Icons.cloud_off_outlined), findsOneWidget);
    });

    testWidgets('warns about conflicts first', (tester) async {
      await pump(
        tester,
        const SyncState(
          phase: SyncPhase.offline,
          outbox: OutboxSummary(conflicts: 1),
        ),
      );

      expect(find.byIcon(Icons.sync_problem), findsOneWidget);
    });

    testWidgets('opens the details and syncs on request', (tester) async {
      await pump(
        tester,
        SyncState(
          phase: SyncPhase.offline,
          outbox: const OutboxSummary(pending: 2, conflicts: 1, failed: 1),
          lastSyncedAt: DateTime.utc(2026, 12, 29, 10),
        ),
      );

      await tester.tap(find.byType(IconButton));
      await tester.pumpAndSettle();

      expect(find.textContaining('No connection'), findsOneWidget);
      expect(find.text('2 changes waiting to be sent'), findsOneWidget);
      expect(find.text('1 conflict to resolve'), findsOneWidget);
      expect(find.text('1 change rejected by the server'), findsOneWidget);
      expect(find.textContaining('Last sync:'), findsOneWidget);

      await tester.tap(find.text('Sync now'));

      verify(() => bloc.add(const SyncRequested())).called(1);
    });

    testWidgets('says when it never synced, in Spanish', (tester) async {
      await pump(tester, const SyncState(), locale: const Locale('es'));

      await tester.tap(find.byType(IconButton));
      await tester.pumpAndSettle();

      expect(find.text('Todos los cambios están en el servidor.'), findsOne);
      expect(find.text('Aún no se ha sincronizado.'), findsOneWidget);
    });

    testWidgets('cannot start a round during one', (tester) async {
      await pump(tester, const SyncState(phase: SyncPhase.syncing));

      await tester.tap(find.byType(IconButton));
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('Syncing…'), findsOneWidget);
      final button = tester.widget<FilledButton>(find.byType(FilledButton));
      expect(button.onPressed, isNull);
    });
  });
}
