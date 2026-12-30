import 'dart:io';

import 'package:field_repository/field_repository.dart';
import 'package:fieldlog/l10n/l10n.dart';
import 'package:fieldlog/map/sync_status_colors.dart';
import 'package:fieldlog/photos/photo_files.dart';
import 'package:fieldlog/photos/photo_images.dart';
import 'package:fieldlog/photos/photo_source.dart';
import 'package:fieldlog/visit_photos/cubit/visit_photos_cubit.dart';
import 'package:fieldlog/visit_photos/view/photo_viewer_page.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

const _thumbSize = 88.0;

/// A row of the photos of a visit, with a button to add one.
class VisitPhotosSection extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return BlocConsumer<VisitPhotosCubit, VisitPhotosState>(
      listenWhen: (previous, current) => current.failed && !previous.failed,
      listener: (context, state) => ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.photoError))),
      builder: (context, state) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Text(l10n.photosTitle, style: Theme.of(context).textTheme.titleSmall),
          SizedBox(
            height: _thumbSize,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final photo in state.photos)
                  _Thumb(key: ValueKey(photo.id), photo: photo),
                for (final name in state.staged)
                  _StagedThumb(key: ValueKey(name), fileName: name),
                _AddButton(busy: state.busy),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Thumb extends StatefulWidget {
  const new({required this.photo, super.key});

  final Photo photo;

  @override
  State<_Thumb> createState() => _ThumbState();
}

class _ThumbState extends State<_Thumb> {
  late Future<File?> _file;

  @override
  void initState() {
    super.initState();
    _file = context.read<PhotoImages>().fileOf(widget.photo);
  }

  @override
  void didUpdateWidget(_Thumb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.photo.localPath != widget.photo.localPath) {
      _file = context.read<PhotoImages>().fileOf(widget.photo);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final status = widget.photo.syncStatus;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: InkWell(
        onTap: () => _open(context),
        child: SizedBox.square(
          dimension: _thumbSize,
          child: Stack(
            fit: StackFit.expand,
            children: [
              FutureBuilder<File?>(
                future: _file,
                builder: (context, snapshot) {
                  final file = snapshot.data;
                  if (file == null) {
                    return _Placeholder(
                      loading: snapshot.connectionState != ConnectionState.done,
                    );
                  }
                  return _Image(file: file);
                },
              ),
              if (status != SyncStatus.synced)
                PositionedDirectional(
                  top: 4,
                  end: 4,
                  child: Icon(
                    Icons.circle,
                    size: 12,
                    color: status.color(scheme),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _open(BuildContext context) async {
    final file = await _file;
    if (file == null || !context.mounted) return;
    await Navigator.of(context).push(
      PhotoViewerPage.route(
        file: file,
        onDelete: () =>
            context.read<VisitPhotosCubit>().delete(widget.photo.id),
      ),
    );
  }
}

class _StagedThumb extends StatelessWidget {
  const new({required this.fileName, super.key});

  final String fileName;

  @override
  Widget build(BuildContext context) {
    final file = context.read<PhotoFiles>().fileOf(fileName);
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: SizedBox.square(
        dimension: _thumbSize,
        child: Stack(
          fit: StackFit.expand,
          children: [
            _Image(file: file),
            PositionedDirectional(
              top: 0,
              end: 0,
              child: IconButton.filledTonal(
                tooltip: context.l10n.delete,
                iconSize: 16,
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.close),
                onPressed: () =>
                    context.read<VisitPhotosCubit>().unstage(fileName),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Image extends StatelessWidget {
  const new({required this.file});

  final File file;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Image.file(
        file,
        fit: BoxFit.cover,
        cacheWidth: 300,
        errorBuilder: (_, _, _) => const _Placeholder(loading: false),
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const new({required this.loading});

  final bool loading;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Center(
        child: loading
            ? const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Tooltip(
                message: context.l10n.photoOnServer,
                child: const Icon(Icons.cloud_download_outlined),
              ),
      ),
    );
  }
}

class _AddButton extends StatelessWidget {
  const new({required this.busy});

  final bool busy;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SizedBox.square(
      dimension: _thumbSize,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          padding: EdgeInsets.zero,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        onPressed: busy ? null : () => _choose(context),
        child: busy
            ? const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Tooltip(
                message: l10n.addPhoto,
                child: const Icon(Icons.add_a_photo_outlined),
              ),
      ),
    );
  }

  Future<void> _choose(BuildContext context) async {
    final l10n = context.l10n;
    final cubit = context.read<VisitPhotosCubit>();
    final origin = await showModalBottomSheet<PhotoOrigin>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: Text(l10n.takePhoto),
              onTap: () => Navigator.of(context).pop(PhotoOrigin.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(l10n.chooseFromGallery),
              onTap: () => Navigator.of(context).pop(PhotoOrigin.gallery),
            ),
          ],
        ),
      ),
    );
    if (origin != null) await cubit.add(origin);
  }
}
