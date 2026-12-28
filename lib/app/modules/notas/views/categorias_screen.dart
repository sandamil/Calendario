import 'package:calendario2/app/data/local/task_database.dart';
import 'package:calendario2/app/data/model/task_model.dart';
import 'package:calendario2/app/modules/notas/widgets/category_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:calendario2/app/modules/ayuda/wiki/wiki_screen.dart';

/// Gestión de categorías personalizadas: crear, renombrar/editar color y
/// eliminar. Eliminar una categoría no borra las notas asociadas: solo
/// les quita esa categoría.
class CategoriasScreen extends StatefulWidget {
  const CategoriasScreen({super.key});

  @override
  State<CategoriasScreen> createState() => _CategoriasScreenState();
}

class _CategoriasScreenState extends State<CategoriasScreen> {
  List<CategoriaNota> _categorias = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final categorias = await NotasDB.instance.getCategorias();
    if (!mounted) return;
    setState(() {
      _categorias = categorias;
      _loading = false;
    });
  }

  Future<void> _create() async {
    final created = await showCategoryDialog(context);
    if (created == null || !mounted) return;
    try {
      await NotasDB.instance.crearCategoria(created.nombre, created.color);
      await _load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo crear la categoría')),
        );
      }
    }
  }

  Future<void> _edit(CategoriaNota categoria) async {
    final edited = await showCategoryDialog(context, initial: categoria);
    if (edited == null || !mounted) return;
    try {
      await NotasDB.instance.renombrarCategoria(
        categoria.nombre,
        edited.nombre,
        color: edited.color,
      );
      await _load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo guardar la categoría')),
        );
      }
    }
  }

  Future<void> _delete(CategoriaNota categoria) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Eliminar categoría'),
        content: Text(
          'Se quitará «${categoria.nombre}» de las notas que la tengan. '
          'Las notas no se eliminan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await NotasDB.instance.eliminarCategoria(categoria.nombre);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Volver a ajustes',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/ajustes'),
        ),
        title: const Text('Categorías'),
        actions: [
          IconButton(
            tooltip: 'Ayuda de esta pantalla',
            icon: const Icon(Icons.help_outline_rounded),
            onPressed: () => openWikiEntry(context, 'notas-categorias'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _create,
        icon: const Icon(Icons.add),
        label: const Text('Nueva categoría'),
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _categorias.isEmpty
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'Todavía no tienes categorías. Crea la primera con el '
                    'botón de abajo.',
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            : ListView.separated(
                padding: EdgeInsets.all(16.w),
                itemCount: _categorias.length,
                separatorBuilder: (_, _) => SizedBox(height: 8.h),
                itemBuilder: (context, index) {
                  final categoria = _categorias[index];
                  return ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14.r),
                    ),
                    tileColor: Theme.of(context)
                        .colorScheme
                        .surfaceContainerHighest
                        .withValues(alpha: .5),
                    leading: Container(
                      width: 22.w,
                      height: 22.w,
                      decoration: BoxDecoration(
                        color: Color(categoria.color),
                        shape: BoxShape.circle,
                      ),
                    ),
                    title: Text(categoria.nombre),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Editar',
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: () => _edit(categoria),
                        ),
                        IconButton(
                          tooltip: 'Eliminar',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => _delete(categoria),
                        ),
                      ],
                    ),
                  );
                },
              ),
      ),
    );
  }
}
