import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'tutorial_controller.dart';

final tutorialControllerProvider = Provider<TutorialController>((ref) {
  return TutorialController();
});
