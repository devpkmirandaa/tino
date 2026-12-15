import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

/// O que a pessoa tocou na notificação: o corpo ou "Abrir" levam ao
/// Comprar; "Finalizar" abre também a folha de finalizar.
enum NotificationAction { open, finish }

/// Agenda e cancela o lembrete; troca por um falso nos testes.
abstract interface class ReminderScheduler {
  Future<void> schedule({
    required DateTime at,
    required String title,
    required String body,
  });
  Future<void> cancel();

  /// O celular deixa o Tino mostrar notificações?
  Future<bool> allowed();

  /// Pede a permissão do sistema (Android 13+); true se ficou liberada.
  Future<bool> request();
}

/// Notificações locais, sem servidor (flutter_local_notifications).
class TinoNotifications implements ReminderScheduler {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static const _forgottenId = 1;
  static var _ready = false;

  static AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  /// Liga o plugin e entrega a [onAction] o toque numa notificação, inclusive
  /// a que abriu o app fechado. Só no Android; falha não segura o app.
  static Future<void> init(
    void Function(NotificationAction action) onAction,
  ) async {
    if (defaultTargetPlatform != TargetPlatform.android || kIsWeb) return;
    void handle(NotificationResponse r) => onAction(
      r.actionId == 'finish'
          ? NotificationAction.finish
          : NotificationAction.open,
    );
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          // "T" do logotipo em silhueta branca (res/drawable/ic_stat_tino).
          android: AndroidInitializationSettings('@drawable/ic_stat_tino'),
        ),
        onDidReceiveNotificationResponse: handle,
      );
      _ready = true;
      final launch = await _plugin.getNotificationAppLaunchDetails();
      final response = launch?.notificationResponse;
      if ((launch?.didNotificationLaunchApp ?? false) && response != null) {
        handle(response);
      }
    } on Exception catch (e) {
      debugPrint('Notificações indisponíveis: $e');
    }
  }

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'compra_aberta',
      'Compra aberta',
      channelDescription: 'Lembra da compra que ficou aberta no Tino.',
      actions: [
        AndroidNotificationAction(
          'finish',
          'Finalizar',
          showsUserInterface: true,
        ),
        AndroidNotificationAction('open', 'Abrir', showsUserInterface: true),
      ],
    ),
  );

  @override
  Future<void> schedule({
    required DateTime at,
    required String title,
    required String body,
  }) async {
    if (!_ready) return;
    await _plugin.zonedSchedule(
      id: _forgottenId,
      scheduledDate: tz.TZDateTime.from(at.toUtc(), tz.UTC),
      notificationDetails: _details,
      // Sem alarme exato: alguns minutos de folga não mudam o aviso.
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      title: title,
      body: body,
    );
  }

  @override
  Future<void> cancel() async {
    if (!_ready) return;
    await _plugin.cancel(id: _forgottenId);
  }

  @override
  Future<bool> allowed() async =>
      _ready && (await _android?.areNotificationsEnabled() ?? false);

  @override
  Future<bool> request() async =>
      _ready && (await _android?.requestNotificationsPermission() ?? false);
}
