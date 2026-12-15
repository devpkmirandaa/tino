import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/licenses.dart';
import 'app/tino_app.dart';
import 'features/reminders/application/reminders.dart';
import 'features/reminders/data/tino_notifications.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerTinoLicenses();
  final container = ProviderContainer();
  // O toque numa notificação (até a que abriu o app) vira ação pendente.
  await TinoNotifications.init(
    (action) => container.read(notificationActionProvider.notifier).set(action),
  );
  runApp(
    UncontrolledProviderScope(container: container, child: const TinoApp()),
  );
}
