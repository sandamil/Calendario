import 'package:material_ui/material_ui.dart';

import '../services/location_service.dart';

abstract interface class NoteDraft {
  DateTime get startTime;
  DateTime get endTime;
  bool get isImportant;
  String get notificationMode;
  bool get alarmaCreada;
  String get recurrence;
  List<String> get categorias;
  double? get latitude;
  double? get longitude;
  DateTime get alarmTime;
}

abstract interface class NoteFields {
  TextEditingController get title;
  TextEditingController get site;
  TextEditingController get notes;
  void setStartTime(DateTime value);
  void setEndTime(DateTime value);
  void toggleImportant();
  void setNotificationMode(String value);
  void setAlarmaCreada(bool value);
  void setAlarmaTime(DateTime value);
  void setAlarmaActivadaString(String value);
  void applyUbicacion(SavedLocation location);
  void setCategorias(List<String> value);
  void limpiarCoordenadas();
  void setRecurrence(String value);
}
