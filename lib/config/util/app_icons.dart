import 'package:material_ui/material_ui.dart';

class AppIcon extends StatelessWidget {
  const AppIcon(this.icon, {super.key, this.size = 22, this.color});
  final AppIcons icon;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    String i = icon.name.replaceAllMapped(
      RegExp('[A-Z]'),
      (match) => '-${match[0]!.toLowerCase()}',
    );
    String path = 'assets/images/_common/icons/icon-$i.png';
    //print(path);
    return SizedBox(
      width: size,
      height: size,
      child: Center(
        child: Image.asset(
          path,
          width: size,
          height: size,
          color: color ?? const Color(0xFFF8ECE5),
          filterQuality: FilterQuality.high,
        ),
      ),
    );
  }
}

//Todo todos los iconos juntos
enum AppIcons {
  close,
  info,
  informacion,
  menu,
  prev,
  telefonoAlarma,
  shareAndroid,
  shareIos,
}
