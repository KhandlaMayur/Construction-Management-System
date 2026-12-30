import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/dashboard_data.dart';
import '../models/feature_module.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/buildpro_widgets.dart';
import 'module_screen.dart';

class SitesScreen extends StatelessWidget {
  const SitesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sites = app.sites;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
      children: [
        const _PageIntro(
          eyebrow: 'PROJECT CONTROL',
          title: 'Your sites',
          subtitle: 'Keep every project, budget and site detail in one place.',
        ),
        const SizedBox(height: 18),
        if (app.isPreview) ...[
          const PreviewBanner(text: 'Preview mode · Sample sites only.'),
          const SizedBox(height: 13),
        ],
        if (sites.isEmpty)
          const EmptyPanel(
            icon: Icons.domain_add_rounded,
            title: 'No project sites yet',
            message:
                'Create your first project to organize workers, materials and costs.',
          )
        else
          for (final site in sites)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _SiteCard(
                site: site,
                selected: app.selectedSite?.id == site.id,
                onTap: () {
                  app.selectSite(site);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('${site.name} set as active site.'),
                      duration: const Duration(seconds: 2),
                    ),
                  );
                },
              ),
            ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ModuleScreen(module: featureModules[10]),
                  ),
                ),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Manage sites'),
                style: FilledButton.styleFrom(
                  backgroundColor: isDark ? AppColors.orange : AppColors.navy,
                  foregroundColor: isDark ? AppColors.navy : Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ModuleScreen(module: featureModules[7]),
                ),
              ),
              icon: const Icon(Icons.map_rounded, size: 19),
              label: const Text('Map'),
              style: OutlinedButton.styleFrom(
                foregroundColor: isDark ? Colors.white : AppColors.navy,
                side: BorderSide(color: Theme.of(context).dividerColor),
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 15,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  String _range = 'Monthly';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<AppProvider>().loadAnalytics();
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final months = app.analytics;
    final count = _range == 'Weekly'
        ? 3
        : _range == 'Monthly'
        ? 6
        : 12;
    final visibleMonths = months.length > count
        ? months.sublist(months.length - count)
        : months;

    return RefreshIndicator(
      onRefresh: app.loadAnalytics,
      color: AppColors.orange,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        children: [
          const _PageIntro(
            eyebrow: 'BUSINESS INSIGHTS',
            title: 'Reports',
            subtitle: 'Track performance across your projects and teams.',
          ),
          const SizedBox(height: 16),
          Row(
            children: ['Weekly', 'Monthly', 'Yearly'].map((range) {
              final selected = _range == range;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(
                    range,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: selected
                          ? (isDark ? AppColors.navy : Colors.white)
                          : null,
                    ),
                  ),
                  selected: selected,
                  selectedColor: isDark ? AppColors.orange : AppColors.navy,
                  onSelected: (_) => setState(() => _range = range),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          if (app.isPreview) ...[
            const PreviewBanner(text: 'Preview mode · Sample information only.'),
            const SizedBox(height: 13),
          ],
          if (app.isLoadingAnalytics)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (!app.isPreview && app.error != null)
            _AnalyticsError(message: app.error!, onRetry: app.loadAnalytics)
          else if (visibleMonths.isEmpty)
            EmptyPanel(
              icon: Icons.insights_rounded,
              title: app.isPreview
                  ? 'Live reports need an account'
                  : 'No reports yet',
              message: app.isPreview
                  ? 'Sign in to view analytics from your saved project records.'
                  : 'Add attendance, purchase or expense records to see monthly trends.',
            )
          else ...[
            _SpendChart(months: visibleMonths),
            const SizedBox(height: 12),
            _AttendanceReport(months: visibleMonths),
          ],
          const SizedBox(height: 22),
          const SectionHeading(title: 'Explore reports'),
          const SizedBox(height: 9),
          _ReportCard(
            title: 'Attendance overview',
            subtitle: 'Daily workforce and attendance trends',
            icon: Icons.fact_check_rounded,
            color: const Color(0xFF4677E8),
            module: featureModules[0],
          ),
          const SizedBox(height: 11),
          _ReportCard(
            title: 'Expense analysis',
            subtitle: 'Site costs, categories and payment status',
            icon: Icons.account_balance_wallet_rounded,
            color: AppColors.orange,
            module: featureModules[1],
          ),
          const SizedBox(height: 11),
          _ReportCard(
            title: 'Rental & inventory',
            subtitle: 'Equipment usage and material movements',
            icon: Icons.inventory_2_rounded,
            color: const Color(0xFF13A7A0),
            module: featureModules[3],
          ),
          const SizedBox(height: 11),
          _ReportCard(
            title: 'Estimates & billing',
            subtitle: 'Quotations, invoices and outstanding bills',
            icon: Icons.request_quote_rounded,
            color: const Color(0xFF6754B8),
            module: featureModules[12],
          ),
        ],
      ),
    );
  }
}

