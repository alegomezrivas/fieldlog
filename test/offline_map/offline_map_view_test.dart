import 'package:bloc_test/bloc_test.dart';
import 'package:fieldlog/l10n/gen/app_localizations.dart';
import 'package:fieldlog/offline_map/cubit/offline_map_cubit.dart';
import 'package:fieldlog/offline_map/view/offline_map_page.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

class _MockCubit extends MockCubit<OfflineMapState>
    implements OfflineMapCubit {}

void main() {
  late OfflineMapCubit cubit;

  setUp(() => cubit = _MockCubit());

  Future<void> pumpView(WidgetTester tester, {Locale? locale}) {
    return tester.pumpWidget(
      MaterialApp(
        locale: locale ?? const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: BlocProvider.value(
          value: cubit,
          child: OfflineMapView(mapBuilder: (style) => Text('map: $style')),
        ),
      ),
    );
  }

  group('OfflineMapView', () {
    testWidgets('shows progress while the map is prepared', (tester) async {
      when(() => cubit.state).thenReturn(const OfflineMapLoading());

      await pumpView(tester);

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('shows the map once it is ready', (tester) async {
      when(() => cubit.state).thenReturn(const OfflineMapReady('style'));

      await pumpView(tester);

      expect(find.text('map: style'), findsOneWidget);
    });

    testWidgets('lets the user retry after a failure', (tester) async {
      when(() => cubit.state).thenReturn(const OfflineMapFailure());
      when(cubit.load).thenAnswer((_) async {});

      await pumpView(tester);
      await tester.tap(find.text('Try again'));

      verify(cubit.load).called(1);
    });

    testWidgets('is translated to Spanish', (tester) async {
      when(() => cubit.state).thenReturn(const OfflineMapFailure());

      await pumpView(tester, locale: const Locale('es'));

      expect(find.text('Reintentar'), findsOneWidget);
    });
  });
}
