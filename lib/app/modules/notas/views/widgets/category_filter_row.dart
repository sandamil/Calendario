import 'dart:async';

import 'package:calendario2/app/data/local/taskDatabase.dart';
import 'package:calendario2/app/data/model/taskModel.dart';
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
///   (se desplaza con ella, pero no se arrastra ni se reordena).
/// - El orden elegido se guarda y sobrevive al reinicio; el
///   desplazamiento horizontal normal no activa el arrastre.
class CategoryFilterRow extends ConsumerWidget {
  const CategoryFilterRow({super.key});

  static const _sinCategoriaKey = '__sin_categoria__';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(notasListProvider);
    if (state.categorias.isEmpty) return const SizedBox.shrink();
    final notifier = ref.read(notasListProvider.notifier);
    final filtro = state.categoriaFiltro;
    final nombres = [for (final c in state.categorias) c.nombre];

    ChoiceChip compactChip({
      required String label,
      required bool selected,
      required VoidCallback onSelected,
      int? color,
      IconData? icon,
    }) {
      return ChoiceChip(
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
        selectedColor: PRIMARY_COLOR.withValues(alpha: .25),
        labelStyle: TextStyle(
          fontSize: 12.sp,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        ),
        onSelected: (_) => onSelected(),
      );
    }

    return Padding(
      padding: EdgeInsets.only(top: 8.h),
      child: Row(
        children: [
          compactChip(
            label: 'Todas',
            icon: Icons.apps_rounded,
            selected: filtro == null,
            onSelected: () => notifier.setCategoriaFiltro(null),
          ),
          SizedBox(width: 6.w),
          Expanded(
            child: SizedBox(
              height: 36.h,
              child: ReorderableListView.builder(
                scrollDirection: Axis.horizontal,
                buildDefaultDragHandles: false,
                // En móvil el arrastre arranca con pulsación larga; el
                // desplazamiento horizontal inmediato no lo activa.
                itemCount: state.categorias.length + 1,
                onReorder: (oldIndex, newIndex) async {
                  // «Sin categoría» (último) no se arrastra.
                  if (oldIndex >= nombres.length) return;
                  final nuevoOrden = reorderCategoryNames(
                    nombres,
                    oldIndex,
                    newIndex.clamp(0, nombres.length),
                  );
                  await NotasDB.instance.setCategoriasOrden(nuevoOrden);
                  // Recarga categorías conservando el filtro elegido.
                  unawaited(notifier.reload());
                },
                itemBuilder: (context, index) {
                  if (index >= state.categorias.length) {
                    return Padding(
                      key: const ValueKey(_sinCategoriaKey),
                      padding: EdgeInsets.only(right: 4.w),
                      child: compactChip(
                        label: 'Sin categoría',
                        icon: Icons.label_off_outlined,
                        selected: filtro == '',
                        onSelected: () => notifier.setCategoriaFiltro(''),
                      ),
                    );
                  }
                  final CategoriaNota categoria = state.categorias[index];
                  return Padding(
                    key: ValueKey(categoria.nombre),
                    padding: EdgeInsets.only(right: 6.w),
                    child: compactChip(
                      label: categoria.nombre,
                      color: categoria.color,
                      selected: filtro == categoria.nombre,
                      onSelected: () =>
                          notifier.setCategoriaFiltro(categoria.nombre),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
