import 'package:material_ui/material_ui.dart';

import '../../../data/model/turno_type.dart';
import 'turno_form_view.dart';

class EditTurnoView extends StatelessWidget {
  const EditTurnoView(this.turno, {super.key});

  final TurnoType turno;

  @override
  Widget build(BuildContext context) => TurnoFormView(turno: turno);
}
