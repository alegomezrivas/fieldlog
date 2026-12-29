import 'package:fieldlog/l10n/l10n.dart';
import 'package:fieldlog/offline_map/cubit/offline_map_cubit.dart';
import 'package:fieldlog/offline_map/view/offline_map_gate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers/helpers.dart';

void main() {
  late MockOfflineMapCubit cubit;

  setUp(() => cubit = MockOfflineMapCubit());

  Future<void> pumpGate(WidgetTester tester, {Locale? locale}) {
    return tester.pumpWidget(
      MaterialApp(
        locale: locale ?? const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: BlocProvider<OfflineMapCubit>.value(
          value: cubit,
          child: Scaffold(
            body: OfflineMapGate(builder: (style) => Text('map: $style')),
          ),
        ),
      ),
    );
  }

  group('OfflineMapGate', () {
    testWidgets('shows progress while the map is prepared', (tester) async {
      when(() => cubit.state).thenReturn(const OfflineMapLoading());

      await pumpGate(tester);

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('shows the map once it is ready', (tester) async {
      when(() => cubit.state).thenReturn(const OfflineMapReady('style'));

      await pumpGate(tester);

      expect(find.text('map: style'), findsOneWidget);
    });

    testWidgets('lets the user retry after a failure', (tester) async {
      when(() => cubit.state).thenReturn(const OfflineMapFailure());
      when(cubit.load).thenAnswer((_) async {});

      await pumpGate(tester);
      await tester.tap(find.text('Try again'));

      verify(cubit.load).called(1);
    });

    testWidgets('is translated to Spanish', (tester) async {
      when(() => cubit.state).thenReturn(const OfflineMapFailure());

      await pumpGate(tester, locale: const Locale('es'));

      expect(find.text('Reintentar'), findsOneWidget);
    });
  });
}
