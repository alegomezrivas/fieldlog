part of 'plots_bloc.dart';

sealed class PlotsEvent extends Equatable {
  const new();

  @override
  List<Object?> get props => [];
}

/// Starts listening to the plots. Sent again after a failure to retry.
final class PlotsSubscriptionRequested extends PlotsEvent {
  const new();
}
