import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/dashboard_data.dart';
import '../models/feature_module.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/buildpro_widgets.dart';
import 'module_screen.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key, required this.onNavigate});

  final ValueChanged<int> onNavigate;

  void _openModule(BuildContext context, FeatureModule module) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ModuleScreen(module: module)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    final dashboard = app.dashboard;
    final preview = app.isPreview;
    final selectedSite = app.selectedSite;
    final stats = [
      _StatData(
        'Active sites',
        _statValue(dashboard?.activeSites, preview ? '03' : null),
        Icons.domain_rounded,
        const Color(0xFF4677E8),
      ),
      _StatData(
        'Total workers',
        _statValue(dashboard?.workers, preview ? '128' : null),
        Icons.groups_rounded,
        const Color(0xFF28A879),
      ),
      _StatData(
        'Today’s attendance',
        _statValue(dashboard?.attendance, preview ? '86%' : null),
        Icons.fact_check_rounded,
        const Color(0xFF9B68D8),
      ),
      _StatData(
        'Monthly expenses',
        _statValue(dashboard?.expenses, preview ? '₹8.4L' : null),
        Icons.account_balance_wallet_rounded,
        AppColors.orange,
      ),
      _StatData(
        'Active rentals',
        _statValue(dashboard?.rentals, preview ? '32' : null),
        Icons.construction_rounded,
        const Color(0xFF13A7A0),
      ),
      _StatData(
        'Pending payments',
        _statValue(dashboard?.pendingPayments, preview ? '₹1.2L' : null),
        Icons.payments_rounded,
        const Color(0xFFEA6A75),
      ),
    ];

    return RefreshIndicator(
      onRefresh: app.loadDashboard,
      color: AppColors.orange,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                _DashboardHeader(
                  name: app.contractorName,
                  sites: app.sites,
                  selectedSite: selectedSite,
                  alertCount: preview
                      ? 3
                      : (dashboard?.pendingItems.length ?? 0),
                  onNotifications: () => onNavigate(3),
                  onProfile: () => onNavigate(4),
                ),
                if (preview) ...[
                  const SizedBox(height: 16),
                  const PreviewBanner(),
                ] else if (app.error != null) ...[
                  const SizedBox(height: 16),
                  _LoadError(message: app.error!, onRetry: app.loadDashboard),
                ],
                const SizedBox(height: 18),
                _HeroCard(
                  site: selectedSite,
                  preview: preview,
                  onTap: () => onNavigate(1),
                ),
                const SizedBox(height: 22),
                const SectionHeading(title: 'Your business at a glance'),
                const SizedBox(height: 11),
                GridView.builder(
                  itemCount: stats.length,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 11,
                    crossAxisSpacing: 11,
                    mainAxisExtent: 102,
                  ),
                  itemBuilder: (context, index) =>
                      _StatCard(data: stats[index]),
                ),
                const SizedBox(height: 22),
                SectionHeading(
                  title: 'Services',
                  trailing: '${featureModules.length} modules',
                ),
                const SizedBox(height: 10),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final columns = constraints.maxWidth < 355 ? 2 : 3;
                    return GridView.builder(
                      itemCount: featureModules.length,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                        mainAxisExtent: 110,
                      ),
                      itemBuilder: (context, index) => _ModuleTile(
                        module: featureModules[index],
                        onTap: () =>
                            _openModule(context, featureModules[index]),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 22),
                const SectionHeading(title: 'Quick actions'),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _QuickAction(
                      label: 'Attendance',
                      icon: Icons.fact_check_rounded,
                      onTap: () => _openModule(context, featureModules[0]),
                    ),
                    const SizedBox(width: 9),
                    _QuickAction(
                      label: 'Expense',
                      icon: Icons.add_card_rounded,
                      onTap: () => _openModule(context, featureModules[1]),
                    ),
                    const SizedBox(width: 9),
                    _QuickAction(
                      label: 'Rental',
                      icon: Icons.construction_rounded,
                      onTap: () => _openModule(context, featureModules[2]),
                    ),
                    const SizedBox(width: 9),
                    _QuickAction(
                      label: 'DPR',
                      icon: Icons.assignment_rounded,
                      onTap: () => _openModule(context, featureModules[13]),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                _ListSection(
                  title: 'Recent transactions',
                  trailing: 'See all',
                  onTap: () => onNavigate(2),
                  rows: preview
                      ? const [
                          _PreviewRow(
                            title: 'Cement purchase',
                            subtitle: 'Riverside Residency · Today',
                            value: '− ₹42,800',
                            icon: Icons.shopping_bag_outlined,
                            color: Color(0xFF13A7A0),
                          ),
                          _PreviewRow(
                            title: 'Labour payment',
                            subtitle: 'Greenfield Villa · Yesterday',
                            value: '− ₹18,500',
                            icon: Icons.groups_outlined,
                            color: Color(0xFF28A879),
                          ),
                        ]
                      : _transactionRows(dashboard?.transactions),
                ),
                const SizedBox(height: 18),
                _ListSection(
                  title: 'Recent site activities',
                  trailing: 'All sites',
                  onTap: () => onNavigate(1),
                  rows: preview
                      ? const [
                          _PreviewRow(
                            title: 'Foundation work completed',
                            subtitle: 'Riverside Residency · 10:45 AM',
                            icon: Icons.foundation_rounded,
                            color: Color(0xFF4677E8),
                          ),
                          _PreviewRow(
                            title: 'Material delivery received',
                            subtitle: 'Greenfield Villa · 9:20 AM',
                            icon: Icons.local_shipping_outlined,
                            color: Color(0xFFDB7050),
                          ),
                        ]
                      : _activityRows(dashboard?.activities),
                ),
                const SizedBox(height: 18),
                _ListSection(
                  title: 'Pending payments',
                  trailing: 'Manage',
                  onTap: () => _openModule(context, featureModules[11]),
                  rows: preview
                      ? const [
                          _PreviewRow(
                            title: 'Plaster team settlement',
                            subtitle: 'Greenfield Villa · Labour payment',
                            value: '₹18,500',
                            icon: Icons.payments_rounded,
                            color: Color(0xFFEA6A75),
                          ),
                          _PreviewRow(
                            title: 'Suresh Yadav advance',
                            subtitle: 'Riverside Residency · Udhar',
                            value: '₹3,000',
                            icon: Icons.account_balance_wallet_outlined,
                            color: Color(0xFFEA6A75),
                          ),
                        ]
                      : _pendingPaymentRows(dashboard?.pendingItems),
                ),
                const SizedBox(height: 18),
                _ListSection(
                  title: 'Upcoming rental returns',
                  trailing: 'Returns',
                  onTap: () => _openModule(context, featureModules[14]),
                  rows: preview
                      ? const [
                          _PreviewRow(
                            title: 'Centering plates (120 pcs)',
                            subtitle: 'Due tomorrow · Patel Shuttering',
                            icon: Icons.assignment_return_rounded,
                            color: AppColors.orange,
                          ),
                          _PreviewRow(
                            title: 'Scaffolding frames (24 pcs)',
                            subtitle: 'Due in 3 days · Riverside Residency',
                            icon: Icons.construction_rounded,
                            color: AppColors.orange,
                          ),
                        ]
                      : _simpleRows(
                          dashboard?.upcomingReturns,
                          Icons.assignment_return_rounded,
                          AppColors.orange,
                        ),
                ),
                const SizedBox(height: 18),
                _ListSection(
                  title: 'Low inventory alerts',
                  trailing: 'Inventory',
                  onTap: () => _openModule(context, featureModules[3]),
                  rows: preview
                      ? const [
                          _PreviewRow(
                            title: 'TMT steel bars (12mm)',
                            subtitle: '18 kg remaining · Main store godown',
                            icon: Icons.warning_amber_rounded,
                            color: Color(0xFF7B61C9),
                          ),
                        ]
                      : _simpleRows(
                          dashboard?.lowStockAlerts,
                          Icons.warning_amber_rounded,
                          const Color(0xFF7B61C9),
                        ),
                ),
                const SizedBox(height: 18),
                if (!preview && dashboard == null && !app.isBusy)
                  const EmptyPanel(
                    icon: Icons.cloud_off_rounded,
                    title: 'No dashboard data yet',
                    message:
                        'Connect your BuildPro server and pull down to refresh.',
                  ),
                if (app.isBusy) ...[
                  const SizedBox(height: 10),
                  const Center(
                    child: SizedBox(
                      height: 22,
                      width: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                ],
              ]),
            ),
          ),
        ],
      ),
    );
  }

  static String _statValue(dynamic value, String? previewValue) {
    if (value != null) return '$value';
    return previewValue ?? '—';
  }

  static List<_PreviewRow> _transactionRows(
    List<Map<String, dynamic>>? items,
  ) => (items ?? [])
      .take(3)
      .map(
        (item) => _PreviewRow(
          title: item['title']?.toString() ?? 'Transaction',
          subtitle: item['subtitle']?.toString() ?? '',
          value: item['amount']?.toString(),
          icon: Icons.receipt_long_rounded,
          color: const Color(0xFF13A7A0),
        ),
      )
      .toList();

  static List<_PreviewRow> _activityRows(List<Map<String, dynamic>>? items) =>
      (items ?? [])
          .take(3)
          .map(
            (item) => _PreviewRow(
              title: item['title']?.toString() ?? 'Site update',
              subtitle: item['subtitle']?.toString() ?? '',
              icon: Icons.engineering_rounded,
              color: const Color(0xFF4677E8),
            ),
          )
          .toList();

  static List<_PreviewRow> _pendingPaymentRows(
    List<Map<String, dynamic>>? items,
  ) => (items ?? [])
      .take(3)
      .map(
        (item) => _PreviewRow(
          title: item['title']?.toString() ?? 'Pending item',
          subtitle: item['subtitle']?.toString() ?? '',
          value: item['amount']?.toString(),
          icon: Icons.notifications_active_outlined,
          color: const Color(0xFFEA6A75),
        ),
      )
      .toList();

  static List<_PreviewRow> _simpleRows(
    List<Map<String, dynamic>>? items,
    IconData icon,
    Color color,
  ) => (items ?? [])
      .take(3)
      .map(
        (item) => _PreviewRow(
          title: item['title']?.toString() ?? 'Alert',
          subtitle: item['subtitle']?.toString() ?? '',
          icon: icon,
          color: color,
        ),
      )
      .toList();
}

