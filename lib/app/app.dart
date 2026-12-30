import 'dart:async';

import 'package:field_repository/field_repository.dart';
import 'package:fieldlog/demo/demo_controls.dart';
import 'package:fieldlog/l10n/l10n.dart';
import 'package:fieldlog/location/location_service.dart';
import 'package:fieldlog/map/field_map.dart';
import 'package:fieldlog/offline_map/cubit/offline_map_cubit.dart';
import 'package:fieldlog/offline_map/data/offline_map_installer.dart';
import 'package:fieldlog/photos/photo_files.dart';
import 'package:fieldlog/photos/photo_images.dart';
import 'package:fieldlog/photos/photo_source.dart';
import 'package:fieldlog/plots/view/plots_page.dart';
import 'package:fieldlog/sync/bloc/sync_bloc.dart';
import 'package:fieldlog/sync_issues/bloc/sync_issues_bloc.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// Everything the app needs from outside the widget tree.
final class AppDependencies {
  const new({
    required this.mapInstaller,
    required this.mapRenderer,
    required this.plots,
    required this.visits,
    required this.photos,
    required this.photoFiles,
    required this.photoSource,
    required this.photoImages,
    required this.location,
    required this.sync,
    required this.outbox,
    required this.issues,
    required this.demo,
  });

  final OfflineMapInstaller mapInstaller;
  final MapRenderer mapRenderer;
  final PlotRepository plots;
  final VisitRepository visits;
  final PhotoRepository photos;
  final PhotoFiles photoFiles;
  final PhotoSource photoSource;
  final PhotoImages photoImages;
  final LocationService location;
  final SyncRunner sync;
  final Stream<OutboxSummary> Function() outbox;
  final SyncIssueActions issues;
  final DemoControls demo;
}

class App extends StatelessWidget {
  const new({required this.dependencies, super.key});

  final AppDependencies dependencies;

  @override
  Widget build(BuildContext context) {
    final deps = dependencies;
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider.value(value: deps.mapInstaller),
        RepositoryProvider.value(value: deps.mapRenderer),
        RepositoryProvider.value(value: deps.plots),
        RepositoryProvider.value(value: deps.visits),
        RepositoryProvider.value(value: deps.photos),
        RepositoryProvider.value(value: deps.photoFiles),
        RepositoryProvider.value(value: deps.photoSource),
        RepositoryProvider.value(value: deps.photoImages),
        RepositoryProvider.value(value: deps.location),
        RepositoryProvider.value(value: deps.issues),
        RepositoryProvider.value(value: deps.demo),
      ],
      child: MultiBlocProvider(
        providers: [
          // The map files are prepared once and shared by every screen.
          BlocProvider(
            create: (_) {
              final cubit = OfflineMapCubit(installer: deps.mapInstaller);
              unawaited(cubit.load());
              return cubit;
            },
          ),
          BlocProvider(
            create: (_) =>
                SyncBloc(sync: deps.sync, outbox: deps.outbox())
                  ..add(const SyncStarted()),
          ),
        ],
        child: const _SyncOnResume(child: AppView()),
      ),
    );
  }
}

class AppView extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FieldLog',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF175A3C)),
      ),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const PlotsPage(),
    );
  }
}

/// Syncs when the app comes back to the foreground, where the network may
/// have changed while it was away.
class _SyncOnResume extends StatefulWidget {
  const new({required this.child});

  final Widget child;

  @override
  State<_SyncOnResume> createState() => _SyncOnResumeState();
}

class _SyncOnResumeState extends State<_SyncOnResume> {
  late final AppLifecycleListener _listener;

  @override
  void initState() {
    super.initState();
    _listener = AppLifecycleListener(onResume: _onResume);
  }

  void _onResume() => context.read<SyncBloc>().add(const SyncRequested());

  @override
  void dispose() {
    _listener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
