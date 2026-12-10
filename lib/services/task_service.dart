
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'notification_service.dart';

class TaskService {
  static final FirebaseFirestore _firestore =
      FirebaseFirestore.instance;

  // Memantau perubahan satu tugas secara real-time.
  static Stream<DocumentSnapshot<Map<String, dynamic>>> watchTask(
    String taskId,
  ) {
    return _tasksRef.doc(taskId).snapshots();
  }

  // UID pengguna yang sedang login.
  static String get _uid {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception('Pengguna belum login.');
    }

    return user.uid;
  }

  // Referensi koleksi tugas pengguna.
  static CollectionReference<Map<String, dynamic>>
      get _tasksRef {
    return _firestore
        .collection('users')
        .doc(_uid)
        .collection('tasks');
  }

  // Referensi koleksi notifikasi pengguna.
  static CollectionReference<Map<String, dynamic>>
      get _notificationsRef {
    return _firestore
        .collection('users')
        .doc(_uid)
        .collection('notifications');
  }

  // Mengambil kategori khusus milik pengguna.
  static Future<List<String>> getCustomCategories() async {
    final doc = await _firestore
        .collection('users')
        .doc(_uid)
        .get();

    final data = doc.data();
    final categories = data?['taskCategories'];

    if (categories is List) {
      return categories
          .whereType<String>()
          .map((category) => category.trim())
          .where((category) => category.isNotEmpty)
          .toList();
    }

    return [];
  }

  // Menyimpan kategori khusus agar tersedia saat aplikasi dibuka kembali.
  static Future<void> addCustomCategory(String category) async {
    final normalizedCategory = category.trim();

    if (normalizedCategory.isEmpty) return;

    await _firestore
        .collection('users')
        .doc(_uid)
        .set({
      'taskCategories': FieldValue.arrayUnion([
        normalizedCategory,
      ]),
    }, SetOptions(merge: true));
  }

  // Mengambil tugas secara real-time.
  static Stream<QuerySnapshot<Map<String, dynamic>>>
      getTasks() {
    return _tasksRef
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  // Mengambil satu tugas berdasarkan ID.
  static Future<DocumentSnapshot<Map<String, dynamic>>>
      getTask(String taskId) {
    return _tasksRef.doc(taskId).get();
  }

  // Menambahkan tugas baru sekaligus membuat notifikasi.
  static Future<void> addTask({
    required String title,
    String description = '',
    required DateTime date,
    String time = '',
    String category = 'Pribadi',
    String priority = 'Sedang',
    int? reminderMinutesBefore,
    List<Map<String, dynamic>> checklist = const [],
    String? attachmentPath,
    String? attachmentName,
  }) async {
    final now = Timestamp.now();

    final taskRef = _tasksRef.doc();
    final notificationRef = _notificationsRef.doc();

    final batch = _firestore.batch();

    // Menyimpan tugas.
    batch.set(taskRef, {
      'title': title,
      'description': description,
      'date': Timestamp.fromDate(date),
      'time': time,
      'category': category,
      'priority': priority,
      'reminderMinutesBefore': reminderMinutesBefore,
      'checklist': checklist,
      'attachmentPath': attachmentPath,
      'attachmentName': attachmentName,
      'isCompleted': false,
      'status': 'Belum dimulai',
      'activity': [
        {
          'action': 'Tugas dibuat',
          'createdAt': now,
        }
      ],
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    // Membuat notifikasi.
    batch.set(notificationRef, {
      'title': 'Tugas baru ditambahkan',
      'message': 'Tugas "$title" berhasil ditambahkan.',
      'type': 'task',
      'isRead': false,
      'taskId': taskRef.id,
      'createdAt': FieldValue.serverTimestamp(),
    });

    await batch.commit();

    if (reminderMinutesBefore != null) {
      await _scheduleReminder(
        taskId: taskRef.id,
        title: title,
        date: date,
        time: time,
        minutesBefore: reminderMinutesBefore,
      );
    }
  }

  // Memperbarui informasi tugas.
  static Future<void> updateTask({
    required String taskId,
    required Map<String, dynamic> data,
  }) async {
    await _tasksRef.doc(taskId).update({
      ...data,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    final updatedTask = (await _tasksRef.doc(taskId).get()).data();
    if (updatedTask != null) await _syncReminder(taskId, updatedTask);
  }

  // Menambahkan item checklist.
  static Future<void> addChecklistItem({
    required String taskId,
    required String title,
  }) async {
    await _tasksRef.doc(taskId).update({
      'checklist': FieldValue.arrayUnion([
        {
          'title': title,
          'isCompleted': false,
        }
      ]),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    await logActivity(
      taskId: taskId,
      action: 'Checklist ditambahkan',
    );
  }

  // Mengubah status checklist.
  static Future<void> updateChecklistItem({
    required String taskId,
    required int index,
    required bool isCompleted,
  }) async {
    final doc = await _tasksRef.doc(taskId).get();
    final data = doc.data();

    if (data == null) return;

    final checklist = List<Map<String, dynamic>>.from(
      (data['checklist'] ?? []).map(
        (item) => Map<String, dynamic>.from(item),
      ),
    );

    if (index < 0 || index >= checklist.length) return;

    checklist[index]['isCompleted'] = isCompleted;

    final allCompleted = checklist.isNotEmpty &&
        checklist.every(
          (item) => item['isCompleted'] == true,
        );

    await _tasksRef.doc(taskId).update({
      'checklist': checklist,
      'status': allCompleted
          ? 'Selesai'
          : checklist.any(
              (item) => item['isCompleted'] == true,
            )
              ? 'Sedang dikerjakan'
              : 'Belum dimulai',
      'isCompleted': allCompleted,
      'completedAt': allCompleted
          ? FieldValue.serverTimestamp()
          : FieldValue.delete(),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    if (allCompleted) {
      await NotificationService.cancelTaskReminder(taskId);
    } else {
      final updatedTask = (await _tasksRef.doc(taskId).get()).data();
      if (updatedTask != null) await _syncReminder(taskId, updatedTask);
    }

    await logActivity(
      taskId: taskId,
      action: isCompleted
          ? 'Checklist diselesaikan'
          : 'Checklist dibuka kembali',
    );
  }

  // Menghapus tugas.
  static Future<void> deleteTask(String taskId) async {
    await NotificationService.cancelTaskReminder(taskId);
    await _tasksRef.doc(taskId).delete();
  }

  // Menandai tugas selesai atau belum selesai.
  static Future<void> setTaskCompleted({
    required String taskId,
    required bool isCompleted,
  }) async {
    await _tasksRef.doc(taskId).update({
      'isCompleted': isCompleted,
      'status': isCompleted ? 'Selesai' : 'Belum dimulai',
      'completedAt': isCompleted
          ? FieldValue.serverTimestamp()
          : FieldValue.delete(),
      'updatedAt': FieldValue.serverTimestamp(),
      'activity': FieldValue.arrayUnion([
        {
          'action': isCompleted
              ? 'Tugas diselesaikan'
              : 'Tugas dibuka kembali',
          'createdAt': Timestamp.now(),
        }
      ]),
    });

    if (isCompleted) {
      await NotificationService.cancelTaskReminder(taskId);
    } else {
      final task = (await _tasksRef.doc(taskId).get()).data();
      if (task != null) await _syncReminder(taskId, task);
    }
  }

  // Menjadwalkan pengingat dengan mengikuti preferensi pengguna.
  static Future<void> _scheduleReminder({
    required String taskId,
    required String title,
    required DateTime date,
    required String time,
    required int minutesBefore,
  }) async {
    final user = await _firestore.collection('users').doc(_uid).get();
    final preferences =
        user.data()?['notificationPreferences'] as Map<String, dynamic>?;
    final enabled = preferences?['deadlineReminder'] as bool? ?? true;
    if (!enabled) {
      await NotificationService.cancelTaskReminder(taskId);
      return;
    }

    await NotificationService.scheduleTaskReminder(
      taskId: taskId,
      title: title,
      date: date,
      time: time,
      minutesBefore: minutesBefore,
    );
  }

  static Future<void> _syncReminder(
    String taskId,
    Map<String, dynamic> task,
  ) async {
    if (task['isCompleted'] == true) {
      await NotificationService.cancelTaskReminder(taskId);
      return;
    }

    final minutes = task['reminderMinutesBefore'];
    final dateValue = task['date'];
    DateTime? date;
    if (dateValue is Timestamp) date = dateValue.toDate();
    if (dateValue is DateTime) date = dateValue;

    if (minutes is! int || date == null) {
      await NotificationService.cancelTaskReminder(taskId);
      return;
    }

    await _scheduleReminder(
      taskId: taskId,
      title: (task['title'] ?? 'Tugas').toString(),
      date: date,
      time: (task['time'] ?? '').toString(),
      minutesBefore: minutes,
    );
  }

  // Menjadwalkan ulang pengingat tugas aktif setelah aplikasi dibuka.
  static Future<void> refreshTaskReminders() async {
    final snapshot = await _tasksRef.get();
    for (final document in snapshot.docs) {
      await _syncReminder(document.id, document.data());
    }
  }

  // Mencatat aktivitas tugas.
  static Future<void> logActivity({
    required String taskId,
    required String action,
  }) async {
    await _tasksRef.doc(taskId).update({
      'activity': FieldValue.arrayUnion([
        {
          'action': action,
          'createdAt': Timestamp.now(),
        }
      ]),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
