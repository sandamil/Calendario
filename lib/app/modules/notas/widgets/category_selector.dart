import 'package:calendario2/app/components/calendar_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:calendario2/app/data/local/task_database.dart';
import 'package:calendario2/app/data/model/task_model.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

const categoryColorPalette = <int>[
  0xFF607D8B,
  0xFF2196F3,
  0xFF4CAF50,
  0xFFFF9800,
  0xFFE91E63,
  0xFF9C27B0,
  0xFFF44336,
  0xFF009688,
  0xFFFFC107,
  0xFF795548,
];

/// Diálogo para crear/editar una categoría (nombre + color).
/// Devuelve la categoría resultante o null si se cancela.
Future<CategoriaNota?> showCategoryDialog(
  BuildContext context, {
  CategoriaNota? initial,
}) async {
  final nameController = TextEditingController(text: initial?.nombre ?? '');
  var selectedColor = initial?.color ?? categoryColorPalette.first;
  return showDialog<CategoriaNota>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setDialogState) => AlertDialog(
        title: Text(initial == null ? 'Nueva categoría' : 'Editar categoría'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: nameController,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Nombre',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            SizedBox(height: 12.h),
            const Text('Color', style: TextStyle(fontWeight: FontWeight.w700)),
            SizedBox(height: 8.h),
            Wrap(
              spacing: 8.w,
              runSpacing: 8.h,
              children: [
                for (final color in categoryColorPalette)
                  GestureDetector(
                    onTap: () => setDialogState(() => selectedColor = color),
                    child: Container(
                      width: 34.w,
                      height: 34.w,
                      decoration: BoxDecoration(
                        color: Color(color),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: selectedColor == color
                              ? Theme.of(dialogContext).colorScheme.onSurface
                              : Colors.transparent,
                          width: 2.5,
                        ),
                      ),
                      child: selectedColor == color
                          ? const Icon(
                              Icons.check,
                              color: Colors.white,
                              size: 18,
                            )
                          : null,
                    ),
                  ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              final name = nameController.text.trim();
              if (name.isEmpty) return;
              Navigator.of(dialogContext).pop(
                CategoriaNota(
                  id: initial?.id,
                  nombre: name,
                  color: selectedColor,
                ),
              );
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    ),
  );
}

/// Selector de categorías para los formularios de nota: chips con el color
/// de cada categoría, selección múltiple y alta rápida de categorías.
final categoryLoaderProvider = Provider<Future<List<CategoriaNota>> Function()>(
  (ref) => NotasDB.instance.getCategorias,
);

class CategoryChipsSelector extends ConsumerStatefulWidget {
  const CategoryChipsSelector({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final List<String> selected;
  final ValueChanged<List<String>> onChanged;

  @override
  ConsumerState<CategoryChipsSelector> createState() =>
      _CategoryChipsSelectorState();
}

class _CategoryChipsSelectorState extends ConsumerState<CategoryChipsSelector> {
  List<CategoriaNota> _categories = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    List<CategoriaNota> categories;
    try {
      categories = await ref.read(categoryLoaderProvider)();
    } catch (_) {
      if (mounted) {
        setState(() => _loading = false);
      }
      return;
    }
    if (!mounted) return;
    setState(() {
      _categories = categories;
      _loading = false;
    });
  }

  Future<void> _createCategory() async {
    final created = await showCategoryDialog(context);
    if (created == null || !mounted) return;
    try {
      final saved = await NotasDB.instance.crearCategoria(
        created.nombre,
        created.color,
      );
      await _load();
      if (!mounted) return;
      if (!widget.selected.contains(saved.nombre)) {
        widget.onChanged([...widget.selected, saved.nombre]);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo crear la categoría')),
        );
      }
    }
  }

  void _toggle(CategoriaNota category) {
    final selected = List<String>.from(widget.selected);
    if (selected.contains(category.nombre)) {
      selected.remove(category.nombre);
    } else {
      selected.add(category.nombre);
    }
    widget.onChanged(selected);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(left: 3.w, bottom: 6.h),
          child: Text(
            'Categorías',
            style: TextStyle(
              fontSize: 12.sp,
              fontWeight: FontWeight.w700,
              color: theme.colorScheme.onSurface.withValues(alpha: .72),
            ),
          ),
        ),
        if (_loading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          )
        else
          Wrap(
            spacing: 8.w,
            runSpacing: 6.h,
            children: [
              for (final category in _categories)
                ChoiceChip(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  label: Text(category.nombre, overflow: TextOverflow.ellipsis),
                  avatar: Container(
                    width: 10.w,
                    height: 10.w,
                    decoration: BoxDecoration(
                      color: Color(category.color),
                      shape: BoxShape.circle,
                    ),
                  ),
                  selected: widget.selected.contains(category.nombre),
                  selectedColor: Color(category.color).withValues(alpha: .25),
                  onSelected: (_) => _toggle(category),
                ),
              ActionChip(
                avatar: Icon(
                  Icons.add,
                  size: 17,
                  color: CalendarSurfaces.accent(
                    Theme.of(context).brightness == Brightness.dark,
                  ),
                ),
                label: const Text('Nueva'),
                onPressed: _createCategory,
              ),
            ],
          ),
      ],
    );
  }
}
