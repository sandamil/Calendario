import 'dart:async';

import 'package:calendario2/app/data/local/taskDatabase.dart';
import 'package:calendario2/app/modules/notas/providers/notas_list_provider.dart';
import 'package:calendario2/config/theme/my_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// Reordena [nombres] según los índices de un ReorderableListView.
List<String> reorderCategoryNames(
  List<String> nombres,
  int oldIndex,
  int newIndex,
) {
  final resultado = List<String>.from(nombres);
  final item = resultado.removeAt(oldIndex);
  final target = newIndex > oldIndex ? newIndex - 1 : newIndex;
  resultado.insert(target, item);
  return resultado;
}

/// Fila de filtro por categoría, combinable con el de importantes.
/// Chips: Todas / categorías reordenables (pulsación larga y arrastrar) /
/// Sin categoría. El orden elegido se guarda y sobrevive al reinicio;
/// el desplazamiento horizontal normal no activa el arrastre.
class CategoryFilterRow extends ConsumerWidget {
  const CategoryFilterRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(notasListProvider);
    if (state.categorias.isEmpty) return const SizedBox.shrink();
    final notifier = ref.read(notasListProvider.notifier);
    final filtro = state.categoriaFiltro;

    Widget fixedChip(String label, String? value, {IconData? icon}) {
      final selected = filtro == value;
      return ChoiceChip(
        label: Text(label),
        showCheckmark: false,
        avatar: icon != null ? Icon(icon, size: 14.sp) : null,
        selected: selected,
        selectedColor: PRIMARY_COLOR.withValues(alpha: .25),
        labelStyle: TextStyle(
          fontSize: 12.sp,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        ),
        onSelected: (_) => notifier.setCategoriaFiltro(value),
      );
    }

    final nombres = [for (final c in state.categorias) c.nombre];

    return Padding(
      padding: EdgeInsets.only(top: 8.h),
      child: Row(
        children: [
          fixedChip('Todas', null, icon: Icons.apps_rounded),
          SizedBox(width: 8.w),
          Expanded(
            child: SizedBox(
              height: 40.h,
              child: ReorderableListView.builder(
                scrollDirection: Axis.horizontal,
                buildDefaultDragHandles: false,
                // En móvil el arrastre arranca con pulsación larga; el
                // desplazamiento horizontal inmediato no lo activa.
                itemCount: state.categorias.length,
                onReorder: (oldIndex, newIndex) async {
                  final nuevoOrden = reorderCategoryNames(
                    nombres,
                    oldIndex,
                    newIndex,
                  );
                  await NotasDB.instance.setCategoriasOrden(nuevoOrden);
                  // Recarga categorías conservando el filtro elegido.
                  unawaited(notifier.reload());
                },
                itemBuilder: (context, index) {
                  final categoria = state.categorias[index];
                  final selected = filtro == categoria.nombre;
                  return Padding(
                    key: ValueKey(categoria.nombre),
                    padding: EdgeInsets.only(right: 8.w),
                    child: ChoiceChip(
                      label: Text(categoria.nombre),
                      showCheckmark: false,
                      avatar: Container(
                        width: 10.w,
                        height: 10.w,
                        decoration: BoxDecoration(
                          color: Color(categoria.color),
                          shape: BoxShape.circle,
                        ),
                      ),
                      selected: selected,
                      selectedColor: PRIMARY_COLOR.withValues(alpha: .25),
                      labelStyle: TextStyle(
                        fontSize: 12.sp,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                      onSelected: (_) =>
                          notifier.setCategoriaFiltro(categoria.nombre),
                    ),
                  );
                },
              ),
            ),
          ),
          fixedChip('Sin categoría', '', icon: Icons.label_off_outlined),
        ],
      ),
    );
  }
}
