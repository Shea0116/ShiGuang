import 'package:flutter/material.dart';

import '../data/app_store.dart';
import '../models/app_models.dart';
import '../theme/app_theme.dart';
import 'dialogs/edit_event_dialog.dart';
import 'dialogs/edit_note_dialog.dart';
import 'screens/home_page.dart';
import 'screens/moments_page.dart';
import 'screens/notes_page.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.store, this.onLogout});

  final AppStore store;
  final Future<void> Function()? onLogout;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _pageIndex = 0;

  static const _destinations = [
    (
      icon: Icons.space_dashboard_outlined,
      selected: Icons.space_dashboard,
      label: '今日',
    ),
    (
      icon: Icons.sticky_note_2_outlined,
      selected: Icons.sticky_note_2,
      label: '便签',
    ),
    (
      icon: Icons.hourglass_empty_rounded,
      selected: Icons.hourglass_bottom_rounded,
      label: '时光',
    ),
  ];

  Future<void> _editNote([NoteItem? note]) async {
    final result = await showDialog<NoteItem>(
      context: context,
      builder: (_) => EditNoteDialog(note: note),
    );
    if (result != null) await widget.store.saveNote(result);
  }

  Future<void> _editEvent([MomentEvent? event]) async {
    final result = await showDialog<MomentEvent>(
      context: context,
      builder: (_) => EditEventDialog(event: event),
    );
    if (result != null) await widget.store.saveEvent(result);
  }

  Future<void> _showCreateMenu() async {
    final choice = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('记录此刻', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 16),
              _CreateTile(
                icon: Icons.edit_note_rounded,
                color: AppColors.butter,
                title: '写一张便签',
                subtitle: '记下想法、清单或灵感',
                onTap: () => Navigator.pop(context, 0),
              ),
              const SizedBox(height: 10),
              _CreateTile(
                icon: Icons.auto_awesome_rounded,
                color: AppColors.lavender,
                title: '添加重要日子',
                subtitle: '创建倒计时或纪念日',
                onTap: () => Navigator.pop(context, 1),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted) return;
    if (choice == 0) await _editNote();
    if (choice == 1) await _editEvent();
  }

  void _handleCreate() {
    if (_pageIndex == 1) {
      _editNote();
    } else if (_pageIndex == 2) {
      _editEvent();
    } else {
      _showCreateMenu();
    }
  }

  Widget _buildPage() {
    return switch (_pageIndex) {
      0 => HomePage(
        store: widget.store,
        onOpenNotes: () => setState(() => _pageIndex = 1),
        onOpenMoments: () => setState(() => _pageIndex = 2),
        onEditNote: _editNote,
      ),
      1 => NotesPage(store: widget.store, onEdit: _editNote),
      _ => MomentsPage(store: widget.store, onEdit: _editEvent),
    };
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 880;
    final page = KeyedSubtree(key: ValueKey(_pageIndex), child: _buildPage());

    return Scaffold(
      body: Column(
        children: [
          _AccountBar(store: widget.store, onLogout: widget.onLogout),
          Expanded(
            child: Row(
              children: [
                if (wide)
                  _DesktopSidebar(
                    selectedIndex: _pageIndex,
                    destinations: _destinations,
                    onSelected: (value) => setState(() => _pageIndex = value),
                  ),
                Expanded(
                  child: SafeArea(
                    top: false,
                    left: !wide,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child: page,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: _pageIndex,
              backgroundColor: AppColors.surface,
              indicatorColor: AppColors.primarySoft,
              onDestinationSelected: (value) =>
                  setState(() => _pageIndex = value),
              destinations: [
                for (var index = 0; index < _destinations.length; index++)
                  NavigationDestination(
                    icon: index == 0
                        ? const _BrandLogo(size: 25, muted: true)
                        : Icon(_destinations[index].icon),
                    selectedIcon: index == 0
                        ? const _BrandLogo(size: 27)
                        : Icon(_destinations[index].selected),
                    label: _destinations[index].label,
                  ),
              ],
            ),
      floatingActionButton: wide
          ? FloatingActionButton.extended(
              onPressed: _handleCreate,
              icon: const Icon(Icons.add_rounded),
              label: Text(
                _pageIndex == 1
                    ? '新建便签'
                    : _pageIndex == 2
                    ? '添加日子'
                    : '记录',
              ),
            )
          : FloatingActionButton(
              onPressed: _handleCreate,
              tooltip: '新建',
              child: const Icon(Icons.add_rounded),
            ),
    );
  }
}

class _AccountBar extends StatelessWidget {
  const _AccountBar({required this.store, this.onLogout});

  final AppStore store;
  final Future<void> Function()? onLogout;

  @override
  Widget build(BuildContext context) {
    final (icon, label, color) = switch (store.syncState) {
      SyncState.syncing => (Icons.sync_rounded, '正在同步', AppColors.primary),
      SyncState.synced => (
        Icons.cloud_done_outlined,
        '已同步',
        const Color(0xFF4C8064),
      ),
      SyncState.error => (Icons.cloud_off_outlined, '离线使用', AppColors.muted),
      SyncState.offline => (
        Icons.cloud_queue_outlined,
        '等待同步',
        AppColors.muted,
      ),
    };
    return Material(
      color: AppColors.surface,
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 48,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Tooltip(
                  message: store.syncError ?? '点击立即同步',
                  child: TextButton.icon(
                    onPressed: store.syncState == SyncState.syncing
                        ? null
                        : store.sync,
                    icon: Icon(icon, size: 18, color: color),
                    label: Text(label, style: TextStyle(color: color)),
                  ),
                ),
                const SizedBox(width: 4),
                PopupMenuButton<String>(
                  tooltip: '账户',
                  onSelected: (value) {
                    if (value == 'logout') onLogout?.call();
                  },
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      enabled: false,
                      child: Text('已登录：${store.username}'),
                    ),
                    if (onLogout != null)
                      const PopupMenuItem(
                        value: 'logout',
                        child: Row(
                          children: [
                            Icon(Icons.logout_rounded, size: 18),
                            SizedBox(width: 10),
                            Text('退出登录'),
                          ],
                        ),
                      ),
                  ],
                  child: const Padding(
                    padding: EdgeInsets.all(9),
                    child: Icon(
                      Icons.account_circle_outlined,
                      color: AppColors.muted,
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
}

class _DesktopSidebar extends StatelessWidget {
  const _DesktopSidebar({
    required this.selectedIndex,
    required this.destinations,
    required this.onSelected,
  });

  final int selectedIndex;
  final List<({IconData icon, IconData selected, String label})> destinations;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 224,
      color: AppColors.surface,
      padding: const EdgeInsets.fromLTRB(20, 32, 20, 24),
      child: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  _BrandLogo(size: 38),
                  SizedBox(width: 12),
                  Text(
                    '拾光',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 42),
            for (var index = 0; index < destinations.length; index++) ...[
              _SidebarItem(
                icon: selectedIndex == index
                    ? destinations[index].selected
                    : destinations[index].icon,
                brandIcon: index == 0,
                label: destinations[index].label,
                selected: selectedIndex == index,
                onTap: () => onSelected(index),
              ),
              const SizedBox(height: 8),
            ],
            const Spacer(),
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text(
                '把日子过成喜欢的样子',
                style: TextStyle(
                  color: AppColors.muted,
                  fontSize: 12,
                  height: 1.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BrandLogo extends StatelessWidget {
  const _BrandLogo({required this.size, this.muted = false});

  final double size;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: muted ? .58 : 1,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size * .3),
        child: Image.asset(
          'assets/branding/shiguang_logo.png',
          width: size,
          height: size,
          filterQuality: FilterQuality.medium,
        ),
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  const _SidebarItem({
    required this.icon,
    required this.brandIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final bool brandIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.primarySoft : Colors.transparent,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              if (brandIcon)
                _BrandLogo(size: 23, muted: !selected)
              else
                Icon(
                  icon,
                  color: selected ? AppColors.primary : AppColors.muted,
                  size: 21,
                ),
              const SizedBox(width: 14),
              Text(
                label,
                style: TextStyle(
                  color: selected ? AppColors.primary : AppColors.muted,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CreateTile extends StatelessWidget {
  const _CreateTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      tileColor: color.withValues(alpha: .55),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      leading: CircleAvatar(
        backgroundColor: color,
        child: Icon(icon, color: AppColors.ink),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 15),
    );
  }
}
