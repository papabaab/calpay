import 'dart:async';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../app/theme.dart';
import '../../core/data/recurring_repository.dart';
import '../../core/money/format.dart';
import '../../l10n/app_localizations.dart';

/// Shown by the phone, even when Calpay is closed. Kept outside the encrypted
/// database, so it never holds an amount (architecture 8.2).
typedef Reminder = ({int id, DateTime at, String title, String text});

/// The phone's notifications, replaced in tests. [replace] forgets every
/// reminder made before, also those on screen.
typedef Reminders = ({
  Future<void> Function(List<Reminder> reminders, String channel) replace,
  Future<void> Function() ask,
  Future<bool> Function() allowed,
});

final remindersProvider = Provider<Reminders>((_) => phoneReminders);

const Reminders phoneReminders = (
  replace: _replace,
  ask: _ask,
  allowed: _allowed,
);

/// At 9 in the morning, the day before each due date. Several are prepared, in
/// case Calpay stays closed for a long time. The first may be for this morning.
List<Reminder> remindersFor(List<DueDay> days, AppLocalizations t) => [
  for (final d in days.take(60))
    (
      id: int.parse(d.day.iso.replaceAll('-', '')), // one a day
      at: DateTime(d.day.year, d.day.month, d.day.day - 1, 9),
      title: d.labels.join(', '),
      // Not "tomorrow": a phone that was off shows it late.
      text: t.dueOnDay(formatWeekday(d.day, t.localeName)),
    ),
];

final _plugin = FlutterLocalNotificationsPlugin();

AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
    .resolvePlatformSpecificImplementation<
      AndroidFlutterLocalNotificationsPlugin
    >();

IOSFlutterLocalNotificationsPlugin? get _iphone => _plugin
    .resolvePlatformSpecificImplementation<
      IOSFlutterLocalNotificationsPlugin
    >();

Future<void> _start() => _plugin.initialize(
  settings: const InitializationSettings(
    android: AndroidInitializationSettings('ic_reminder'),
    // Asked by [_ask], once there is something to remind of.
    iOS: DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    ),
  ),
);

/// One at a time: two at once would mix their reminders.
Future<void> _last = Future.value();

Future<void> _replace(List<Reminder> reminders, String channel) {
  final next = _last.then((_) => _replaceNow(reminders, channel));
  _last = next.catchError((_) {});
  return next;
}

Future<void> _replaceNow(List<Reminder> reminders, String channel) async {
  await _start();
  final waiting = {
    for (final p in await _plugin.pendingNotificationRequests()) p.id,
  };
  await _plugin.cancelAll();
  final details = NotificationDetails(
    android: AndroidNotificationDetails(
      'reminders',
      channel,
      color: AppColors.ink,
    ),
    iOS: const DarwinNotificationDetails(),
  );
  for (final r in reminders) {
    if (r.at.isAfter(DateTime.now())) {
      await _plugin.zonedSchedule(
        id: r.id,
        title: r.title,
        body: r.text,
        scheduledDate: tz.TZDateTime.from(r.at, tz.UTC), // the same moment
        notificationDetails: details,
        // Exact alarms need one more permission, for a few minutes gained.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    } else if (waiting.contains(r.id)) {
      // Android had not shown it yet: it may take an hour.
      await _plugin.show(
        id: r.id,
        title: r.title,
        body: r.text,
        notificationDetails: details,
      );
    }
  }
}

Future<void> _ask() async {
  await _android?.requestNotificationsPermission();
  await _iphone?.requestPermissions(alert: true, sound: true);
}

Future<bool> _allowed() async {
  if (_iphone case final iphone?) {
    await _start(); // may be asked before any reminder was set
    return (await iphone.checkPermissions())?.isEnabled ?? false;
  }
  return await _android?.areNotificationsEnabled() ?? false;
}
