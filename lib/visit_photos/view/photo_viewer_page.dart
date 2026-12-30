import 'dart:io';

import 'package:fieldlog/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

/// One photo on the whole screen, with zoom and a delete button.
class PhotoViewerPage extends StatelessWidget {
  const new({required this.file, required this.onDelete, super.key});

  final File file;
  final Future<void> Function() onDelete;

  static Route<void> route({
    required File file,
    required Future<void> Function() onDelete,
  }) => MaterialPageRoute(
    builder: (_) => PhotoViewerPage(file: file, onDelete: onDelete),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: l10n.delete,
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _confirmDelete(context),
          ),
        ],
      ),
      body: InteractiveViewer(
        maxScale: 5,
        child: Center(
          child: Image.file(
            file,
            errorBuilder: (_, _, _) =>
                const Icon(Icons.broken_image_outlined, color: Colors.white),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final l10n = context.l10n;
    final navigator = Navigator.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.deletePhotoTitle),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (!(confirmed ?? false)) return;
    await onDelete();
    navigator.pop();
  }
}
