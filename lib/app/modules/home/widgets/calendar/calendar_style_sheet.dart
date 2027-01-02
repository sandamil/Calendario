part of 'calendar_view_mode_selector.dart';

class _StyleSheet extends ConsumerStatefulWidget {
  const _StyleSheet();
  @override
  ConsumerState<_StyleSheet> createState() => _StyleState();
}

class _StyleState extends ConsumerState<_StyleSheet> {
  int tab = 0;
  double? dragging;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), dark = theme.brightness == Brightness.dark;
    final ink = theme.colorScheme.onSurface,
        accent = CalendarSurfaces.accent(dark);
    final s = ref.watch(gridStyleProvider);
    void change({
      ShiftLabel? shift,
      EventLabel? event,
      ShiftTone? tone,
      int? opacity,
      bool? today,
      bool? holiday,
      bool? weekend,
      bool? reverse,
    }) {
      ref.read(gridStyleProvider.notifier).save((
        shift: shift ?? s.shift,
        event: event ?? s.event,
        tone: tone ?? s.tone,
        opacity: opacity ?? s.opacity,
        today: today ?? s.today,
        holiday: holiday ?? s.holiday,
        weekend: weekend ?? s.weekend,
        reverse: reverse ?? s.reverse,
      ));
    }

    Widget choice(
      String label,
      bool selected,
      VoidCallback tap, {
      String? sample,
    }) => Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: tap,
        borderRadius: BorderRadius.circular(13),
        child: AnimatedContainer(
          duration: CalendarSurfaces.motion(context),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            color: selected
                ? accent.withValues(alpha: .14)
                : CalendarSurfaces.background(dark),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (sample != null)
                Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: label == 'Contorno'
                        ? Colors.transparent
                        : const Color(0xff845fc8).withValues(alpha: .23),
                    border: label == 'Contorno'
                        ? Border.all(color: accent)
                        : null,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: sample == '●'
                      ? Icon(
                          label == 'Símbolo'
                              ? Icons.nightlight_round
                              : Icons.circle,
                          size: 14,
                          color: ink,
                        )
                      : Text(
                          sample,
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12, color: ink),
                        ),
                ),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? accent : ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final opacity = dragging ?? (s.opacity < 0 ? 38 : s.opacity).toDouble();
    const tabs = ['Turnos', 'Eventos', 'Fondo', 'Más'];
    const icons = [
      Icons.work_outline_rounded,
      Icons.event_note_outlined,
      Icons.palette_outlined,
      Icons.more_horiz_rounded,
    ];
    return SafeArea(
      child: Container(
        margin: const EdgeInsets.all(8),
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .64,
          maxWidth: 540,
        ),
        child: Material(
          color: CalendarSurfaces.panel(dark),
          elevation: 10,
          shadowColor: Colors.black38,
          borderRadius: BorderRadius.circular(26),
          clipBehavior: Clip.antiAlias,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(12, 2, 12, 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  height: 4,
                  width: 38,
                  margin: const EdgeInsets.only(top: 6),
                  decoration: BoxDecoration(
                    color: ink.withValues(alpha: .2),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                Row(
                  children: [
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Personalizar',
                        style: CalendarSurfaces.title(ink, 18),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Listo',
                      onPressed: () => Navigator.pop(context),
                      icon: Icon(Icons.check_circle_rounded, color: accent),
                    ),
                  ],
                ),
                AnimatedSize(
                  duration: CalendarSurfaces.motion(context),
                  curve: Curves.easeOutCubic,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Wrap(
                      key: ValueKey(tab),
                      spacing: 6,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (tab == 0) ...[
                          for (final (tone, label) in [
                            (ShiftTone.normal, 'Original'),
                            (ShiftTone.vivid, 'Vibrante'),
                            (ShiftTone.pastel, 'Pastel'),
                            (ShiftTone.subtle, 'Discreto'),
                          ])
                            choice(
                              label,
                              s.tone == tone,
                              () => change(tone: tone),
                            ),
                          const SizedBox(width: double.infinity),
                          for (final (v, l, example) in [
                            (ShiftLabel.code, 'Código', 'N'),
                            (ShiftLabel.name, 'Nombre', 'Noche'),
                            (ShiftLabel.nameTime, 'Con hora', 'Noche\n22:00'),
                            (ShiftLabel.time, 'Hora de inicio', '22:00'),
                            (ShiftLabel.hours, 'Horario', '22:00\n06:00'),
                            (ShiftLabel.symbol, 'Símbolo', '●'),
                          ])
                            choice(
                              l,
                              s.shift == v,
                              () => change(shift: v),
                              sample: example,
                            ),
                        ],
                        if (tab == 1) ...[
                          for (final (v, l, example) in [
                            (EventLabel.label, 'Etiqueta', 'Nota'),
                            (EventLabel.dot, 'Punto', '●'),
                            (EventLabel.outline, 'Contorno', 'Nota'),
                          ])
                            choice(
                              l,
                              s.event == v,
                              () => change(event: v),
                              sample: example,
                            ),
                        ],
                        if (tab == 2) ...[
                          choice(
                            'Hoy',
                            s.today,
                            () => change(today: !s.today),
                            sample: '12',
                          ),
                          choice(
                            'Festivos',
                            s.holiday,
                            () => change(holiday: !s.holiday),
                            sample: '15',
                          ),
                          choice(
                            'Fin de semana',
                            s.weekend,
                            () => change(weekend: !s.weekend),
                            sample: 'S  D',
                          ),
                          const SizedBox(width: double.infinity),
                          Text(
                            'Selecciona los días que quieres resaltar.',
                            style: TextStyle(fontSize: 13, color: ink),
                          ),
                        ],
                        if (tab == 3) ...[
                          Text(
                            'Meses contiguos · ${opacity.round()} %',
                            style: TextStyle(color: ink),
                          ),
                          Slider(
                            value: opacity,
                            min: 0,
                            max: 100,
                            divisions: 20,
                            activeColor: accent,
                            onChanged: (v) => setState(() => dragging = v),
                            onChangeEnd: (v) {
                              change(opacity: v.round());
                              setState(() => dragging = null);
                            },
                          ),
                          choice(
                            'Inicio más temprano',
                            !s.reverse,
                            () => change(reverse: false),
                          ),
                          choice(
                            'Inicio más tarde',
                            s.reverse,
                            () => change(reverse: true),
                          ),
                          TextButton(
                            onPressed: () => ref
                                .read(gridStyleProvider.notifier)
                                .save(defaultGridStyle),
                            child: Text(
                              'Restablecer aspecto',
                              style: TextStyle(color: accent),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                CalendarSurfaces.divider(ink),
                Row(
                  children: [
                    for (int i = 0; i < tabs.length; i++)
                      Expanded(
                        child: Semantics(
                          selected: tab == i,
                          button: true,
                          child: InkWell(
                            onTap: () => setState(() => tab = i),
                            borderRadius: BorderRadius.circular(12),
                            child: Padding(
                              padding: const EdgeInsets.only(
                                top: 10,
                                bottom: 3,
                              ),
                              child: Column(
                                children: [
                                  Icon(
                                    icons[i],
                                    color: i == tab
                                        ? accent
                                        : ink.withValues(alpha: .65),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    tabs[i],
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: i == tab ? accent : ink,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
