import 'package:sync_engine/src/models.dart';

/// Remote side of the sync.
///
/// Every method throws [SyncUnavailable] when the server cannot be reached,
/// times out or answers with a 5xx error.
abstract interface class SyncApi {
  Future<PushResult> push(PendingOperation operation);

  Future<ChangesPage> pull({String? cursor});

  /// Stores the file attached to [record], such as the image of a photo, and
  /// returns the address the record points to. Sending the same record again
  /// replaces the file and returns the same address.
  Future<String> upload(RecordKey record, List<int> bytes);

  /// Reads a file stored with [upload].
  ///
  /// Throws a [StateError] if there is no file at [url].
  Future<List<int>> download(String url);
}
