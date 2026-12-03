
import 'package:flutter/material.dart';

class AppShell extends StatefulWidget {
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final Widget child;

  const AppShell({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.child,
  });

  static const double desktopBreakpoint = 800;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with SingleTickerProviderStateMixin {
  late final AnimationController _addButtonController;
  late final Animation<double> _addButtonLift;
  late final Animation<double> _addButtonScale;

  @override
  void initState() {
    super.initState();
    _addButtonController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1250),
    )..repeat(reverse: true);
    final animationCurve = CurvedAnimation(
      parent: _addButtonController,
      curve: Curves.easeInOut,
    );
    _addButtonLift = Tween<double>(begin: 0, end: -3.0).animate(
      animationCurve,
    );
    _addButtonScale = Tween<double>(begin: 1.0, end: 1.045).animate(
      animationCurve,
    );
  }

  @override
  void dispose() {
    _addButtonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= AppShell.desktopBreakpoint;

        if (isDesktop) {
          return Scaffold(
            body: Row(
              children: [
                _buildSidebar(context),
                Expanded(child: widget.child),
              ],
            ),
          );
        }

        return Scaffold(
          body: widget.child,
          bottomNavigationBar: _buildBottomNavigation(context),
        );
      },
    );
  }

  Widget _buildSidebar(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      width: 250,
      color: colors.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 36),
            child: Image.asset(
              'assets/images/logo.png',
              width: 145,
              fit: BoxFit.contain,
            ),
          ),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              'RUANG KERJAMU',
              style: theme.textTheme.labelSmall?.copyWith(
                color: colors.onSurfaceVariant,
                fontSize: 9,
                letterSpacing: 1,
              ),
            ),
          ),

          const SizedBox(height: 16),

          _sidebarItem(context, 0, Icons.home_outlined, 'Beranda'),
          _sidebarItem(context, 1, Icons.check_box_outlined, 'Daftar tugas'),
          _sidebarItem(context, 3, Icons.calendar_month_outlined, 'Kalender'),
          _sidebarItem(context, 5, Icons.sell_outlined, 'Kategori & label'),
          _sidebarItem(context, 6, Icons.bar_chart_outlined, 'Statistik'),
          _sidebarItem(context, 7, Icons.notifications_none, 'Notifikasi'),

          const Spacer(),

          Padding(
            padding: const EdgeInsets.all(16),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: colors.primary.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                'Satu tugas lagi?\nKamu pasti bisa.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),

          const Divider(height: 1),

          _sidebarItem(
            context,
            4,
            Icons.person_outline,
            'Profil & pengaturan',
          ),

          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _sidebarItem(
    BuildContext context,
    int index,
    IconData icon,
    String label,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isSelected = widget.selectedIndex == index;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 3,
      ),
      child: Material(
        color: isSelected
            ? colors.primary.withValues(alpha: 0.12)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => widget.onDestinationSelected(index),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 12,
            ),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 19,
                  color: isSelected
                      ? colors.primary
                      : colors.onSurfaceVariant,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: isSelected
                          ? colors.primary
                          : colors.onSurfaceVariant,
                      fontWeight: isSelected
                          ? FontWeight.w600
                          : FontWeight.normal,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomNavigation(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return SafeArea(
      top: false,
      child: Container(
        height: 64,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          color: colors.surface,
          border: Border(
            top: BorderSide(
              color: theme.dividerColor.withValues(alpha: 0.35),
              width: 0.7,
            ),
          ),
        ),
        child: Row(
          children: [
            _bottomItem(
              context, 0, Icons.home_outlined, 'Beranda',
            ),
            _bottomItem(
              context, 1, Icons.assignment_outlined, 'Tugas',
            ),
            Expanded(
              child: Center(
                child: AnimatedBuilder(
                  animation: _addButtonController,
                  builder: (context, child) {
                    return Transform.translate(
                      offset: Offset(0, _addButtonLift.value),
                      child: Transform.scale(
                        scale: _addButtonScale.value,
                        child: child,
                      ),
                    );
                  },
                  child: SizedBox(
                    width: 50,
                    height: 50,
                    child: Material(
                      color: colors.primary,
                      elevation: 5,
                      shadowColor: colors.primary.withValues(alpha: 0.35),
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => widget.onDestinationSelected(2),
                        child: Icon(
                          Icons.add,
                          size: 30,
                          color: colors.onPrimary,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            _bottomItem(
              context,
              3,
              Icons.calendar_month_outlined,
              'Kalender',
            ),
            _bottomItem(
              context, 4, Icons.person_outline, 'Profil',
            ),
          ],
        ),
      ),
    );
  }

  Widget _bottomItem(
    BuildContext context,
    int index,
    IconData icon,
    String label,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isSelected = widget.selectedIndex == index;

    return Expanded(
      child: InkWell(
        onTap: () => widget.onDestinationSelected(index),
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          height: 64,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 20,
                color: isSelected
                    ? colors.primary
                    : colors.onSurfaceVariant,
              ),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontSize: 9.5,
                  height: 1.1,
                  color: isSelected
                      ? colors.primary
                      : colors.onSurfaceVariant,
                  fontWeight: isSelected
                      ? FontWeight.w700
                      : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

}