class _SpendChart extends StatelessWidget {
  const _SpendChart({required this.months});

  final List<MonthlyAnalytics> months;

  @override
  Widget build(BuildContext context) {
    final maximum = months.fold<double>(0, (value, month) {
      final monthlySpend = month.expenses > month.purchases
          ? month.expenses
          : month.purchases;
      return monthlySpend > value ? monthlySpend : value;
    });
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Spend overview',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            const Text(
              'Expenses and purchases from your records',
              style: TextStyle(color: AppColors.muted, fontSize: 11),
            ),
            const SizedBox(height: 10),
            const Row(
              children: [
                _ChartLegend(color: AppColors.orange, label: 'Expenses'),
                SizedBox(width: 14),
                _ChartLegend(color: Color(0xFF4677E8), label: 'Purchases'),
              ],
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 112,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final month in months)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                _SpendBar(
                                  value: month.expenses,
                                  maximum: maximum,
                                  color: AppColors.orange,
                                ),
                                const SizedBox(width: 2),
                                _SpendBar(
                                  value: month.purchases,
                                  maximum: maximum,
                                  color: const Color(0xFF4677E8),
                                ),
                              ],
                            ),
                            const SizedBox(height: 7),
                            Text(
                              month.monthLabel,
                              style: const TextStyle(
                                color: AppColors.muted,
                                fontSize: 9,
                              ),
                            ),
                          ],
                        ),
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
}

class _SpendBar extends StatelessWidget {
  const _SpendBar({
    required this.value,
    required this.maximum,
    required this.color,
  });

  final double value;
  final double maximum;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 7,
    height: maximum == 0 ? 4 : (value / maximum * 82).clamp(4, 82).toDouble(),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(5),
    ),
  );
}

class _ChartLegend extends StatelessWidget {
  const _ChartLegend({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 5),
      Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 10)),
    ],
  );
}

class _AttendanceReport extends StatelessWidget {
  const _AttendanceReport({required this.months});

  final List<MonthlyAnalytics> months;

  @override
  Widget build(BuildContext context) {
    final recordedMonths = months
        .where((month) => month.attendanceRate != null)
        .toList()
        .reversed
        .take(4);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Attendance by month',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 14),
            for (final month in recordedMonths) ...[
              Row(
                children: [
                  SizedBox(
                    width: 40,
                    child: Text(
                      month.monthLabel,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 11,
                      ),
                    ),
                  ),
                  Expanded(
                    child: LinearProgressIndicator(
                      value: month.attendanceRate,
                      minHeight: 7,
                      borderRadius: BorderRadius.circular(5),
                      color: AppColors.green,
                      backgroundColor: Theme.of(context).dividerColor,
                    ),
                  ),
                  SizedBox(
                    width: 45,
                    child: Text(
                      '${(month.attendanceRate! * 100).round()}%',
                      textAlign: TextAlign.end,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 11),
            ],
            if (!months.any((month) => month.attendanceRate != null))
              const Text(
                'Attendance records will appear here.',
                style: TextStyle(color: AppColors.muted, fontSize: 12),
              ),
          ],
        ),
      ),
    );
  }
}

