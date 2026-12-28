import 'package:calendario2/config/theme/my_colors.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class LineWidget extends StatelessWidget {
  const LineWidget({super.key});
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.maxFinite,
      height: 1.h,
      color: MyColors.borderCellColor,
    );
  }
}