class _DashboardHeader extends StatelessWidget {
  const _DashboardHeader({
    required this.name,
    required this.sites,
    required this.selectedSite,
    required this.alertCount,
    required this.onNotifications,
    required this.onProfile,
  });

  final String name;
  final List<Site> sites;
  final Site? selectedSite;
  final int alertCount;
  final VoidCallback onNotifications;
  final VoidCallback onProfile;

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning,';
    if (hour < 17) return 'Good afternoon,';
    return 'Good evening,';
  }

  @override
  Widget build(BuildContext context) {
    final app = context.read<AppProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final firstName = name.trim().split(' ').first;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _greeting(),
                style: TextStyle(
                  color: Theme.of(context).hintColor,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '$firstName!',
                style: const TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 6),
              if (sites.isNotEmpty)
                Row(
                  children: [
                    const Icon(
                      Icons.location_on_rounded,
                      color: AppColors.orange,
                      size: 15,
                    ),
                    const SizedBox(width: 3),
                    Flexible(
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<Site>(
                          value: selectedSite,
                          isDense: true,
                          isExpanded: false,
                          icon: const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 18,
                          ),
                          style: TextStyle(
                            color: isDark ? Colors.white : AppColors.ink,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                          items: sites
                              .map(
                                (site) => DropdownMenuItem(
                                  value: site,
                                  child: Text(
                                    site.name,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: app.selectSite,
                        ),
                      ),
                    ),
                  ],
                )
              else
                Row(
                  children: [
                    const Icon(
                      Icons.location_on_rounded,
                      color: AppColors.orange,
                      size: 15,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      app.isPreview
                          ? 'Noida, Uttar Pradesh'
                          : 'No site selected',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
        Stack(
          children: [
            IconButton.filledTonal(
              onPressed: onNotifications,
              style: IconButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.surface,
                foregroundColor: isDark ? Colors.white : AppColors.ink,
                side: BorderSide(color: Theme.of(context).dividerColor),
              ),
              icon: const Icon(Icons.notifications_none_rounded),
              tooltip: 'Notifications',
            ),
            if (alertCount > 0)
              Positioned(
                top: 8,
                right: 8,
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: AppColors.orange,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(width: 7),
        GestureDetector(
          onTap: onProfile,
          child: CircleAvatar(
            radius: 22,
            backgroundColor: isDark ? AppColors.orange : AppColors.navy,
            child: Text(
              firstName.isEmpty ? 'B' : firstName[0].toUpperCase(),
              style: TextStyle(
                color: isDark ? AppColors.navy : Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: isDark
          ? AppColors.red.withValues(alpha: 0.16)
          : const Color(0xFFFFEBE8),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(13, 9, 6, 9),
        child: Row(
          children: [
            const Icon(Icons.error_outline, color: AppColors.red, size: 19),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  color: isDark
                      ? const Color(0xFFFFA8A0)
                      : const Color(0xFFAE3C32),
                  fontSize: 11,
                ),
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 20),
              tooltip: 'Retry',
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.site,
    required this.preview,
    required this.onTap,
  });

  final Site? site;
  final bool preview;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final siteName =
        site?.name ?? (preview ? 'Riverside Residency' : 'Your project site');
    final location = site?.location.isNotEmpty == true
        ? site!.location
        : (preview ? 'Sector 21, Noida' : 'Progress available from your server');
    final progress = site?.progress;
    return Material(
      color: AppColors.navy,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          height: 158,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: const LinearGradient(
              colors: [Color(0xFF17243A), AppColors.navy],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Stack(
            children: [
              Positioned(
                right: -3,
                bottom: -34,
                child: Icon(
                  Icons.apartment_rounded,
                  size: 170,
                  color: Colors.white.withValues(alpha: 0.07),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 17, 18, 15),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.orange.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Text(
                            'PROJECT OVERVIEW',
                            style: TextStyle(
                              color: AppColors.orange,
                              fontWeight: FontWeight.w800,
                              fontSize: 9,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ),
                        const Spacer(),
                        const Icon(
                          Icons.arrow_outward_rounded,
                          size: 18,
                          color: Colors.white70,
                        ),
                      ],
                    ),
                    const Spacer(),
                    Text(
                      siteName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          size: 13,
                          color: Colors.white60,
                        ),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            progress == null
                                ? location
                                : '$location  ·  ${(progress * 100).round()}% completed',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 11,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'View site',
                          style: TextStyle(
                            color: AppColors.orange,
                            fontWeight: FontWeight.w700,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                    if (progress != null) ...[
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 5,
                          backgroundColor: Colors.white12,
                          color: AppColors.orange,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatData {
  const _StatData(this.label, this.value, this.icon, this.color);

  final String label;
  final String value;
  final IconData icon;
  final Color color;
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.data});

  final _StatData data;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(13),
      child: Row(
        children: [
          IconTile(icon: data.icon, color: data.color, size: 38),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  data.value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  data.label,
                  maxLines: 2,
                  style: const TextStyle(
                    color: AppColors.muted,
                    height: 1.15,
                    fontSize: 10,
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

class _ModuleTile extends StatelessWidget {
  const _ModuleTile({required this.module, required this.onTap});

  final FeatureModule module;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: BorderSide(color: Theme.of(context).dividerColor.withValues(alpha: 0.7)),
    ),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconTile(icon: module.icon, color: module.color, size: 40),
            Text(
              module.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                height: 1.15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Expanded(
      child: Material(
        color: Theme.of(context).colorScheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: Theme.of(context).dividerColor),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
            child: Column(
              children: [
                Icon(
                  icon,
                  size: 19,
                  color: isDark ? AppColors.orange : AppColors.navy,
                ),
                const SizedBox(height: 5),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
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

class _PreviewRow {
  const _PreviewRow({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    this.value,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final String? value;
}

class _ListSection extends StatelessWidget {
  const _ListSection({
    required this.title,
    required this.trailing,
    required this.onTap,
    required this.rows,
  });

  final String title;
  final String trailing;
  final VoidCallback onTap;
  final List<_PreviewRow> rows;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      SectionHeading(title: title, trailing: trailing, onTap: onTap),
      const SizedBox(height: 7),
      if (rows.isEmpty)
        const EmptyPanel(
          icon: Icons.inbox_outlined,
          title: 'Nothing to show yet',
          message: 'New updates will appear here when available.',
        )
      else
        Card(
          child: Column(
            children: [
              for (var i = 0; i < rows.length; i++) ...[
                _RowItem(row: rows[i]),
                if (i != rows.length - 1) const Divider(height: 1, indent: 58),
              ],
            ],
          ),
        ),
    ],
  );
}

class _RowItem extends StatelessWidget {
  const _RowItem({required this.row});

  final _PreviewRow row;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    child: Row(
      children: [
        IconTile(icon: row.icon, color: row.color, size: 36),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                row.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (row.subtitle.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(
                  row.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10, color: AppColors.muted),
                ),
              ],
            ],
          ),
        ),
        if (row.value != null) ...[
          const SizedBox(width: 6),
          Text(
            row.value!,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
          ),
        ],
      ],
    ),
  );
}