class _AnalyticsError extends StatelessWidget {
  const _AnalyticsError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      leading: const Icon(Icons.error_outline_rounded, color: AppColors.red),
      title: const Text('Could not load reports'),
      subtitle: Text(message),
      trailing: IconButton(
        onPressed: onRetry,
        icon: const Icon(Icons.refresh_rounded),
        tooltip: 'Retry',
      ),
    ),
  );
}

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  String _filter = 'All';

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final rawAlerts = app.isPreview
        ? <(String, String, String, FeatureModule)>[
            (
              'Rental return due tomorrow',
              'Centering plates (120 pcs) · Patel Shuttering',
              'Rentals',
              featureModules[14],
            ),
            (
              'Low inventory alert',
              'TMT steel (12mm) is below the reorder level',
              'Inventory',
              featureModules[3],
            ),
            (
              'Payment reminder',
              'Labour wages pending for Greenfield Villa',
              'Payments',
              featureModules[11],
            ),
          ]
        : (app.dashboard?.pendingItems ?? const <Map<String, dynamic>>[])
              .map((item) {
                final sub = item['subtitle']?.toString() ?? '';
                final lower = sub.toLowerCase();
                final category = lower.contains('rent')
                    ? 'Rentals'
                    : lower.contains('inventory')
                    ? 'Inventory'
                    : 'Payments';
                final target = category == 'Rentals'
                    ? featureModules[14]
                    : category == 'Inventory'
                    ? featureModules[3]
                    : featureModules[11];
                return (
                  item['title']?.toString() ?? 'New reminder',
                  sub,
                  category,
                  target,
                );
              })
              .toList();

    final alerts = _filter == 'All'
        ? rawAlerts
        : rawAlerts.where((a) => a.$3 == _filter).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
      children: [
        const _PageIntro(
          eyebrow: 'STAY ON TOP OF THINGS',
          title: 'Notifications',
          subtitle: 'Important reminders and activity from your sites.',
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: ['All', 'Rentals', 'Payments', 'Inventory'].map((cat) {
              final selected = _filter == cat;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(
                    cat,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: selected
                          ? (isDark ? AppColors.navy : Colors.white)
                          : null,
                    ),
                  ),
                  selected: selected,
                  selectedColor: isDark ? AppColors.orange : AppColors.navy,
                  onSelected: (_) => setState(() => _filter = cat),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 14),
        if (app.isPreview) ...[
          const PreviewBanner(text: 'Preview mode · Sample alerts only.'),
          const SizedBox(height: 12),
        ],
        if (alerts.isEmpty)
          const EmptyPanel(
            icon: Icons.notifications_none_rounded,
            title: 'You’re all caught up',
            message: 'New reminders will show here.',
          )
        else
          for (final alert in alerts)
            Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ModuleScreen(module: alert.$4),
                  ),
                ),
                leading: IconTile(
                  icon: alert.$3 == 'Rentals'
                      ? Icons.assignment_return_rounded
                      : alert.$3 == 'Inventory'
                      ? Icons.warning_amber_rounded
                      : Icons.payments_rounded,
                  color: alert.$3 == 'Inventory'
                      ? const Color(0xFF7B61C9)
                      : AppColors.orange,
                ),
                title: Text(
                  alert.$1,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(alert.$2),
                trailing: const Icon(Icons.chevron_right_rounded),
              ),
            ),
      ],
    );
  }
}

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _editName(BuildContext context, AppProvider app) async {
    final controller = TextEditingController(text: app.contractorName);
    final updated = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Update display name'),
        content: TextField(
          controller: controller,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Contractor name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (updated != null && updated.trim().isNotEmpty) {
      app.updateDisplayName(updated);
    }
  }

  void _showInfoDialog(BuildContext context, String title, String message) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message, style: const TextStyle(height: 1.45)),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
      children: [
        const _PageIntro(
          eyebrow: 'ACCOUNT & PREFERENCES',
          title: 'Profile',
          subtitle: 'Manage your contractor account and app settings.',
        ),
        const SizedBox(height: 20),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(17),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: dark ? AppColors.orange : AppColors.navy,
                  child: Text(
                    app.contractorName.isNotEmpty
                        ? app.contractorName[0].toUpperCase()
                        : 'B',
                    style: TextStyle(
                      color: dark ? AppColors.navy : Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        app.contractorName,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        app.isPreview
                            ? 'Preview account'
                            : app.contractorMobile.isNotEmpty
                            ? app.contractorMobile
                            : app.isAuthenticated
                            ? 'BuildPro contractor'
                            : 'Not signed in',
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => _editName(context, app),
                  icon: const Icon(Icons.edit_outlined, size: 19),
                  tooltip: 'Edit name',
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 15),
        Card(
          child: SwitchListTile(
            secondary: const IconTile(
              icon: Icons.dark_mode_outlined,
              color: Color(0xFF6754B8),
              size: 40,
            ),
            title: const Text(
              'Dark appearance',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
            subtitle: const Text('Choose a comfortable theme'),
            value: dark,
            activeTrackColor: AppColors.orange,
            onChanged: (value) =>
                app.setThemeMode(value ? ThemeMode.dark : ThemeMode.light),
          ),
        ),
        const SizedBox(height: 11),
        _ProfileAction(
          icon: Icons.cloud_done_outlined,
          label: 'Connection status',
          trailingText: app.api.isConfigured ? 'Configured' : 'Not set',
          onTap: () => _showInfoDialog(
            context,
            'Backend Connection',
            'API Endpoint: ${app.api.isConfigured ? 'Configured via API_BASE_URL' : 'Not configured (pass --dart-define=API_BASE_URL=...)'}\n'
            'TomTom Maps Key: ${app.api.hasTomTomKey ? 'Configured' : 'Not configured (pass --dart-define=TOMTOM_API_KEY=...)'}\n\n'
            'All production records are stored in MySQL via Node.js & Express.',
          ),
        ),
        _ProfileAction(
          icon: Icons.security_rounded,
          label: 'Security & privacy',
          onTap: () => _showInfoDialog(
            context,
            'Security & Privacy',
            'BuildPro stores your session token using platform-backed secure storage. Passwords are hashed with bcrypt on the backend server and never stored on device.',
          ),
        ),
        _ProfileAction(
          icon: Icons.help_outline_rounded,
          label: 'Help & support',
          onTap: () => _showInfoDialog(
            context,
            'Help & Support',
            'Use the 15 service modules on Home to track attendance, site expenses, rentals, inventory, purchases, estimates, DPRs, and labour payments.\n\nSwipe down on Home, Reports, or any module to refresh live server data.',
          ),
        ),
        _ProfileAction(
          icon: Icons.info_outline_rounded,
          label: 'About BuildPro',
          onTap: () => _showInfoDialog(
            context,
            'About BuildPro',
            'BuildPro — Smart Construction & Contractor Management System\nVersion 1.0.0\n\nBuilt with Flutter, Provider, Node.js, Express.js, and MySQL.',
          ),
        ),
        const SizedBox(height: 18),
        if (app.isAuthenticated)
          OutlinedButton.icon(
            onPressed: app.signOut,
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Sign out'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.red,
              padding: const EdgeInsets.symmetric(vertical: 14),
              side: const BorderSide(color: Color(0x44D94F45)),
            ),
          )
        else if (app.isPreview)
          FilledButton.icon(
            onPressed: app.begin,
            icon: const Icon(Icons.login_rounded),
            label: const Text('Sign in to sync data'),
            style: FilledButton.styleFrom(
              backgroundColor: dark ? AppColors.orange : AppColors.navy,
              foregroundColor: dark ? AppColors.navy : Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          )
        else
          OutlinedButton(
            onPressed: app.begin,
            child: const Text('Sign in to your account'),
          ),
      ],
    );
  }
}

