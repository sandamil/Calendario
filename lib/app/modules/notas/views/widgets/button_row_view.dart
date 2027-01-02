import 'package:calendario2/app/controllers/tutorial_provider.dart';
import 'package:calendario2/app/modules/notas/providers/notas_list_provider.dart';
import 'package:calendario2/config/theme/calendar_surfaces.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ButtonRowView extends ConsumerStatefulWidget {
  const ButtonRowView({super.key});

  @override
  ConsumerState<ButtonRowView> createState() => _ButtonRowViewState();
}

class _ButtonRowViewState extends ConsumerState<ButtonRowView> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(notasListProvider);
    final notifier = ref.read(notasListProvider.notifier);

    final tutorialController = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(tutorialControllerProvider);

    // Sincroniza el campo si la búsqueda se limpia desde el provider.
    if (_searchController.text != state.busqueda) {
      _searchController.value = TextEditingValue(
        text: state.busqueda,
        selection: TextSelection.collapsed(offset: state.busqueda.length),
      );
    }

    final dark = Theme.of(context).brightness == Brightness.dark;
    final accent = CalendarSurfaces.accent(dark);
    final panel = CalendarSurfaces.panel(dark);
    return Row(
      children: [
        Expanded(
          child: TextField(
            key: state.tutorialVisible ? tutorialController.keyButton12 : null,
            controller: _searchController,
            onChanged: notifier.setBusqueda,
            textInputAction: TextInputAction.search,
            style: const TextStyle(fontSize: 15),
            decoration: InputDecoration(
              filled: true,
              fillColor: panel,
              hintText: 'Buscar notas',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: state.busqueda.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Borrar búsqueda',
                      onPressed: notifier.limpiarBusqueda,
                      icon: const Icon(Icons.cancel_outlined),
                    ),
              contentPadding: const EdgeInsets.symmetric(vertical: 13),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(15),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(15),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(15),
                borderSide: BorderSide(color: accent),
              ),
            ),
          ),
        ),
        const SizedBox(width: 9),
        AnimatedContainer(
          key: state.tutorialVisible ? tutorialController.keyButton11 : null,
          duration: CalendarSurfaces.motion(context),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            color: state.soloImportantes ? accent : panel,
          ),
          child: IconButton(
            isSelected: state.soloImportantes,
            tooltip: 'Solo importantes',
            icon: const Icon(Icons.flag_outlined),
            selectedIcon: const Icon(Icons.flag_rounded),
            color: state.soloImportantes
                ? (dark ? CalendarSurfaces.darkBackground : Colors.white)
                : accent,
            onPressed: notifier.toggleSoloImportantes,
          ),
        ),
      ],
    );
  }
}
