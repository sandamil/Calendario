import 'package:calendario2/app/components/calendar_page.dart';
import 'package:calendario2/app/modules/ayuda/wiki/wiki_content.dart';
import 'package:calendario2/config/theme/my_colors.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';

/// Abre directamente la ficha de la Wiki [entryId] (ayuda contextual).
void openWikiEntry(BuildContext context, String entryId) {
  context.push('/wiki/$entryId');
}

class WikiScreen extends StatefulWidget {
  const WikiScreen({super.key});

  @override
  State<WikiScreen> createState() => _WikiScreenState();
}

class _WikiScreenState extends State<WikiScreen> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Widget _entryTile(BuildContext context, WikiEntry entry) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: CalendarCard(
        child: ListTile(
          leading: const CalendarMark(Icons.article_outlined),
          title: Text(entry.title),
          subtitle: Text(
            '${entry.section} · ${entry.subsection}\n${entry.description}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          isThreeLine: true,
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/wiki/${entry.id}'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final results = _query.isEmpty ? null : searchWiki(_query);

    return CalendarPage(
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Wiki de ayuda'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () =>
                context.canPop() ? context.pop() : context.go('/ayuda'),
          ),
        ),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(16.w, 10.h, 16.w, 6.h),
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Buscar en la Wiki…',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Limpiar búsqueda',
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _query = '');
                            },
                          ),

                    isDense: true,
                  ),
                  onChanged: (value) => setState(() => _query = value),
                ),
              ),
              Expanded(
                child: results == null
                    ? _buildIndex(context)
                    : results.isEmpty
                    ? _buildNoResults(context, theme)
                    : ListView.builder(
                        itemCount: results.length,
                        itemBuilder: (context, index) =>
                            _entryTile(context, results[index]),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildIndex(BuildContext context) {
    final sections = <String, List<WikiEntry>>{};
    for (final entry in wikiEntries) {
      sections.putIfAbsent(entry.section, () => []).add(entry);
    }
    return ListView(
      padding: EdgeInsets.only(bottom: 24.h),
      children: [
        for (final section in sections.entries) ...[
          Padding(
            padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 4.h),
            child: Text(
              section.key,
              style: TextStyle(
                fontSize: 13.sp,
                fontWeight: FontWeight.w800,
                color: CalendarSurfaces.accent(
                  Theme.of(context).brightness == Brightness.dark,
                ),
                letterSpacing: .4,
              ),
            ),
          ),
          for (final entry in section.value) _entryTile(context, entry),
        ],
      ],
    );
  }

  Widget _buildNoResults(BuildContext context, ThemeData theme) {
    return ListView(
      padding: EdgeInsets.all(16.w),
      children: [
        const Text(
          'Sin resultados para tu búsqueda.',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        ),
        SizedBox(height: 6.h),
        const Text('Prueba con alguno de estos términos:'),
        SizedBox(height: 10.h),
        Wrap(
          spacing: 8.w,
          runSpacing: 8.h,
          children: [
            for (final suggestion in wikiSuggestions)
              ActionChip(
                label: Text(suggestion),
                onPressed: () {
                  _searchController.text = suggestion;
                  setState(() => _query = suggestion);
                },
              ),
          ],
        ),
        SizedBox(height: 20.h),
        const Text(
          'También puedes consultar estas fichas:',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        for (final entry in wikiEntries.take(5)) _entryTile(context, entry),
      ],
    );
  }
}

class WikiEntryScreen extends StatelessWidget {
  const WikiEntryScreen({required this.entryId, super.key});

  final String entryId;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entry = wikiEntryById(entryId) ?? wikiEntries.first;
    final onSurface = theme.colorScheme.onSurface;

    Widget sectionTitle(String text) => Padding(
      padding: EdgeInsets.only(top: 18.h, bottom: 6.h),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 15.sp,
          fontWeight: FontWeight.w800,
          color: onSurface,
        ),
      ),
    );

    Widget bullets(List<String> items) => CalendarCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final item in items)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('•  '),
                  Expanded(
                    child: Text(item, style: TextStyle(fontSize: 14.sp)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );

    final related = [
      for (final id in entry.relacionadas)
        if (wikiEntryById(id) != null) wikiEntryById(id)!,
    ];

    return CalendarPage(
      child: Scaffold(
        appBar: AppBar(
          title: Text(entry.title),
          leading: IconButton(
            tooltip: 'Volver',
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () =>
                context.canPop() ? context.pop() : context.go('/wiki'),
          ),
          actions: [
            IconButton(
              tooltip: 'Índice de la Wiki',
              icon: const Icon(Icons.list_rounded),
              onPressed: () => context.go('/wiki'),
            ),
          ],
        ),
        body: SafeArea(
          child: ListView(
            padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 28.h),
            children: [
              Text(
                '${entry.section} › ${entry.subsection}',
                style: TextStyle(
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w700,
                  color: CalendarSurfaces.accent(
                    theme.brightness == Brightness.dark,
                  ),
                ),
              ),
              SizedBox(height: 8.h),
              Text(
                entry.description,
                style: TextStyle(fontSize: 15.sp, color: onSurface),
              ),
              if (entry.paraQueSirve.isNotEmpty) ...[
                sectionTitle('Para qué sirve'),
                Text(entry.paraQueSirve, style: TextStyle(fontSize: 14.sp)),
              ],
              sectionTitle('Pantalla donde se encuentra'),
              Text(entry.pantalla, style: TextStyle(fontSize: 14.sp)),
              sectionTitle('Cómo acceder'),
              Text(entry.comoAcceder, style: TextStyle(fontSize: 14.sp)),
              if (entry.pasos.isNotEmpty) ...[
                sectionTitle('Paso a paso'),
                for (var i = 0; i < entry.pasos.length; i++)
                  Padding(
                    padding: EdgeInsets.only(bottom: 5.h),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: 11.r,
                          backgroundColor: primaryColor.withValues(alpha: .15),
                          child: Text(
                            '${i + 1}',
                            style: TextStyle(
                              fontSize: 11.sp,
                              fontWeight: FontWeight.w800,
                              color: CalendarSurfaces.accent(
                                theme.brightness == Brightness.dark,
                              ),
                            ),
                          ),
                        ),
                        SizedBox(width: 8.w),
                        Expanded(
                          child: Text(
                            entry.pasos[i],
                            style: TextStyle(fontSize: 14.sp),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
              if (entry.ejemplos.isNotEmpty) ...[
                sectionTitle('Ejemplos de uso'),
                bullets(entry.ejemplos),
              ],
              if (entry.opciones.isNotEmpty) ...[
                sectionTitle('Opciones disponibles'),
                bullets(entry.opciones),
              ],
              if (entry.limitaciones.isNotEmpty) ...[
                sectionTitle('Limitaciones conocidas'),
                bullets(entry.limitaciones),
              ],
              if (related.isNotEmpty) ...[
                sectionTitle('Relacionadas'),
                Wrap(
                  spacing: 8.w,
                  runSpacing: 8.h,
                  children: [
                    for (final rel in related)
                      ActionChip(
                        label: Text(rel.title),
                        avatar: const Icon(Icons.link_rounded, size: 14),
                        onPressed: () => context.push('/wiki/${rel.id}'),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