class _PageIntro extends StatelessWidget {
  const _PageIntro({
    required this.eyebrow,
    required this.title,
    required this.subtitle,
  });

  final String eyebrow;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        eyebrow,
        style: const TextStyle(
          color: AppColors.orange,
          fontSize: 9,
          letterSpacing: 1.1,
          fontWeight: FontWeight.w800,
        ),
      ),
      const SizedBox(height: 7),
      Text(
        title,
        style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 5),
      Text(
        subtitle,
        style: const TextStyle(color: AppColors.muted, fontSize: 12),
      ),
    ],
  );
}

class _SiteCard extends StatelessWidget {
  const _SiteCard({
    required this.site,
    required this.selected,
    required this.onTap,
  });

  final Site site;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: BorderSide(
        color: selected
            ? AppColors.orange
            : Theme.of(context).dividerColor.withValues(alpha: 0.7),
        width: selected ? 1.5 : 1,
      ),
    ),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const IconTile(
                  icon: Icons.apartment_rounded,
                  color: Color(0xFF4677E8),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        site.name,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      if (site.location.isNotEmpty)
                        Text(
                          site.location,
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 11,
                          ),
                        ),
                    ],
                  ),
                ),
                StatusChip(label: site.status),
              ],
            ),
            if (site.progress != null) ...[
              const SizedBox(height: 15),
              ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: LinearProgressIndicator(
                  value: site.progress,
                  minHeight: 6,
                  backgroundColor: Theme.of(context).dividerColor,
                  color: AppColors.orange,
                ),
              ),
              const SizedBox(height: 7),
              Row(
                children: [
                  Text(
                    '${(site.progress! * 100).round()}% complete',
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  if (site.budget != null)
                    Text(
                      'Budget: ${site.budget}',
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 10,
                      ),
                    ),
                ],
              ),
            ] else if (site.budget != null || site.deadline != null) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  if (site.budget != null)
                    Text(
                      'Budget: ${site.budget}',
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 11,
                      ),
                    ),
                  const Spacer(),
                  if (site.deadline != null)
                    Text(
                      'Due: ${site.deadline}',
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 11,
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.module,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final FeatureModule module;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => ModuleScreen(module: module)),
      ),
      leading: IconTile(icon: icon, color: color),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14),
    ),
  );
}

class _ProfileAction extends StatelessWidget {
  const _ProfileAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.trailingText,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final String? trailingText;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 8),
    child: ListTile(
      leading: Icon(icon, color: AppColors.muted),
      title: Text(
        label,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
      ),
      trailing: trailingText == null
          ? const Icon(Icons.chevron_right_rounded)
          : Text(
              trailingText!,
              style: const TextStyle(
                color: AppColors.orange,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
      onTap: onTap,
    ),
  );
}
