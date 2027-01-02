import 'package:calendario2/app/components/calendar_page.dart';

import 'weather_icon.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';

import '../providers/weather_provider.dart';
import '../services/weather_service.dart';
import '../../ayuda/wiki/wiki_screen.dart';

class TiempoScreen extends ConsumerStatefulWidget {
  const TiempoScreen({super.key});

  @override
  ConsumerState<TiempoScreen> createState() => _TiempoScreenState();
}

class _TiempoScreenState extends ConsumerState<TiempoScreen> {
  final _query = TextEditingController();
  List<WeatherLocation> _results = const [];
  bool _searching = false;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    setState(() => _searching = true);
    final results = await WeatherService.instance.searchLocations(_query.text);
    if (!mounted) return;
    setState(() {
      _results = results;
      _searching = false;
    });
  }

  Future<void> _select(WeatherLocation location) async {
    await WeatherService.instance.setLocation(location);
    ref.invalidate(weatherLocationProvider);
    ref.invalidate(weatherProvider);
    if (!mounted) return;
    setState(() {
      _results = const [];
      _query.clear();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Ubicación: ${location.displayName}')),
    );
  }

  String _dayLabel(DateTime date) {
    const weekdays = ['lun', 'mar', 'mié', 'jue', 'vie', 'sáb', 'dom'];
    return '${weekdays[date.weekday - 1]} '
        '${date.day}/${date.month}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final snapshot = ref.watch(weatherProvider).asData?.value;
    final location = ref.watch(weatherLocationProvider).asData?.value;
    final todayForecast = snapshot?.forDate(DateTime.now());

    return CalendarPage(
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Volver a ajustes',
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () =>
                context.canPop() ? context.pop() : context.go('/ajustes'),
          ),
          title: const Text('El tiempo'),
          actions: [
            IconButton(
              tooltip: 'Ayuda de esta pantalla',
              icon: const Icon(Icons.help_outline_rounded),
              onPressed: () => openWikiEntry(context, 'tiempo'),
            ),
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: 'Actualizar',
              onPressed: () async {
                await WeatherService.instance.forecast(forceRefresh: true);
                ref.invalidate(weatherProvider);
              },
            ),
          ],
        ),
        body: SafeArea(
          child: ListView(
            padding: EdgeInsets.all(16.w),
            children: [
              Card(
                child: Padding(
                  padding: EdgeInsets.all(18.w),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.location_on_outlined),
                          SizedBox(width: 8.w),
                          Expanded(
                            child: Text(
                              location?.displayName ?? 'Ubicación',
                              style: TextStyle(
                                fontSize: 16.sp,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 14.h),
                      if (snapshot == null)
                        const Text(
                          'Sin datos de tiempo (comprueba tu conexión y vuelve a abrir).',
                        )
                      else ...[
                        Row(
                          children: [
                            Icon(
                              weatherIcon(
                                snapshot.code ?? todayForecast?.code ?? 0,
                              ),
                              size: 40.sp,
                            ),
                            SizedBox(width: 14.w),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  snapshot.temperature == null
                                      ? '—'
                                      : '${snapshot.temperature!.round()}°',
                                  style: TextStyle(
                                    fontSize: 34.sp,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                Text(
                                  WeatherService.labelForCode(
                                    snapshot.code ?? todayForecast?.code ?? 0,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        if (todayForecast != null) ...[
                          SizedBox(height: 8.h),
                          Text(
                            'Hoy: ${todayForecast.tempMin.round()}° / ${todayForecast.tempMax.round()}°'
                            '${todayForecast.precipitationProbability == null ? '' : ' · Lluvia ${todayForecast.precipitationProbability}%'}',
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ),
              SizedBox(height: 20.h),
              Text(
                'Cambiar ubicación',
                style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w800),
              ),
              SizedBox(height: 8.h),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _query,
                      decoration: const InputDecoration(
                        labelText: 'Busca tu pueblo o ciudad',
                        border: OutlineInputBorder(),
                      ),
                      onSubmitted: (_) => _search(),
                    ),
                  ),
                  SizedBox(width: 8.w),
                  FilledButton(
                    onPressed: _searching ? null : _search,
                    child: _searching
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Buscar'),
                  ),
                ],
              ),
              if (_results.isNotEmpty) ...[
                SizedBox(height: 8.h),
                for (final result in _results)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const CalendarMark(Icons.location_city_outlined),
                    title: Text(result.displayName),
                    onTap: () => _select(result),
                  ),
              ],
              SizedBox(height: 20.h),
              Text(
                'Próximos días',
                style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w800),
              ),
              SizedBox(height: 8.h),
              if (snapshot == null)
                const Text('Sin previsión disponible.')
              else
                for (final day in snapshot.daily.take(7))
                  CalendarCard(
                    child: ListTile(
                      leading: CalendarMark(weatherIcon(day.code)),
                      title: Text(_dayLabel(day.date)),
                      subtitle: Text(
                        '${WeatherService.labelForCode(day.code)}${day.precipitationProbability == null ? "" : " · lluvia ${day.precipitationProbability}%"}',
                      ),
                      trailing: Text(
                        '${day.tempMin.round()}° / ${day.tempMax.round()}°',
                      ),
                    ),
                  ),
              SizedBox(height: 16.h),
              Text(
                'Datos meteorológicos: Open-Meteo (CC BY 4.0). Sin clave ni coste por consulta en su uso razonable.',
                style: TextStyle(
                  fontSize: 11.sp,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
