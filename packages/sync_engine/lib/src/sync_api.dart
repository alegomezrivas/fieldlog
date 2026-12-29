import 'package:sync_engine/src/models.dart';

/// Remote side of the sync.
///
/// Both methods throw [SyncUnavailable] when the server cannot be reached,
/// times out or answers with a 5xx error.
abstract interface class SyncApi {
  Future<PushResult> push(PendingOperation operation);

  Future<ChangesPage> pull({String? cursor});
}
