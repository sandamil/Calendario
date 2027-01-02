import 'package:calendario2/app/components/calendar_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';

import '../services/festivos_service.dart';
import '../../ayuda/wiki/wiki_screen.dart';

enum FestivosSection { festivos, eventos }

class FestivosScreen extends StatefulWidget {
  const FestivosScreen({super.key, this.section = FestivosSection.festivos});

  /// Qué parte mostrar: solo festivos o solo eventos/cumpleaños propios.
  final FestivosSection section;

  @override
  State<FestivosScreen> createState() => _FestivosScreenState();
}

class _FestivosScreenState extends State<FestivosScreen> {
  final _service = FestivosService.instance;
  String _subdivision = '';
  List<Festivo> _holidays = const [];
  List<EventoAnual> _eventos = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final subdivision = await _service.selectedSubdivision();
    final year = DateTime.now().year;
    final all = await _service.holidaysForYear(year);
    final eventos = await _service.customEvents();
    if (!mounted) return;
    setState(() {
      _subdivision = subdivision;
      _holidays = FestivosService.filterFestivos(all, subdivision);
      _eventos = eventos;
      _loading = false;
    });
  }

  Future<void> _onSubdivisionChanged(String code) async {
    await _service.setSubdivision(code);
    final all = await _service.holidaysForYear(DateTime.now().year);
    if (!mounted) return;
    setState(() {
      _subdivision = code;
      _holidays = FestivosService.filterFestivos(all, code);
    });
  }

  Future<void> _addEvento() async {
    final nombreController = TextEditingController();
    var tipo = 'local';
    var dia = DateTime(2000, 1, 1);
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => CalendarPage(
          child: AlertDialog(
            title: const Text('Añadir evento anual'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nombreController,
                  decoration: const InputDecoration(
                    labelText: 'Nombre',
                    hintText: 'Ej.: Fiesta del pueblo, Cumple de Ana…',
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: tipo,
                  decoration: const InputDecoration(labelText: 'Tipo'),
                  items: const [
                    DropdownMenuItem(
                      value: 'local',
                      child: Text('Festivo local'),
                    ),
                    DropdownMenuItem(
                      value: 'cumpleanos',
                      child: Text('Cumpleaños'),
                    ),
                    DropdownMenuItem(value: 'santo', child: Text('Santo')),
                    DropdownMenuItem(
                      value: 'aniversario',
                      child: Text('Aniversario'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) setDialogState(() => tipo = value);
                  },
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                  leading: const Icon(Icons.calendar_month_outlined),
                  title: Text(
                    'Día y mes: ${dia.day.toString().padLeft(2, '0')}/${dia.month.toString().padLeft(2, '0')}',
                  ),
                  trailing: const Icon(Icons.edit_outlined),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: dialogContext,
                      initialDate: dia,
                      firstDate: DateTime(1900),
                      lastDate: DateTime(2100),
                    );
                    if (picked != null) setDialogState(() => dia = picked);
                  },
                ),
                const Text(
                  'Se repite cada año en esa fecha (los festivos locales de un año concreto no).',
                  style: TextStyle(fontSize: 12),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('Guardar'),
              ),
            ],
          ),
        ),
      ),
    );
    final nombre = nombreController.text.trim();
    nombreController.dispose();
    if (saved != true || nombre.isEmpty || !mounted) return;
    final evento = EventoAnual(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      nombre: nombre,
      mes: dia.month,
      dia: dia.day,
      tipo: tipo,
    );
    final updated = [..._eventos, evento]
      ..sort((a, b) => (a.mes * 100 + a.dia).compareTo(b.mes * 100 + b.dia));
    await _service.saveCustomEvents(updated);
    if (!mounted) return;
    setState(() => _eventos = updated);
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Evento anual guardado')));
  }

  Future<void> _removeEvento(EventoAnual evento) async {
    final updated = _eventos.where((e) => e.id != evento.id).toList();
    await _service.saveCustomEvents(updated);
    if (!mounted) return;
    setState(() => _eventos = updated);
  }

  String _tipoLabel(String tipo) => switch (tipo) {
    'cumpleanos' => 'Cumpleaños',
    'santo' => 'Santo',
    'aniversario' => 'Aniversario',
    _ => 'Festivo local',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final year = DateTime.now().year;
    return CalendarPage(
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Volver a ajustes',
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () =>
                context.canPop() ? context.pop() : context.go('/ajustes'),
          ),
          title: Text(
            widget.section == FestivosSection.festivos
                ? 'Festivos'
                : 'Eventos y cumpleaños',
          ),
          actions: [
            IconButton(
              tooltip: 'Ayuda de esta pantalla',
              icon: const Icon(Icons.help_outline_rounded),
              onPressed: () => openWikiEntry(
                context,
                widget.section == FestivosSection.festivos
                    ? 'festivos'
                    : 'eventos',
              ),
            ),
          ],
        ),
        body: SafeArea(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: EdgeInsets.all(16.w),
                  children: [
                    if (widget.section == FestivosSection.festivos) ...[
                      Text(
                        'Comunidad autónoma',
                        style: TextStyle(
                          fontSize: 15.sp,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 8.h),
                      DropdownButtonFormField<String>(
                        initialValue: _subdivision,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          hintText: 'Elige tu comunidad',
                        ),
                        items: [
                          for (final option in FestivosService.comunidades)
                            DropdownMenuItem(
                              value: option.code,
                              child: Text(option.nombre),
                            ),
                        ],
                        onChanged: (value) {
                          if (value != null) _onSubdivisionChanged(value);
                        },
                      ),
                      SizedBox(height: 8.h),
                      Text(
                        'Los festivos de tu municipio los añades en Eventos y cumpleaños.',
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      SizedBox(height: 20.h),
                      Text(
                        'Festivos $year',
                        style: TextStyle(
                          fontSize: 17.sp,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 8.h),
                      if (_holidays.isEmpty)
                        const Text(
                          'Sin festivos cargados (comprueba tu conexión y vuelve a abrir).',
                        )
                      else
                        for (final festivo in _holidays)
                          CalendarCard(
                            child: ListTile(
                              leading: const CalendarMark(Icons.event_outlined),
                              title: Text(festivo.name),
                              subtitle: Text(
                                '${festivo.date.day}/${festivo.date.month}/${festivo.date.year} · ${festivo.isRegional ? "Autonómico" : "Nacional"}',
                              ),
                            ),
                          ),
                    ],
                    if (widget.section == FestivosSection.eventos) ...[
                      SizedBox(height: 24.h),
                      Text(
                        'Eventos anuales (locales, cumpleaños, santos…)',
                        style: TextStyle(
                          fontSize: 17.sp,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 8.h),
                      if (_eventos.isEmpty)
                        const Text(
                          'Todavía no has añadido ningún evento anual.',
                        )
                      else
                        for (final evento in _eventos)
                          CalendarCard(
                            child: ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              leading: Text(
                                evento.emoji,
                                style: TextStyle(fontSize: 20.sp),
                              ),
                              title: Text(evento.nombre),
                              subtitle: Text(
                                '${_tipoLabel(evento.tipo)} · '
                                '${evento.dia.toString().padLeft(2, '0')}/${evento.mes.toString().padLeft(2, '0')}',
                              ),
                              trailing: IconButton(
                                icon: const Icon(Icons.delete_outline),
                                tooltip: 'Eliminar evento',
                                onPressed: () => _removeEvento(evento),
                              ),
                            ),
                          ),
                      SizedBox(height: 16.h),
                      FilledButton.icon(
                        onPressed: _addEvento,
                        icon: const Icon(Icons.add),
                        label: const Text('Añadir evento anual'),
                      ),
                    ],
                    SizedBox(height: 24.h),
                  ],
                ),
        ),
      ),
    );
  }
}
