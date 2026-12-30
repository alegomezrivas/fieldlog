import 'package:equatable/equatable.dart';
import 'package:field_repository/src/models/sync_status.dart';

/// A photo of a visit as the rest of the app sees it.
final class Photo extends Equatable {
  const new({
    required this.id,
    required this.visitId,
    required this.localPath,
    required this.remoteUrl,
    required this.takenAt,
    required this.version,
    required this.syncStatus,
  });

  final String id;
  final String visitId;

  /// File name in the photos folder of the app, or null until a photo that
  /// came from the server is downloaded.
  final String? localPath;

  /// Address of the file on the server, or null until it is uploaded.
  final String? remoteUrl;

  final DateTime? takenAt;

  /// Last version confirmed by the server, or 0 if it was never synced.
  final int version;
  final SyncStatus syncStatus;

  /// Body sent to the server for this photo. The file goes separately.
  Map<String, Object?> toPayload() => {
    'id': id,
    'visitId': visitId,
    'remoteUrl': remoteUrl,
    'takenAt': takenAt?.toIso8601String(),
  };

  @override
  List<Object?> get props => [
    id,
    visitId,
    localPath,
    remoteUrl,
    takenAt,
    version,
    syncStatus,
  ];
}
