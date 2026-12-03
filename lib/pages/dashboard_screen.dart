import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../services/task_service.dart';
import '../widgets/app_shell.dart';
import 'profile_screen.dart';
import 'add_task_screen.dart';
import 'tasks_screen.dart';
import 'task_detail_screen.dart';
import 'statistics_progress_screen.dart';
import 'calendar_screen.dart';
import 'dart:convert';
import '../services/user_service.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
    Map<String, dynamic>? _profileData;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      final profile = await UserService.getUserProfile(user.uid);

      if (!mounted) return;

      setState(() {
        _profileData = profile;
      });
    } catch (e) {
      debugPrint('Gagal memuat profil Dashboard: $e');
    }
  }
    String get userName {
    final firestoreName = _profileData?['name'] as String?;

    if (firestoreName?.trim().isNotEmpty == true) {
      return firestoreName!.trim();
    }

    final user = FirebaseAuth.instance.currentUser;

    if (user?.displayName?.trim().isNotEmpty == true) {
      return user!.displayName!.trim();
    }

    return user?.email?.split('@').first ?? 'Pengguna';
  }

  String get firstName {
    final parts = userName
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'Pengguna';

    final name = parts.first;
    return name.length == 1
        ? name.toUpperCase()
        : '${name[0].toUpperCase()}${name.substring(1)}';
  }

  String get userInitials {
    final parts = userName
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'P';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  String get currentDate {
    const weekdays = [
      'Senin',
      'Selasa',
      'Rabu',
      'Kamis',
      'Jumat',
      'Sabtu',
      'Minggu',
    ];
    const months = [
      'Januari',
      'Februari',
      'Maret',
      'April',
      'Mei',
      'Juni',
      'Juli',
      'Agustus',
      'September',
      'Oktober',
      'November',
      'Desember',
    ];

    final now = DateTime.now();
    return '${weekdays[now.weekday - 1]}, ${now.day} '
        '${months[now.month - 1]} ${now.year}';
  }

  @override
  Widget build(BuildContext context) {
    return AppShell(
      selectedIndex: 0,
      onDestinationSelected: _handleNavigation,
      child: _buildDashboardContent(),
    );
  }

  void _handleNavigation(int index) {
    if (index == 0) return;

    if (index == 1) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const TasksScreen()),
      );
      return;
    }

    if (index == 2) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const AddTaskScreen()),
      );
      return;
    }

    if (index == 3) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const CalendarScreen()),
      );
      return;
    }

       if (index == 4) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const ProfileScreen()),
      ).then((_) {
        _loadProfile();
      });
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Halaman ini akan segera tersedia.')),
    );
  }

  Widget _buildDashboardContent() {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      color: theme.scaffoldBackgroundColor,
      child: SafeArea(
        child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: TaskService.getTasks(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Center(
                child: Text('Gagal memuat tugas. Periksa koneksi internet.'),
              );
            }

            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            final tasks = snapshot.data?.docs ?? [];

            final completedTasks = tasks.where((task) {
              return task.data()['isCompleted'] == true;
            }).length;

            final totalTasks = tasks.length;

            final progress = totalTasks == 0
                ? 0.0
                : completedTasks / totalTasks;

            return LayoutBuilder(
              builder: (context, constraints) {
                final isDesktop = constraints.maxWidth >= 1100;

                return SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    horizontal: isDesktop ? 32 : 16,
                    vertical: isDesktop
                        ? 32
                        : (constraints.maxHeight < 680 ? 10 : 14),
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1200),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildHeader(context),

                          const SizedBox(height: 8),

                          Text(
                            'Hai, $firstName!',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontSize: 22,
                              height: 1.18,
                              letterSpacing: -0.25,
                              fontWeight: FontWeight.w700,
                              color: colors.onSurface,
                            ),
                          ),

                          const SizedBox(height: 4),

                          Text(
                            '$currentDate · Waktunya melangkah maju.',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontSize: 11,
                              height: 1.35,
                              color: colors.onSurfaceVariant,
                            ),
                          ),

                          const SizedBox(height: 15),

                          if (isDesktop)
                            _buildDesktopContent(
                              context,
                              tasks,
                              completedTasks,
                              totalTasks,
                              progress,
                            )
                          else
                            _buildMainContent(
                              context,
                              tasks,
                              completedTasks,
                              totalTasks,
                              progress,
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return SizedBox(
      height: 48,
      child: Row(
        children: [
          // Brand dibuat dari ikon + teks agar tagline tetap terbaca
          // dan warna nama Daymark otomatis mengikuti tema terang/gelap.
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset(
                'assets/images/daymark_mark.png',
                width: 39,
                height: 39,
                fit: BoxFit.contain,
              ),
              const SizedBox(width: 7),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Daymark',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontSize: 19,
                      height: 1.0,
                      letterSpacing: -0.35,
                      fontWeight: FontWeight.w800,
                      color: colors.onSurface,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Make Today Count.',
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontSize: 9.5,
                      height: 1.0,
                      letterSpacing: 0.12,
                      fontWeight: FontWeight.w500,
                      color: colors.primary,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const Spacer(),
          InkWell(
            onTap: () => _handleNavigation(4),
            borderRadius: BorderRadius.circular(30),
            child:CircleAvatar(
              radius: 23,
              backgroundColor: colors.primary.withValues(alpha: 0.17),
              backgroundImage: _profileData?['photoBase64'] != null &&
                      (_profileData!['photoBase64'] as String).isNotEmpty
                  ? MemoryImage(
                      base64Decode(_profileData!['photoBase64'] as String),
                    )
                  : (user?.photoURL != null
                      ? NetworkImage(user!.photoURL!)
                      : null),
              child: (_profileData?['photoBase64'] == null ||
                          (_profileData!['photoBase64'] as String).isEmpty) &&
                      user?.photoURL == null
                  ? Text(
                      userInitials,
                      style: TextStyle(
                        color: colors.primary,
                        fontSize: userInitials.length > 1 ? 14.5 : 17,
                        height: 1,
                        letterSpacing: 0.25,
                        fontWeight: FontWeight.w800,
                      ),
                    )
                  : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMainContent(
    BuildContext context,
    List<QueryDocumentSnapshot<Map<String, dynamic>>> tasks,
    int completed,
    int total,
    double progress,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (tasks.isEmpty) ...[
          _buildEmptyState(context),
        ] else ...[
          _buildProgressCard(context, completed, total, progress, tasks),
          const SizedBox(height: 24),
          _buildTaskSection(context, tasks),
        ],
      ],
    );
  }

  Widget _buildDesktopContent(
    BuildContext context,
    List<QueryDocumentSnapshot<Map<String, dynamic>>> tasks,
    int completed,
    int total,
    double progress,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 7,
          child: _buildMainContent(context, tasks, completed, total, progress),
        ),
        const SizedBox(width: 24),
        Expanded(flex: 3, child: _buildSidePanel(context, tasks)),
      ],
    );
  }

  Widget _buildSidePanel(
    BuildContext context,
    List<QueryDocumentSnapshot<Map<String, dynamic>>> tasks,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: theme.dividerColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Hari ini',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                '${tasks.length} tugas terdaftar',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _buildMascotCard(context),
      ],
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final mascotHeight = (screenHeight * 0.215).clamp(170.0, 198.0).toDouble();

    // Ungu dan teks pada kartu mengikuti tema aktif agar tetap kontras.
    final cardColor = isDark
        ? const Color(0xFF25233B)
        : const Color(0xFFEEEAFE);
    final cardBorderColor = isDark
        ? const Color(0xFF393550)
        : const Color(0xFFE6E0FF);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 19),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(21),
        border: Border.all(color: cardBorderColor, width: isDark ? 0.8 : 0.6),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: mascotHeight,
            child: Image.asset(
              'assets/images/dashboard_mascot_trim.png',
              fit: BoxFit.contain,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Hari baru, peluang baru.',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium?.copyWith(
              fontSize: 18.5,
              height: 1.25,
              letterSpacing: -0.1,
              fontWeight: FontWeight.w700,
              color: colors.onSurface,
            ),
          ),
          const SizedBox(height: 9),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 315),
            child: Text(
              'Belum ada tugas. Yuk, tulis satu hal kecil '
              'yang ingin kamu selesaikan hari ini.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontSize: 12.5,
                height: 1.5,
                letterSpacing: 0.05,
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: 17),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const AddTaskScreen(),
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(double.infinity, 48),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                textStyle: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.05,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text('+ Buat tugas pertamamu'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProgressCard(
    BuildContext context,
    int completed,
    int total,
    double progress,
    List<QueryDocumentSnapshot<Map<String, dynamic>>> tasks,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final remaining = (total - completed).clamp(0, total);

    final String encouragement;
    if (total == 0) {
      encouragement = 'Tambahkan tugas pertamamu dan mulai atur harimu!';
    } else if (remaining == 0) {
      encouragement = 'Semua tugas berhasil diselesaikan. Hebat!';
    } else if (remaining == 1) {
      encouragement = 'Tinggal 1 tugas lagi. Kamu pasti bisa!';
    } else {
      encouragement = 'Tinggal $remaining tugas lagi. Sedikit lagi, kamu hebat!';
    }

    return Material(
      color: colors.primary,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => StatisticsProgressScreen(
                tasks: tasks,
                onDestinationSelected: (index) {
                  Navigator.of(context).pop();
                  if (index != 0) {
                    _handleNavigation(index);
                  }
                },
              ),
            ),
          );
        },
        child: Padding(
          // Jarak dalam kartu dibuat lebih rapat agar mengikuti komposisi UI Figma.
          padding: const EdgeInsets.fromLTRB(18, 15, 18, 15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                // Teks dimulai dari atas, tidak ditengahkan mengikuti tinggi maskot.
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 6,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'PROGRES MINGGU INI',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colors.onPrimary.withValues(alpha: 0.9),
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.35,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '$completed dari $total tugas',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: colors.onPrimary,
                            fontSize: 27,
                            height: 1.12,
                            letterSpacing: -0.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          encouragement,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.onPrimary.withValues(alpha: 0.88),
                            fontSize: 13,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 4,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Image.asset(
                        'assets/images/dashboard_mascot_joyful.png',
                        height: 108,
                        fit: BoxFit.contain,
                        semanticLabel: 'Maskot Daymark bersorak hore dengan gembira',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 9),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: LinearProgressIndicator(
                  value: progress.clamp(0.0, 1.0),
                  minHeight: 8,
                  backgroundColor: colors.onPrimary.withValues(alpha: 0.28),
                  valueColor: AlwaysStoppedAnimation<Color>(colors.onPrimary),
                ),
              ),
              const SizedBox(height: 2),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTaskSection(
    BuildContext context,
    List<QueryDocumentSnapshot<Map<String, dynamic>>> tasks,
  ) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Fokus hari ini',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        ...tasks.map((task) {
          return _buildTaskCard(context, task.id, task.data());
        }),
      ],
    );
  }

  Widget _buildTaskCard(
    BuildContext context,
    String taskId,
    Map<String, dynamic> data,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final isCompleted = data['isCompleted'] == true;
    final title = data['title'] ?? 'Tanpa judul';
    final time = data['time'] ?? '';
    final category = data['category'] ?? 'Pribadi';
    final priority = data['priority'] ?? 'Sedang';

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => TaskDetailScreen(taskId: taskId),
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: theme.dividerColor),
        ),
        child: Row(
          children: [
            Checkbox(
              value: isCompleted,
              activeColor: colors.primary,
              onChanged: (value) async {
                try {
                  await TaskService.setTaskCompleted(
                    taskId: taskId,
                    isCompleted: value ?? false,
                  );
                } catch (e) {
                  if (!context.mounted) return;

                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Gagal memperbarui tugas.')),
                  );
                }
              },
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      decoration: isCompleted
                          ? TextDecoration.lineThrough
                          : TextDecoration.none,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '$time · $category · Prioritas $priority',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMascotCard(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Image.asset(
            'assets/images/dashboard_mascot.png',
            height: 140,
            fit: BoxFit.contain,
          ),
          const SizedBox(height: 12),
          Text(
            'Daymark selalu menemani.',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Satu langkah kecil hari ini adalah awal yang baik.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
