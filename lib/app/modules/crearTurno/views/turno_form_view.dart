import 'package:calendario2/app/components/editor_guard.dart';

import '../../notas/services/notificaciones_service.dart';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:calendario2/app/components/custom_dialog.dart';
import 'package:calendario2/app/data/model/turno_type.dart';
import 'package:calendario2/config/theme/calendar_surfaces.dart';

import 'package:calendario2/config/util/app_utils.dart';
import 'package:calendario2/config/util/date_utils.dart';
import 'package:calendario2/config/util/hex_color.dart';
import 'package:calendario2/config/util/validation_utils.dart';
import 'package:flex_color_picker/flex_color_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../home/providers/calendar_providers.dart';

class TurnoFormView extends ConsumerStatefulWidget {
  const TurnoFormView({super.key, this.turno});

  final TurnoType? turno;

  @override
  ConsumerState<TurnoFormView> createState() => _TurnoFormViewState();
}

class _TurnoFormViewState extends ConsumerState<TurnoFormView> {
  late final TextEditingController _abreviaturaController;
  late final TextEditingController _tituloController;

  late String _inicio;
  late String _fin;
  late Color _color;

  bool _recordatorioActivado = false;
  int _minutosAntes = 0;
  String _modoAviso = 'notificacion';
  bool _guardando = false;

  bool get _esEdicion => widget.turno != null;

  @override
  void initState() {
    super.initState();

    final turno = widget.turno;
    _abreviaturaController = TextEditingController(text: turno?.title ?? '');
    _tituloController = TextEditingController(text: turno?.description ?? '');

    _inicio = turno?.startHour ?? DateTime.now().formatDateTime24H;
    _fin =
        turno?.endHour ??
        DateTime.now().add(const Duration(hours: 1)).formatDateTime24H;

    _color = turno?.color != null
        ? HexColor(turno!.color!)
        : const Color(0xff4885df);
    _recordatorioActivado = turno?.reminderEnabled ?? false;
    _minutosAntes = turno?.reminderMinutesBefore ?? 0;
    _modoAviso = turno?.reminderMode ?? 'notificacion';
  }

  @override
  void dispose() {
    _abreviaturaController.dispose();
    _tituloController.dispose();
    super.dispose();
  }

  Future<void> _seleccionarHora({required bool esInicio}) async {
    final valorActual = esInicio ? _inicio : _fin;
    final partes = valorActual.split(':');
    var horaInicial = TimeOfDay.now();

    if (partes.length == 2) {
      final hora = int.tryParse(partes[0]);
      final minuto = int.tryParse(partes[1]);

      if (hora != null &&
          minuto != null &&
          hora >= 0 &&
          hora < 24 &&
          minuto >= 0 &&
          minuto < 60) {
        horaInicial = TimeOfDay(hour: hora, minute: minuto);
      }
    }

    final hora = await showTimePicker(
      context: context,
      initialTime: horaInicial,
      helpText: esInicio
          ? 'Selecciona hora de inicio'
          : 'Selecciona hora de fin',
      cancelText: 'Cancelar',
      confirmText: 'Ok',
    );

    if (hora == null || !mounted) return;

    setState(() {
      if (esInicio) {
        _inicio =
            '${hora.hour.toString().padLeft(2, '0')}:${hora.minute.toString().padLeft(2, '0')}';
      } else {
        _fin =
            '${hora.hour.toString().padLeft(2, '0')}:${hora.minute.toString().padLeft(2, '0')}';
      }
    });
  }

