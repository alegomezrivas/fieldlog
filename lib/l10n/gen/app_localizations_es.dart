// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get mapTitle => 'Parcelas';

  @override
  String get mapLoading => 'Preparando el mapa sin conexión…';

  @override
  String get mapError => 'No se pudo cargar el mapa sin conexión.';

  @override
  String get retry => 'Reintentar';

  @override
  String get save => 'Guardar';

  @override
  String get cancel => 'Cancelar';

  @override
  String get delete => 'Eliminar';

  @override
  String get saveError => 'No se pudieron guardar los cambios.';

  @override
  String get plotsTitle => 'Parcelas';

  @override
  String get showList => 'Ver como lista';

  @override
  String get showMap => 'Ver en el mapa';

  @override
  String get plotsEmpty => 'Aún no hay parcelas. Dibuja la primera en el mapa.';

  @override
  String get plotsError => 'No se pudieron cargar las parcelas.';

  @override
  String plotSubtitle(String crop, String area) {
    return '$crop · $area ha';
  }

  @override
  String areaValue(String area) {
    return '$area ha';
  }

  @override
  String get newPlot => 'Nueva parcela';

  @override
  String get editPlot => 'Editar parcela';

  @override
  String get plotNameLabel => 'Nombre';

  @override
  String get plotCropLabel => 'Cultivo';

  @override
  String get plotAreaLabel => 'Superficie';

  @override
  String get plotNameRequired => 'Escribe un nombre';

  @override
  String get plotBoundaryHint =>
      'Toca el mapa para marcar las esquinas de la parcela';

  @override
  String get plotBoundaryRequired => 'Marca al menos 3 esquinas en el mapa';

  @override
  String get undoPoint => 'Deshacer la última esquina';

  @override
  String get clearPoints => 'Borrar el contorno';

  @override
  String deletePlotTitle(String name) {
    return '¿Eliminar $name?';
  }

  @override
  String get deletePlotMessage => 'También se eliminan sus visitas.';

  @override
  String get deletePlotConflict =>
      'Resuelve el conflicto de esta parcela antes de eliminarla.';

  @override
  String get plotGone => 'Esta parcela ya no existe.';

  @override
  String visitsTitle(int count) {
    return 'Visitas ($count)';
  }

  @override
  String get visitsEmpty => 'Aún no hay visitas.';

  @override
  String get newVisit => 'Nueva visita';

  @override
  String get editVisit => 'Editar visita';

  @override
  String get visitTypeLabel => 'Tipo';

  @override
  String get visitNotesLabel => 'Notas';

  @override
  String get visitDateLabel => 'Fecha';

  @override
  String get visitTypeObservation => 'Observación';

  @override
  String get visitTypeIrrigation => 'Riego';

  @override
  String get visitTypeTreatment => 'Tratamiento';

  @override
  String get visitTypeHarvest => 'Cosecha';

  @override
  String get useMyLocation => 'Usar mi ubicación';

  @override
  String get locating => 'Buscando tu ubicación…';

  @override
  String locationAccuracy(int meters) {
    return 'Posición GPS, ±$meters m';
  }

  @override
  String get locationManual => 'Posición marcada en el mapa';

  @override
  String get locationMissing =>
      'Toca el mapa o usa tu ubicación para marcar dónde fue la visita.';

  @override
  String get locationDenied =>
      'No hay permiso de ubicación. Toca el mapa para marcar la posición.';

  @override
  String get locationOff =>
      'La ubicación está desactivada. Toca el mapa para marcar la posición.';

  @override
  String get locationUnavailable =>
      'No se pudo obtener tu ubicación. Toca el mapa para marcar la posición.';

  @override
  String get outsidePlot =>
      'Esta posición está fuera de la parcela. Toca el mapa para corregirla.';

  @override
  String get deleteVisitTitle => '¿Eliminar esta visita?';

  @override
  String get deleteVisitConflict =>
      'Resuelve el conflicto de esta visita antes de eliminarla.';

  @override
  String get syncStatusSynced => 'Al día';

  @override
  String get syncStatusPending => 'Pendiente de enviar';

  @override
  String get syncStatusConflict => 'En conflicto';

  @override
  String get syncStatusFailed => 'Rechazado por el servidor';

  @override
  String get syncTitle => 'Sincronización';

  @override
  String get syncSyncing => 'Sincronizando…';

  @override
  String get syncOffline =>
      'Sin conexión con el servidor. Se reintentará en breve.';

  @override
  String get syncError => 'La sincronización falló. Se reintentará en breve.';

  @override
  String get syncAllSent => 'Todos los cambios están en el servidor.';

  @override
  String syncPendingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cambios pendientes de enviar',
      one: '1 cambio pendiente de enviar',
    );
    return '$_temp0';
  }

  @override
  String syncConflictCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count conflictos por resolver',
      one: '1 conflicto por resolver',
    );
    return '$_temp0';
  }

  @override
  String syncFailedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cambios rechazados por el servidor',
      one: '1 cambio rechazado por el servidor',
    );
    return '$_temp0';
  }

  @override
  String syncLastSynced(String time) {
    return 'Última sincronización: $time';
  }

  @override
  String get syncNever => 'Aún no se ha sincronizado.';

  @override
  String get syncNow => 'Sincronizar ahora';
}
