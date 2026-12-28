import 'dart:math';

const String appFirstTimeOpen = 'app_first_time_open';

int getHashCode(DateTime key) {
  return key.day * 1000000 + key.month * 10000 + key.year;
}

class ConstantData {
  ///icons
  static const baseImageUrl = "assets/images/";

  static const appIcon = "${baseImageUrl}todey.png";

  ///animaciones
  static const baseAnimationUrl = "assets/animaciones/";

  ///alarmas
  static const baseAlarmUrl = "assets/alarmas/";

  // static const nokiaAlarm = "${baseAlarmUrl}nokia.mp3";
  // static const mozartAlarm = "${baseAlarmUrl}mozart.mp3";
  // static const onepieceAlarm = "${baseAlarmUrl}one_piece.mp3";
  // static const starwarsAlarm = "${baseAlarmUrl}star_wars.mp3";

  // ///fonts
  //   static const ralewayFont = 'Raleway';
  //   static const bebasNeueFont = 'BebasNeue.ttf';
  //   static const latoFont = 'Lato-Regular';
  //   static const montserratFont = 'Montserrat-Medium';
  //   static const nunitoFont = 'Nunito-Regular';

  ///duration
  static const kDuration = Duration(milliseconds: 300);

  /// error message
  static const error = "An error has occcured";
}

/// notas
const String warnDefaultt = 'Al principio';

int idGenerator() {
  final now = DateTime.now();
  return now.microsecondsSinceEpoch;
}

String randomIdGenerator() {
  var ranAssets = RanKeyAssets();
  String middle4Digits = '';
  for (int i = 0; i < 4; i++) {
    middle4Digits +=
        ranAssets.digits[Random.secure().nextInt(ranAssets.digits.length)];
  }

  return '$middle4Digits${DateTime.now().microsecondsSinceEpoch.toString().substring(8, 12)}';
}

class RanKeyAssets {
  var digits = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];
}
