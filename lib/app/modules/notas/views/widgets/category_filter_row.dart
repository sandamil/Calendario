import 'dart:async';

import 'package:calendario2/app/data/local/task_database.dart';
import 'package:calendario2/app/data/model/task_model.dart';
import 'package:calendario2/app/modules/notas/providers/notas_list_provider.dart';
import 'package:calendario2/config/theme/calendar_surfaces.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// Reordena [nombres] moviendo el elemento de [oldIndex] a [newIndex]
/// (convención: si newIndex > oldIndex, el índice destino ya cuenta
/// con la extracción previa, como en ReorderableListView).
List<String> reorderCategoryNames(
  List<String> nombres,
  int oldIndex,
  int newIndex,
) {
  final resultado = List<String>.from(nombres);
  final item = resultado.removeAt(oldIndex);
  final target = (newIndex > oldIndex ? newIndex - 1 : newIndex).clamp(
    0,
    resultado.length,
  );
  resultado.insert(target, item);
  return resultado;
}

/// Fila de filtro por categoría, combinable con el de importantes.
///
/// - «Todas» queda fija a la izquierda (fuera de la ruleta).
/// - Las categorías y «Sin categoría» van en la ruleta horizontal:
///   las categorías se reordenan con pulsación larga y arrastre;
///   «Sin categoría» siempre es el último elemento de la ruleta
///   (se desplaza con ella, no se arrastra; soltar encima mueve al final).
/// - El orden elegido se guarda y sobrevive al reinicio; el
///   desplazamiento horizontal normal no activa el arrastre (hace falta
///   mantener pulsado antes de mover).
class CategoryFilterRow extends ConsumerWidget {
  const CategoryFilterRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(notasListProvider);
    if (state.categorias.isEmpty) return const SizedBox.shrink();
    final notifier = ref.read(notasListProvider.notifier);
    final filtro = state.categoriaFiltro;
    final nombres = [for (final c in state.categorias) c.nombre];

    Future<void> persistirOrden(List<String> nuevoOrden) async {
      await NotasDB.instance.setCategoriasOrden(nuevoOrden);
      // Recarga categorías conservando el filtro elegido.
      unawaited(notifier.reload());
    }

    void moverA(String desde, String destino) {
      final oldIndex = nombres.indexOf(desde);
      final newIndex = nombres.indexOf(destino);
      if (oldIndex < 0 || newIndex < 0 || oldIndex == newIndex) return;
      persistirOrden(
        reorderCategoryNames(
          nombres,
          oldIndex,
          oldIndex < newIndex ? newIndex + 1 : newIndex,
        ),
      );
    }

    void moverAlFinal(String desde) {
      if (!nombres.contains(desde)) return;
      persistirOrden([
        for (final nombre in nombres)
          if (nombre != desde) nombre,
        desde,
      ]);
    }

    Widget chip({
      required String label,
      required bool selected,
      required VoidCallback onSelected,
      int? color,
      IconData? icon,
    }) {
      final dark = Theme.of(context).brightness == Brightness.dark;
      final accent = CalendarSurfaces.accent(dark);
      return ChoiceChip(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        side: BorderSide.none,
        backgroundColor: CalendarSurfaces.panel(dark),
        label: Text(label),
        showCheckmark: false,
        labelPadding: EdgeInsets.symmetric(horizontal: 4.w),
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.compact,
        avatar: icon != null
            ? Icon(icon, size: 13.sp)
            : (color != null
                  ? Container(
                      width: 8.w,
                      height: 8.w,
                      decoration: BoxDecoration(
                        color: Color(color),
                        shape: BoxShape.circle,
                      ),
                    )
                  : null),
        selected: selected,
        selectedColor: accent.withValues(alpha: .16),
        labelStyle: TextStyle(
          fontSize: 13,
          color: selected ? accent : Theme.of(context).colorScheme.onSurface,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        ),
        onSelected: (_) => onSelected(),
      );
    }

    Widget categoriaChip(CategoriaNota categoria) => chip(
      label: categoria.nombre,
      color: categoria.color,
      selected: filtro == categoria.nombre,
      onSelected: () => notifier.setCategoriaFiltro(categoria.nombre),
    );

    Widget sinCategoriaChip() => chip(
      label: 'Sin categoría',
      icon: Icons.label_off_outlined,
      selected: filtro == '',
      onSelected: () => notifier.setCategoriaFiltro(''),
    );

    return Padding(
      padding: EdgeInsets.only(top: 8.h),
      child: Row(
        children: [
          chip(
            label: 'Todas',
            icon: Icons.apps_rounded,
            selected: filtro == null,
            onSelected: () => notifier.setCategoriaFiltro(null),
          ),
          SizedBox(width: 6.w),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final categoria in state.categorias) ...[
                    LongPressDraggable<String>(
                      data: categoria.nombre,
                      axis: Axis.horizontal,
                      feedback: Material(
                        color: Colors.transparent,
                        child: categoriaChip(categoria),
                      ),
                      childWhenDragging: Opacity(
                        opacity: .35,
                        child: categoriaChip(categoria),
                      ),
                      child: DragTarget<String>(
                        onWillAcceptWithDetails: (details) =>
                            details.data != categoria.nombre,
                        onAcceptWithDetails: (details) =>
                            moverA(details.data, categoria.nombre),
                        builder: (context, candidate, rejected) =>
                            categoriaChip(categoria),
                      ),
                    ),
                    SizedBox(width: 6.w),
                  ],
                  DragTarget<String>(
                    onWillAcceptWithDetails: (_) => true,
                    onAcceptWithDetails: (details) =>
                        moverAlFinal(details.data),
                    builder: (context, candidate, rejected) =>
                        sinCategoriaChip(),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
