import 'package:flutter/widgets.dart';

import 'app/selfcare_quest_app.dart';
import 'core/application/selfcare_controller.dart';
import 'core/data/local_selfcare_repository.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    SelfcareQuestApp(
      controller: SelfcareController(LocalSelfcareRepository()),
    ),
  );
}
