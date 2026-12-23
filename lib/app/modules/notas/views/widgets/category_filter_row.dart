import 'package:calendario2/app/modules/notas/providers/notas_list_provider.dart';
import 'package:calendario2/config/theme/my_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// Fila de filtro por categoría, combinable con el de importantes.
/// Chips: Todas / cada categoría / Sin categoría.
class CategoryFilterRow extends ConsumerWidget {
  const CategoryFilterRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(notasListProvider);
    if (state.categorias.isEmpty) return const SizedBox.shrink();
    final notifier = ref.read(notasListProvider.notifier);
    final filtro = state.categoriaFiltro;

    Widget chip(String label, String? value, {int? color, IconData? icon}) {
      final selected = filtro == value;
      return ChoiceChip(
        label: Text(label),
        showCheckmark: false,
        avatar: icon != null
            ? Icon(icon, size: 14.sp)
            : (color != null
                  ? Container(
                      width: 10.w,
                      height: 10.w,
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
        onSelected: (_) => notifier.setCategoriaFiltro(value),
      );
    }

    return Padding(
      padding: EdgeInsets.only(top: 8.h),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            chip('Todas', null, icon: Icons.apps_rounded),
            SizedBox(width: 8.w),
            for (final categoria in state.categorias) ...[
              chip(categoria.nombre, categoria.nombre, color: categoria.color),
              SizedBox(width: 8.w),
            ],
            chip('Sin categoría', '', icon: Icons.label_off_outlined),
          ],
        ),
      ),
    );
  }
}
