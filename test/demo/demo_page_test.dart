import 'package:bloc_test/bloc_test.dart';
import 'package:fieldlog/demo/cubit/demo_cubit.dart';
import 'package:fieldlog/demo/demo_controls.dart';
import 'package:fieldlog/demo/view/demo_page.dart';
import 'package:fieldlog/sync/bloc/sync_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers/helpers.dart';

/// Demo controls that remember what was asked, without a server.
final class _FakeControls implements DemoControls {
  @override
  DemoSettings settings = const DemoSettings();

  int lost = 0;
  int rejected = 0;
  String? plotName = 'North field';

  @override
  ({int records, int requests}) get stats => (records: 4, requests: lost);

  @override
  void loseNextAnswer() => lost++;

  @override
  void rejectNextChange() => rejected++;

  @override
  Future<String?> renamePlotElsewhere() async => plotName;

  @override
  Future<String?> deletePlotElsewhere() async => plotName;

  @override
  Future<String?> addVisitElsewhere() async => plotName;
}

void main() {
  late _FakeControls controls;

  setUp(() => controls = _FakeControls());

  group('DemoCubit', () {
    blocTest<DemoCubit, DemoState>(
      'changes the settings of the server',
      build: () => DemoCubit(controls: controls),
      act: (cubit) => cubit
        ..offlineChanged(true)
        ..failureRateChanged(0.6)
        ..latencyChanged(const Duration(seconds: 5)),
      verify: (_) => expect(
        controls.settings,
        const DemoSettings(
          offline: true,
          failureRate: 0.6,
          latency: Duration(seconds: 5),
        ),
      ),
    );

    blocTest<DemoCubit, DemoState>(
      'tells each result once, even when repeated',
      build: () => DemoCubit(controls: controls),
      act: (cubit) => cubit
        ..loseNextAnswer()
        ..loseNextAnswer(),
      expect: () => [
        isA<DemoState>().having((s) => s.event, 'event', const DemoArmed()),
        isA<DemoState>().having((s) => s.event, 'event', isNull),
        isA<DemoState>().having((s) => s.event, 'event', const DemoArmed()),
        isA<DemoState>().having((s) => s.event, 'event', isNull),
      ],
    );

    blocTest<DemoCubit, DemoState>(
      'says when there are no plots to change',
      setUp: () => controls.plotName = null,
      build: () => DemoCubit(controls: controls),
      act: (cubit) => cubit.deletePlot(),
      skip: 1,
      expect: () => [
        isA<DemoState>().having((s) => s.event, 'event', const DemoNoPlots()),
        isA<DemoState>(),
      ],
    );
  });

  group('DemoPage', () {
    late MockSyncBloc sync;

    setUp(() {
      sync = MockSyncBloc();
      when(() => sync.state).thenReturn(const SyncState());
    });

    Future<void> pump(WidgetTester tester) =>
        tester.pumpApp(const DemoPage(), demo: controls, syncBloc: sync);

    testWidgets('switches the network off and on', (tester) async {
      await pump(tester);
      expect(find.textContaining('4 records'), findsOneWidget);

      await tester.tap(find.text('No connection'));
      await tester.pump();
      expect(controls.settings.offline, isTrue);
      verifyNever(() => sync.add(const SyncRequested()));

      await tester.tap(find.text('No connection'));
      await tester.pump();
      expect(controls.settings.offline, isFalse);
      verify(() => sync.add(const SyncRequested())).called(1);

      await tester.tap(find.text('60 %'));
      await tester.tap(find.text('5 s'));
      await tester.pump();
      expect(controls.settings.failureRate, 0.6);
      expect(controls.settings.latency, const Duration(seconds: 5));
    });

    testWidgets('acts as another device and syncs', (tester) async {
      await pump(tester);

      await tester.scrollUntilVisible(find.text('Add a visit'), 200);
      await tester.tap(find.text('Rename a plot'));
      await tester.pump();
      expect(find.text('North field was renamed on another device.'), findsOne);

      await tester.tap(find.text('Delete a plot'));
      await tester.pump();
      expect(find.text('North field was deleted on another device.'), findsOne);

      await tester.tap(find.text('Add a visit'));
      await tester.pump();
      expect(find.textContaining('A visit to North field'), findsOneWidget);
      verify(() => sync.add(const SyncRequested())).called(3);
    });

    testWidgets('arms the next change without syncing', (tester) async {
      await pump(tester);

      await tester.scrollUntilVisible(find.text('Reject it'), 200);
      await tester.tap(find.text('Lose the answer'));
      await tester.tap(find.text('Reject it'));
      await tester.pump();

      expect(controls.lost, 1);
      expect(controls.rejected, 1);
      expect(find.textContaining('applies to the next change'), findsOne);
      verifyNever(() => sync.add(const SyncRequested()));
    });
  });
}
