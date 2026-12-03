
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../services/task_service.dart';
import '../widgets/app_shell.dart';
import 'task_detail_screen.dart';
import 'profile_screen.dart';
import 'calendar_screen.dart';

class TasksScreen extends StatefulWidget {
  const TasksScreen({super.key});

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  final TextEditingController _searchController =
      TextEditingController();

  String _selectedFilter = 'Semua';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppShell(
      selectedIndex: 1,
      onDestinationSelected: _handleNavigation,
      child: _buildContent(),
    );
  }

  void _handleNavigation(int index) {
    if (index == 3) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const CalendarScreen(),
        ),
      );
      return;
    }

    if (index == 1) return;

    if (index == 0) {
      Navigator.pop(context);
      return;
    }

    if (index == 4) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const ProfileScreen(),
        ),
      );
      return;
    }

    if (index == 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Navigasi tambah tugas akan disambungkan berikutnya.',
          ),
        ),
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Halaman ini akan segera tersedia.'),
      ),
    );
  }

  Widget _buildContent() {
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
                child: Text('Gagal memuat tugas.'),
              );
            }

            if (snapshot.connectionState ==
                ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(),
              );
            }

            final tasks = snapshot.data?.docs ?? [];

            final filteredTasks = tasks.where((task) {
              final data = task.data();

              final title =
                  (data['title'] ?? '').toString().toLowerCase();

              final query =
                  _searchController.text.trim().toLowerCase();

              final matchesSearch = title.contains(query);
              final isCompleted = data['isCompleted'] == true;

              final matchesFilter =
                  _selectedFilter == 'Semua' ||
                  (_selectedFilter == 'Belum selesai' &&
                      !isCompleted) ||
                  (_selectedFilter == 'Selesai' &&
                      isCompleted);

              return matchesSearch && matchesFilter;
            }).toList();

            return LayoutBuilder(
              builder: (context, constraints) {
                final isDesktop = constraints.maxWidth >= 900;

                return SingleChildScrollView(
                  padding: EdgeInsets.all(
                    isDesktop ? 32 : 20,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: 1100,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Daftar Tugas',
                            style: theme.textTheme.headlineSmall
                                ?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: colors.onSurface,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Kelola semua rencana dan deadline-mu.',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 24),

                          TextField(
                            controller: _searchController,
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
                              hintText: 'Cari tugas...',
                              prefixIcon: const Icon(Icons.search),
                              suffixIcon:
                                  _searchController.text.isNotEmpty
                                      ? IconButton(
                                          icon: const Icon(Icons.close),
                                          onPressed: () {
                                            _searchController.clear();
                                            setState(() {});
                                          },
                                        )
                                      : null,
                              filled: true,
                              fillColor: colors.surface,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide(
                                  color: theme.dividerColor,
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide(
                                  color: theme.dividerColor,
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 16),

                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              'Semua',
                              'Belum selesai',
                              'Selesai',
                            ].map((filter) {
                              final selected =
                                  _selectedFilter == filter;

                              return ChoiceChip(
                                label: Text(filter),
                                selected: selected,
                                onSelected: (_) {
                                  setState(() {
                                    _selectedFilter = filter;
                                  });
                                },
                              );
                            }).toList(),
                          ),

                          const SizedBox(height: 24),

                          if (_selectedFilter == 'Semua') ...[
                            _buildTaskGroup(
                              context,
                              title: 'Belum selesai',
                              tasks: filteredTasks.where(
                                (task) =>
                                    task.data()['isCompleted'] != true,
                              ).toList(),
                              initiallyExpanded: true,
                              emptyTitle: 'Tidak ada tugas tertunda',
                              emptySubtitle:
                                  'Semua tugasmu sudah terselesaikan. Hebat!',
                              emptyMascotAsset:
                                  'assets/images/tasks_empty_happy_variant.png',
                            ),
                            const SizedBox(height: 12),
                            _buildTaskGroup(
                              context,
                              title: 'Selesai',
                              tasks: filteredTasks.where(
                                (task) =>
                                    task.data()['isCompleted'] == true,
                              ).toList(),
                              initiallyExpanded: false,
                              emptyTitle: 'Belum ada tugas selesai',
                              emptySubtitle:
                                  'Tugas yang kamu selesaikan akan muncul di sini.',
                              emptyMascotAsset:
                                  'assets/images/tasks_empty_sad.webp',
                            ),
                          ] else ...[
                            Text(
                              '${filteredTasks.length} tugas',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 12),
                            if (filteredTasks.isEmpty)
                              _buildEmptyState(
                                context,
                                title: _selectedFilter == 'Selesai'
                                    ? 'Belum ada tugas selesai'
                                    : 'Tidak ada tugas tertunda',
                                subtitle: _selectedFilter == 'Selesai'
                                    ? 'Tugas yang kamu selesaikan akan muncul di sini.'
                                    : 'Semua tugasmu sudah terselesaikan. Hebat!',
                                mascotAsset: _selectedFilter == 'Selesai'
                                    ? 'assets/images/tasks_empty_sad.webp'
                                    : 'assets/images/tasks_empty_happy_variant.png',
                              )
                            else
                              _buildCategoryGroups(
                                context,
                                filteredTasks,
                              ),
                          ],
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

  /// Mengelompokkan tugas berdasarkan kategori.
  Widget _buildCategoryGroups(
    BuildContext context,
    List<QueryDocumentSnapshot<Map<String, dynamic>>> tasks,
  ) {
    final groupedTasks =
        <String, List<QueryDocumentSnapshot<Map<String, dynamic>>>>{};

    for (final task in tasks) {
      final rawCategory =
          (task.data()['category'] ?? 'Pribadi').toString();

      final category =
          rawCategory.trim().isEmpty ? 'Pribadi' : rawCategory;

      groupedTasks.putIfAbsent(category, () => []).add(task);
    }

    return Column(
      children: groupedTasks.entries.map((entry) {
        final category = entry.key;
        final categoryTasks = entry.value;
        final theme = Theme.of(context);
        final colors = theme.colorScheme;

        return Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: theme.dividerColor),
          ),
          child: Theme(
            data: theme.copyWith(
              dividerColor: Colors.transparent,
            ),
            child: ExpansionTile(
              initiallyExpanded: true,
              tilePadding: const EdgeInsets.symmetric(
                horizontal: 14,
              ),
              childrenPadding: const EdgeInsets.fromLTRB(
                10,
                0,
                10,
                4,
              ),
              title: Row(
                children: [
                  Expanded(
                    child: Text(
                      category,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: colors.primary.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${categoryTasks.length} tugas',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              children: categoryTasks
                  .map(
                    (task) => _buildTaskCard(
                      context,
                      task.id,
                      task.data(),
                    ),
                  )
                  .toList(),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildTaskGroup(
    BuildContext context, {
    required String title,
    required List<QueryDocumentSnapshot<Map<String, dynamic>>> tasks,
    required bool initiallyExpanded,
    required String emptyTitle,
    required String emptySubtitle,
    required String emptyMascotAsset,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Theme(
        data: theme.copyWith(
          dividerColor: Colors.transparent,
        ),
        child: ExpansionTile(
          initiallyExpanded: initiallyExpanded,
          tilePadding: const EdgeInsets.symmetric(
            horizontal: 14,
          ),
          childrenPadding: const EdgeInsets.fromLTRB(
            10,
            0,
            10,
            12,
          ),
          title: Row(
            children: [
              Icon(
                title == 'Selesai'
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 18,
                color: colors.primary,
              ),
              const SizedBox(width: 9),
              Text(
                title,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 7),
              Text(
                '${tasks.length} tugas',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
          children: [
            if (tasks.isEmpty)
              _buildEmptyState(
                context,
                title: emptyTitle,
                subtitle: emptySubtitle,
                mascotAsset: emptyMascotAsset,
                compact: true,
              )
            else
              _buildCategoryGroups(context, tasks),
          ],
        ),
      ),
    );
  }

  Widget _buildTaskCard(
    BuildContext context,
    String taskId,
    Map<String, dynamic> data,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final title = (data['title'] ?? 'Tanpa judul').toString();
    final description =
        (data['description'] ?? '').toString();
    final category =
        (data['category'] ?? 'Pribadi').toString();
    final priority =
        (data['priority'] ?? 'Sedang').toString();
    final time = (data['time'] ?? '').toString();
    final isCompleted = data['isCompleted'] == true;

    DateTime? deadline;
    final dateData = data['date'];

    if (dateData is Timestamp) {
      deadline = dateData.toDate();

      final parts = time.split(':');

      if (parts.length == 2) {
        deadline = DateTime(
          deadline.year,
          deadline.month,
          deadline.day,
          int.tryParse(parts[0]) ?? 0,
          int.tryParse(parts[1]) ?? 0,
        );
      }
    }

    final now = DateTime.now();

    final isOverdue = !isCompleted &&
        deadline != null &&
        deadline.isBefore(now);

    final isNearDeadline = !isCompleted &&
        deadline != null &&
        !isOverdue &&
        deadline.difference(now).inHours < 24;

    final deadlineColor = isOverdue
        ? colors.error
        : isNearDeadline
            ? Colors.orange
            : colors.onSurfaceVariant;

    String deadlineText = 'Deadline belum diatur';

    if (deadline != null) {
      deadlineText =
          '${deadline.day.toString().padLeft(2, '0')}/'
          '${deadline.month.toString().padLeft(2, '0')}/'
          '${deadline.year}';

      if (time.isNotEmpty) {
        deadlineText += ' · $time';
      }
    }

    final statusLabel = isCompleted
        ? 'Selesai'
        : isOverdue
            ? 'Terlambat'
            : isNearDeadline
                ? 'Mendekati deadline'
                : 'Belum selesai';

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => TaskDetailScreen(
              taskId: taskId,
            ),
          ),
        );
      },
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: theme.dividerColor,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      decoration: isCompleted
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  isCompleted
                      ? Icons.check_circle
                      : Icons.radio_button_unchecked,
                  color: isCompleted
                      ? Colors.green
                      : colors.onSurfaceVariant,
                ),
              ],
            ),
            if (description.isNotEmpty) ...[
              const SizedBox(height: 7),
              Text(
                description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 14),
            Row(
              children: [
                Icon(
                  Icons.calendar_today_outlined,
                  size: 16,
                  color: deadlineColor,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    deadlineText,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: deadlineColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _buildTag(context, category),
                _buildTag(context, 'Prioritas $priority'),
                _buildTag(context, statusLabel),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTag(BuildContext context, String label) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: colors.primary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildEmptyState(
    BuildContext context, {
    required String title,
    required String subtitle,
    required String mascotAsset,
    bool compact = false,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        16,
        compact ? 12 : 22,
        16,
        compact ? 14 : 22,
      ),
      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: 0.055),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: colors.primary.withValues(alpha: 0.16),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(
            mascotAsset,
            width: compact ? 150 : 205,
            height: compact ? 112 : 158,
            fit: BoxFit.contain,
            semanticLabel:
                title == 'Belum ada tugas selesai'
                    ? 'Maskot kalender Daymark berekspresi sedih'
                    : 'Maskot kalender Daymark tersenyum ceria',
          ),
          const SizedBox(height: 6),
          Text(
            title,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: colors.onSurface,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}
