part of 'plot_form_cubit.dart';

enum PlotFormStatus { editing, saving, saved, failure }

final class PlotFormState extends Equatable {
  const new({
    this.name = '',
    this.crop = '',
    this.boundary = const [],
    this.status = PlotFormStatus.editing,
    this.showErrors = false,
  });

  final String name;
  final String crop;

  /// Corners of the outline, in the order they were tapped.
  final List<GeoPoint> boundary;

  final PlotFormStatus status;

  /// Whether to show what is missing, after a first attempt to save.
  final bool showErrors;

  double get areaHa => geo.areaHa(boundary);

  bool get nameMissing => name.trim().isEmpty;

  bool get boundaryIncomplete => boundary.length < 3;

  bool get isValid => !nameMissing && !boundaryIncomplete;

  PlotFormState copyWith({
    String? name,
    String? crop,
    List<GeoPoint>? boundary,
    PlotFormStatus? status,
    bool? showErrors,
  }) => PlotFormState(
    name: name ?? this.name,
    crop: crop ?? this.crop,
    boundary: boundary ?? this.boundary,
    // Any change brings the form back to editing after a failure.
    status: status ?? PlotFormStatus.editing,
    showErrors: showErrors ?? this.showErrors,
  );

  @override
  List<Object?> get props => [name, crop, boundary, status, showErrors];
}