  Future<void> _seleccionarColor() async {
    Color colorTemporal = _color;

    final colorElegido = await showDialog<Color>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final theme = Theme.of(context);

            return AlertDialog(
              backgroundColor: theme.cardColor,
              scrollable: true,
              content: SizedBox(
                width: 320,

                child: ColorPicker(
                  color: colorTemporal,
                  onColorChanged: (color) {
                    setDialogState(() {
                      colorTemporal = color;
                    });
                  },
                  width: 40,
                  height: 40,
                  borderRadius: 5.r,
                  spacing: 5,
                  runSpacing: 5,
                  wheelDiameter: 155,
                  heading: const Text('Selecciona color'),
                  subheading: const Text('Selecciona tono color'),
                  showMaterialName: false,
                  showColorName: false,
                  showColorCode: false,
                  copyPasteBehavior: const ColorPickerCopyPasteBehavior(
                    longPressMenu: false,
                  ),
                  pickersEnabled: const <ColorPickerType, bool>{
                    ColorPickerType.both: false,
                    ColorPickerType.primary: true,
                    ColorPickerType.accent: true,
                    ColorPickerType.bw: false,
                    ColorPickerType.custom: true,
                    ColorPickerType.wheel: false,
                  },
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancelar'),
                ),
                TextButton(
                  onPressed: () =>
                      Navigator.of(dialogContext).pop(colorTemporal),
                  child: const Text('Aceptar'),
                ),
              ],
            );
          },
        );
      },
    );

    if (colorElegido == null || !mounted) return;

    setState(() {
      _color = colorElegido;
    });
  }

  Future<void> _guardar() async {
    if (!ValidationUtils.isValidString(_tituloController.text)) {
      MyCustomDialog.alertaError(
        'Escribe un nombre válido para el turno.',
        duracion: 3,
        context: context,
      );
      return;
    }

    if (_guardando) return;

    setState(() {
      _guardando = true;
    });

    try {
      final turno = TurnoType(
        id: widget.turno?.id,
        title: _abreviaturaController.text,
        description: _tituloController.text.trim(),
        startHour: _inicio,
        endHour: _fin,
        color: _color.toARGB32().toRadixString(16),
        reminderEnabled: _recordatorioActivado,
        reminderMinutesBefore: _minutosAntes,
        reminderMode: _modoAviso,
      );

      if (_esEdicion) {
        await ref.read(turnoTypesProvider.notifier).updateTurno(turno);
      } else {
        await ref.read(turnoTypesProvider.notifier).addTurno(turno);
      }

      if (!mounted) return;

      final resultado = ref.read(turnoTypesProvider);

      if (resultado.hasError) {
        MyCustomDialog.alertaError(
          'No se pudo guardar el tipo de turno. Comprueba los datos e inténtalo de nuevo.',
          duracion: 4,
          context: context,
        );
        return;
      }

      if (_esEdicion) {
        await ref.read(cuadranteMapProvider.notifier).reload();
        if (!mounted) return;
      }

      final turnosGuardados = resultado.asData?.value ?? const <TurnoType>[];
      final guardadoConfirmado = _esEdicion
          ? turnosGuardados.any((item) => item.id == turno.id)
          : turnosGuardados.any(
              (item) =>
                  item.title == turno.title &&
                  item.description == turno.description &&
                  item.startHour == turno.startHour &&
                  item.endHour == turno.endHour &&
                  item.color == turno.color &&
                  item.reminderEnabled == turno.reminderEnabled &&
                  item.reminderMinutesBefore == turno.reminderMinutesBefore &&
                  item.reminderMode == turno.reminderMode,
            );

      if (!guardadoConfirmado) {
        MyCustomDialog.alertaError(
          'No se ha podido confirmar el guardado del tipo de turno. Comprueba si ya existe y vuelve a intentarlo.',
          duracion: 4,
          context: context,
        );
        return;
      }

      context.pop();
    } catch (error) {
      if (!mounted) return;

      MyCustomDialog.alertaError(
        'No se pudo guardar el tipo de turno: $error',
        duracion: 4,
        context: context,
      );
    } finally {
      if (mounted) {
        setState(() {
          _guardando = false;
        });
      }
    }
  }

  String get _duration {
    int? minutes(String value) {
      final parts = value.split(':');
      if (parts.length != 2) return null;
      final h = int.tryParse(parts.first), m = int.tryParse(parts.last);
      if (h == null || m == null || h < 0 || m < 0 || h > 23 || m > 59) {
        return null;
      }
      return h * 60 + m;
    }

    final a = minutes(_inicio), b = minutes(_fin);
    if (a == null || b == null || a == b) return '';
    final d = (b - a) % 1440;
    return [
      if (d >= 60) '${d ~/ 60} h',
      if (d % 60 != 0) '${d % 60} min',
      if (b < a) '· Termina al día siguiente',
    ].join(' ');
  }

  Record get snapshot => (
    _tituloController.text,
    _abreviaturaController.text,
    _inicio,
    _fin,
    _color,
    _recordatorioActivado,
    _minutosAntes,
    _modoAviso,
  );
  late final Record initial = snapshot;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), dark = theme.brightness == Brightness.dark;
    final bg = CalendarSurfaces.background(dark),
        panel = CalendarSurfaces.panel(dark);
    final ink = theme.colorScheme.onSurface, muted = ink.withValues(alpha: .70);
    final blue = CalendarSurfaces.accent(dark);
    final name = _tituloController.text.trim(),
        code = _abreviaturaController.text.trim().toUpperCase();
    final duration = _duration;
    final motion = CalendarSurfaces.motion(context);
    final line = CalendarSurfaces.divider(ink);
    Widget section(String title, List<Widget> children) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 18, 6, 7),
          child: Text(
            title,
            style: TextStyle(
              fontSize: 14,
              color: muted,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Material(
          color: panel,
          clipBehavior: Clip.antiAlias,
          borderRadius: BorderRadius.circular(16),
          child: Column(children: children),
        ),
      ],
    );
    Widget field(
      TextEditingController controller,
      String label,
      String hint,
      int length,
    ) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
      child: TextField(
        controller: controller,
        maxLength: length,
        textCapitalization: length == 3
            ? TextCapitalization.characters
            : TextCapitalization.sentences,
        textInputAction: length == 3
            ? TextInputAction.done
            : TextInputAction.next,
        style: TextStyle(color: ink, fontSize: 16, fontWeight: FontWeight.w500),
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          counterText: '',
          filled: false,
          labelStyle: TextStyle(color: muted, fontSize: 15),
          floatingLabelStyle: TextStyle(color: blue),
          contentPadding: const EdgeInsets.symmetric(vertical: 10),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
        ),
      ),
    );
    Widget clock(bool start) {
      final time = start ? _inicio : _fin;
      return ListTile(
        onTap: () => _seleccionarHora(esInicio: start),
        title: Text(
          start ? 'Inicio' : 'Fin',
          style: TextStyle(fontSize: 16, color: ink),
        ),
        trailing: Container(
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(9),
          ),
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
          child: Text(
            time.isEmpty ? '--:--' : time,
            style: TextStyle(
              fontFamily: 'Roboto',
              fontWeight: FontWeight.w600,
              color: blue,
              fontSize: 16,
            ),
          ),
        ),
      );
    }

    return EditorGuard(
      dirty: snapshot != initial,
      busy: _guardando,
      child: GestureDetector(
        onTap: AppUtils.dismissKeyboard,
        behavior: HitTestBehavior.translucent,
        child: Scaffold(
          backgroundColor: bg,
          appBar: AppBar(
            backgroundColor: bg,
            surfaceTintColor: Colors.transparent,
            leading: IconButton(
              tooltip: 'Cerrar',
              icon: Icon(Icons.close_rounded, color: ink),
              onPressed: _guardando ? null : () => Navigator.maybePop(context),
            ),
            titleSpacing: 0,
            centerTitle: true,
            title: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                _esEdicion ? 'Editar turno' : 'Crear turno',
                style: CalendarSurfaces.title(ink),
              ),
            ),
            actions: [
              IconButton(
                tooltip: _esEdicion ? 'Guardar cambios' : 'Crear turno',
                onPressed: _guardando ? null : _guardar,
                icon: _guardando
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(Icons.check_circle_rounded, color: blue, size: 30),
              ),
            ],
          ),
          body: SafeArea(
            top: false,
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 580),
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 30),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AnimatedContainer(
                        duration: motion,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Color.alphaBlend(
                            _color.withValues(alpha: dark ? .17 : .11),
                            panel,
                          ),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          children: [
                            AnimatedContainer(
                              duration: motion,
                              width: 50,
                              height: 50,
                              alignment: Alignment.center,
                              padding: const EdgeInsets.all(5),
                              decoration: BoxDecoration(
                                color: _color,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: ink.withValues(alpha: .10),
                                ),
                              ),
                              child: FittedBox(
                                child: Text(
                                  code.isEmpty ? '–' : code,
                                  style: TextStyle(
                                    color: _color.computeLuminance() > .18
                                        ? Colors.black
                                        : Colors.white,
                                    fontSize: 21,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    name.isEmpty ? 'Nuevo turno' : name,
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                      color: ink,
                                    ),
                                  ),
                                  Text(
                                    _inicio.isEmpty && _fin.isEmpty
                                        ? 'Sin horario'
                                        : '$_inicio – $_fin',
                                    style: TextStyle(
                                      color: muted,
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (_recordatorioActivado && !kIsWeb)
                              Icon(
                                Icons.notifications_active_outlined,
                                color: ink,
                                size: 20,
                              ),
                          ],
                        ),
                      ),
                      section('Tipo de turno', [
                        field(_tituloController, 'Nombre', 'Ej. Mañana', 12),
                        line,
                        field(
                          _abreviaturaController,
                          'Abreviatura',
                          'Ej. M',
                          3,
                        ),
                        line,
                        ListTile(
                          title: Text(
                            'Color',
                            style: TextStyle(color: ink, fontSize: 16),
                          ),
                          onTap: _seleccionarColor,
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 26,
                                height: 26,
                                decoration: BoxDecoration(
                                  color: _color,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: ink.withValues(alpha: .18),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Icon(Icons.chevron_right_rounded, color: muted),
                            ],
                          ),
                        ),
                      ]),
                      section('Horario', [clock(true), line, clock(false)]),
                      if (duration.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(6, 8, 6, 0),
                          child: Text(
                            duration,
                            style: TextStyle(fontSize: 13, color: muted),
                          ),
                        ),
                      section('Avisos', [
                        if (kIsWeb)
                          ListTile(
                            leading: Icon(
                              Icons.notifications_off_outlined,
                              color: muted,
                            ),
                            title: Text(
                              'Los avisos de turno están disponibles en Android.',
                              style: TextStyle(color: muted, fontSize: 14),
                            ),
                          )
                        else ...[
                          SwitchListTile.adaptive(
                            title: Text(
                              'Recordatorio del turno',
                              style: TextStyle(fontSize: 16, color: ink),
                            ),
                            value: _recordatorioActivado,
                            activeTrackColor: blue,
                            onChanged: (value) async {
                              setState(() => _recordatorioActivado = value);
                              if (value) {
                                final avisos = NotificacionesService.instance;
                                if (!await avisos.pedirPermiso() &&
                                    mounted &&
                                    _recordatorioActivado) {
                                  avisos.advertir(
                                    'Avisos de turno pendientes. Activa las notificaciones.',
                                  );
                                }
                              }
                            },
                          ),
                          if (_recordatorioActivado) ...[
                            line,
                            _choice<String>('Tipo de aviso', _modoAviso, {
                              'notificacion': 'Notificación',
                              'alarma': 'Alarma',
                            }, (v) => _modoAviso = v),
                            line,
                            _choice<int>('Cuándo avisar', _minutosAntes, {
                              0: 'Al comenzar el turno',
                              5: '5 minutos antes',
                              15: '15 minutos antes',
                              30: '30 minutos antes',
                              60: '1 hora antes',
                              if (![0, 5, 15, 30, 60].contains(_minutosAntes))
                                _minutosAntes: '$_minutosAntes minutos antes',
                            }, (v) => _minutosAntes = v),
                          ],
                        ],
                      ]),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _choice<T>(
    String label,
    T value,
    Map<T, String> options,
    ValueChanged<T> update,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: DropdownButtonFormField<T>(
        initialValue: value,
        style: TextStyle(
          fontFamily: 'Roboto',
          fontSize: 16,
          color: Theme.of(context).colorScheme.onSurface,
        ),
        isExpanded: true,
        decoration: InputDecoration(
          labelText: label,
          labelStyle: TextStyle(
            color: Theme.of(context).colorScheme.onSurface
                .withValues(alpha: .70),
          ),
          filled: false,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          contentPadding: EdgeInsets.zero,
        ),
        items: [
          for (final e in options.entries)
            DropdownMenuItem(
              value: e.key,
              child: Text(e.value, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (v) {
          if (v != null) setState(() => update(v));
        },
      ),
    );
  }
}
