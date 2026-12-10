import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  NotificationService._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  // ID versi baru agar Android membuat channel baru dengan suara khusus.
  static const String _channelId = 'daymark_task_reminders_v2_cute';

  static final AndroidNotificationDetails _androidDetails =
      AndroidNotificationDetails(
    _channelId,
    'Pengingat Tugas Daymark',
    channelDescription: 'Pengingat tenggat tugas dengan suara Daymark.',
    importance: Importance.high,
    priority: Priority.high,
    category: AndroidNotificationCategory.reminder,
    playSound: true,
    sound: RawResourceAndroidNotificationSound('daymark_cute_chime'),
    enableVibration: true,
    vibrationPattern: Int64List.fromList([0, 180, 90, 180]),
    visibility: NotificationVisibility.public,
    ticker: 'Pengingat tugas Daymark',
  );

  static final NotificationDetails _details = NotificationDetails(
    android: _androidDetails,
    iOS: DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    ),
  );

  static Future<void> initialize() async {
    tz_data.initializeTimeZones();
    // Daymark saat ini digunakan pada zona WIB. Jadwal disimpan dalam zona
    // lokal agar tidak bergeser ke UTC.
    tz.setLocalLocation(tz.getLocation('Asia/Jakarta'));

    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    );

    await _plugin.initialize(settings);
  }

  static Future<bool> requestPermissions() async {
    if (Platform.isAndroid) {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final granted = await android?.requestNotificationsPermission();
      return granted ?? true;
    }

    if (Platform.isIOS) {
      final ios = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      final granted = await ios?.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
      return granted ?? false;
    }

    return true;
  }

  static Future<void> scheduleTaskReminder({
    required String taskId,
    required String title,
    required DateTime date,
    required String time,
    required int minutesBefore,
  }) async {
    try {
      final allowed = await requestPermissions();
      if (!allowed) {
        debugPrint('Daymark: izin notifikasi ditolak.');
        return;
      }

      final deadline = _makeDeadline(date, time);
      final reminderAt = deadline.subtract(Duration(minutes: minutesBefore));
      final id = _notificationId(taskId);

      if (!reminderAt.isAfter(DateTime.now())) {
        await _plugin.cancel(id);
        debugPrint('Daymark: waktu pengingat sudah lewat: $reminderAt');
        return;
      }

      var scheduleMode = AndroidScheduleMode.exactAllowWhileIdle;
      if (Platform.isAndroid) {
        final android = _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        final exactAllowed = await android?.requestExactAlarmsPermission();
        if (exactAllowed == false) {
          scheduleMode = AndroidScheduleMode.inexactAllowWhileIdle;
        }
      }

      await _plugin.cancel(id);
      await _plugin.zonedSchedule(
        id,
        'Pengingat tugas Daymark',
        '✨ "$title" sebentar lagi jatuh tempo. Semangat, ya!',
        tz.TZDateTime.from(reminderAt, tz.local),
        _details,
        androidScheduleMode: scheduleMode,
        payload: taskId,
      );
      debugPrint('Daymark: pengingat dijadwalkan pada $reminderAt');
    } catch (error, stackTrace) {
      // Jangan gagalkan penyimpanan tugas bila OS menolak jadwal notifikasi.
      debugPrint('Daymark: gagal menjadwalkan notifikasi: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  static Future<void> showTestNotification() async {
    final allowed = await requestPermissions();
    if (!allowed) return;
    await _plugin.show(
      900001,
      'Daymark siap menemani! 🌷',
      'Ini contoh notifikasi pengingat dengan suara Daymark.',
      _details,
    );
  }

  static Future<void> cancelTaskReminder(String taskId) async {
    await _plugin.cancel(_notificationId(taskId));
  }

  static DateTime _makeDeadline(DateTime date, String time) {
    final parts = time.split(':');
    final hour = parts.length == 2 ? int.tryParse(parts[0]) : null;
    final minute = parts.length == 2 ? int.tryParse(parts[1]) : null;
    return DateTime(
      date.year,
      date.month,
      date.day,
      hour != null && hour >= 0 && hour <= 23 ? hour : 23,
      minute != null && minute >= 0 && minute <= 59 ? minute : 59,
    );
  }

  static int _notificationId(String taskId) {
    var hash = 0;
    for (final unit in taskId.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return hash == 0 ? 1 : hash;
  }
}
