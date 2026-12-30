import 'package:sync_engine/src/models.dart';

/// Local side of the sync, implemented over the app database.
abstract interface class SyncStore {
  /// Moves operations left in `sending` by a closed app back to `pending`.
  Future<void> recoverInterrupted();

  /// Every operation in the outbox that this engine handles, in `seq` order.
  Future<List<PendingOperation>> operations();

  /// Increases `attempts`, sets `sending` and returns the operation as it is
  /// now stored. Runs right before every request.
  ///
  /// Returns null if the operation no longer exists.
  Future<PendingOperation?> markSending(PendingOperation operation);

  /// The file that must reach the server before [operation], or null if it
  /// has none or it is already uploaded.
  Future<List<int>?> attachmentOf(PendingOperation operation);

  /// Stores the address of the uploaded file in the record and in the
  /// operation, and returns the operation as it is now stored.
  Future<PendingOperation> markUploaded(PendingOperation operation, String url);

  /// Removes the operation, stores [version] in the record and uses it as the
  /// base of the next operations of the same record. An accepted `delete`
  /// removes the record.
  Future<void> markAccepted(PendingOperation operation, {required int version});

  /// Puts the operation back in `pending` until [nextAttemptAt].
  Future<void> markRetry(
    PendingOperation operation, {
    required DateTime nextAttemptAt,
    required String error,
  });

  /// Keeps the server copy for the user to decide.
  Future<void> markConflict(PendingOperation operation, RemoteRecord remote);

  Future<void> markFailed(PendingOperation operation, {required String error});

  Future<String?> readCursor();

  /// Applies one page of remote changes and its cursor in one transaction.
  ///
  /// Records with operations in the outbox are left untouched: the local
  /// change is sent first and the server reports a conflict if needed.
  Future<void> applyRemote(
    List<RemoteRecord> changes, {
    required String cursor,
  });
}
