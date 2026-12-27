import 'package:flutter/widgets.dart';

import 'app/app.dart';
import 'app/launch_animation.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(AppStart(animation: await loadLaunchAnimation()));
}
