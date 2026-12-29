import 'package:ace_count/app/app.dart';
import 'package:ace_count/state/app_scope.dart';
import 'package:ace_count/state/key_value_store.dart';
import 'package:material_ui/material_ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final services = await AppServices.load(PrefsKeyValueStore());
  runApp(AceCountApp(services: services));
}
