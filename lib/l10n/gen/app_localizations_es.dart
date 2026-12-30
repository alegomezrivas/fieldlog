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

  @override
  String get photosTitle => 'Fotos';

  @override
  String get addPhoto => 'Añadir foto';

  @override
  String get takePhoto => 'Hacer una foto';

  @override
  String get chooseFromGallery => 'Elegir de la galería';

  @override
  String get photoError => 'No se pudo añadir o eliminar la foto.';

  @override
  String get photoOnServer =>
      'Está en el servidor. Se descarga cuando haya conexión.';

  @override
  String get deletePhotoTitle => '¿Eliminar esta foto?';

  @override
  String get reviewChanges => 'Revisar cambios';

  @override
  String get issuesTitle => 'Cambios por revisar';

  @override
  String get issuesEmpty =>
      'No hay nada que revisar. Todos los cambios están en el servidor o en camino.';

  @override
  String get issuePlot => 'Parcela';

  @override
  String get issueVisit => 'Visita';

  @override
  String get issuePhoto => 'Foto';

  @override
  String get issueChangedElsewhere =>
      'Se cambió en otro dispositivo después de que la editaras.';

  @override
  String get issueDeletedElsewhere =>
      'Se eliminó en otro dispositivo después de que la editaras.';

  @override
  String issueRejected(String reason) {
    return 'El servidor lo rechazó: $reason';
  }

  @override
  String get issueMine => 'La tuya';

  @override
  String get issueTheirs => 'Servidor';

  @override
  String get issueDeleted => 'Eliminada';

  @override
  String get keepMine => 'Quedarme con la mía';

  @override
  String get keepTheirs => 'Usar la del servidor';

  @override
  String get retryChange => 'Enviar de nuevo';

  @override
  String get discardChange => 'Descartar';

  @override
  String get issueActionError =>
      'No se pudo aplicar esa opción. Inténtalo de nuevo.';

  @override
  String get moreOptions => 'Más opciones';

  @override
  String get demoTitle => 'Panel de demostración';

  @override
  String get demoIntro =>
      'El servidor de esta demostración funciona dentro de la app. Haz que falle, o cambia datos como si fuera otro dispositivo, y mira cómo responde la app.';

  @override
  String demoStats(int records, int requests) {
    return '$records registros en el servidor · $requests peticiones recibidas';
  }

  @override
  String get demoNetwork => 'Red';

  @override
  String get demoOffline => 'Sin conexión';

  @override
  String get demoOfflineHint =>
      'Todas las peticiones fallan como si no hubiera red.';

  @override
  String get demoFailureRate => 'Errores del servidor (500)';

  @override
  String get demoLatency => 'Tiempo de respuesta';

  @override
  String demoSeconds(double seconds) {
    final intl.NumberFormat secondsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String secondsString = secondsNumberFormat.format(seconds);

    return '$secondsString s';
  }

  @override
  String get demoNextChange => 'Próximo cambio enviado';

  @override
  String get demoLoseAnswer => 'Perder la respuesta';

  @override
  String get demoLoseAnswerHint =>
      'El servidor aplica el cambio, pero su respuesta nunca llega. La app lo envía otra vez sin duplicarlo.';

  @override
  String get demoReject => 'Rechazarlo';

  @override
  String get demoRejectHint =>
      'El servidor rechaza el cambio. Queda en Cambios por revisar.';

  @override
  String get demoOtherDevice => 'Otro dispositivo';

  @override
  String get demoRenamePlot => 'Renombrar una parcela';

  @override
  String get demoRenamePlotHint =>
      'Edita la misma parcela aquí antes de sincronizar para provocar un conflicto.';

  @override
  String get demoDeletePlot => 'Eliminar una parcela';

  @override
  String get demoAddVisit => 'Añadir una visita';

  @override
  String get demoArmed => 'Listo. Se aplica al próximo cambio que se envíe.';

  @override
  String get demoNoPlots => 'El servidor no tiene parcelas.';

  @override
  String demoRenamed(String name) {
    return '$name se renombró en otro dispositivo.';
  }

  @override
  String demoDeleted(String name) {
    return '$name se eliminó en otro dispositivo.';
  }

  @override
  String demoVisitAdded(String name) {
    return 'Se añadió una visita a $name en otro dispositivo.';
  }
}
