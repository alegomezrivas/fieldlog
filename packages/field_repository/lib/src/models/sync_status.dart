/// What the user sees about the sync of a record.
///
/// It is calculated from the outbox and never stored.
enum SyncStatus {
  /// The server has every change of the record.
  synced,

  /// At least one change is waiting to be sent, or is being sent.
  pending,

  /// The server holds a different version that the user has to resolve.
  conflict,

  /// The server rejected a change and it will not be retried on its own.
  failed,
}
