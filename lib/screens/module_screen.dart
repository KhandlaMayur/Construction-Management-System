import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/feature_module.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/buildpro_widgets.dart';
import '../widgets/module_special_panels.dart';
import 'rent_screen.dart';

class ModuleScreen extends StatefulWidget {
  const ModuleScreen({super.key, required this.module});

  final FeatureModule module;

  @override
  State<ModuleScreen> createState() => _ModuleScreenState();
}

class _ModuleScreenState extends State<ModuleScreen> {
  bool _loading = false;
  Map<String, dynamic>? _moduleData;
  String _search = '';
  String _selectedFilter = 'All';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (widget.module.slug == 'rent') return;
    final app = context.read<AppProvider>();
    if (!app.isAuthenticated) return;
    setState(() => _loading = true);
    final data = await app.loadModule(widget.module.slug);
    if (!mounted) return;
    setState(() {
      _moduleData = data;
      _loading = false;
    });
  }

  List<Map<String, dynamic>> _rawRecords(AppProvider app) {
    if (app.isAuthenticated) {
      final responseData = _moduleData?['data'];
      final list = responseData is Map<String, dynamic>
          ? responseData['records']
          : _moduleData?['records'];
      if (list is List) {
        return list.whereType<Map<String, dynamic>>().toList();
      }
      return const [];
    }
    return widget.module.previewRecords;
  }

  List<Map<String, dynamic>> _filteredRecords(AppProvider app) {
    final all = _rawRecords(app);
    return all.where((record) {
      if (_selectedFilter != 'All') {
        final status = (record['status'] ?? record['Attendance status'] ??
                record['Payment status'] ?? record['Stock status'] ??
                record['Return status'] ?? record['Status'] ?? '')
            .toString()
            .toLowerCase();
        if (status != _selectedFilter.toLowerCase()) return false;
      }
      if (_search.trim().isNotEmpty) {
        final q = _search.trim().toLowerCase();
        final blob = record.values.join(' ').toLowerCase();
        return blob.contains(q);
      }
      return true;
    }).toList();
  }

  Future<void> _openForm({Map<String, dynamic>? existing}) async {
    final app = context.read<AppProvider>();
    if (app.isPreview) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Sign in to save records. Preview changes are not stored.',
          ),
        ),
      );
      return;
    }

    final specs = widget.module.fieldSpecs;
    final formKey = GlobalKey<FormState>();
    final controllers = <String, TextEditingController>{};
    final dropdownValues = <String, String>{};
    final today = DateTime.now().toIso8601String().split('T').first;

    for (final spec in specs) {
      final existingValue = existing?[spec.label]?.toString();
      if (spec.kind == FieldKind.dropdown) {
        dropdownValues[spec.label] =
            existingValue != null && spec.options.contains(existingValue)
            ? existingValue
            : spec.options.first;
      } else {
        controllers[spec.label] = TextEditingController(
          text: existingValue ??
              (spec.kind == FieldKind.date ? today : ''),
        );
      }
    }

    var saving = false;
    final isEditing = existing != null && existing['id'] != null;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            15,
            20,
            MediaQuery.of(context).viewInsets.bottom + 18,
          ),
          child: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Theme.of(context).dividerColor,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    isEditing
                        ? 'Update ${widget.module.title}'
                        : widget.module.primaryAction,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Saved securely to your BuildPro MySQL server.',
                    style: TextStyle(color: AppColors.muted, fontSize: 12),
                  ),
                  const SizedBox(height: 16),
                  for (final spec in specs) ...[
                    if (spec.kind == FieldKind.dropdown)
                      DropdownButtonFormField<String>(
                        initialValue: dropdownValues[spec.label],
                        isExpanded: true,
                        decoration: InputDecoration(labelText: spec.label),
                        items: spec.options
                            .map(
                              (opt) => DropdownMenuItem(
                                value: opt,
                                child: Text(opt),
                              ),
                            )
                            .toList(),
                        onChanged: (value) {
                          if (value != null) {
                            setSheetState(
                              () => dropdownValues[spec.label] = value,
                            );
                          }
                        },
                      )
                    else if (spec.kind == FieldKind.date)
                      TextFormField(
                        controller: controllers[spec.label],
                        readOnly: true,
                        decoration: InputDecoration(
                          labelText: spec.label,
                          suffixIcon: const Icon(Icons.calendar_today_rounded, size: 18),
                        ),
                        onTap: () async {
                          final initial = DateTime.tryParse(
                                controllers[spec.label]!.text,
                              ) ??
                              DateTime.now();
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: initial,
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035),
                          );
                          if (picked != null) {
                            controllers[spec.label]!.text = picked
                                .toIso8601String()
                                .split('T')
                                .first;
                          }
                        },
                        validator: spec.required
                            ? (value) => (value == null || value.trim().isEmpty)
                                  ? 'Select ${spec.label}'
                                  : null
                            : null,
                      )
                    else
                      TextFormField(
                        controller: controllers[spec.label],
                        keyboardType: _keyboardType(spec),
                        maxLines: spec.kind == FieldKind.multiline ? 3 : 1,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(
                          labelText: spec.required
                              ? spec.label
                              : '${spec.label} (optional)',
                          hintText: spec.hint,
                        ),
                        validator: spec.required
                            ? (value) => (value == null || value.trim().isEmpty)
                                  ? 'Enter ${spec.label}'
                                  : null
                            : null,
                      ),
                    const SizedBox(height: 12),
                  ],
                  if (app.error != null) ...[
                    Text(
                      app.error!,
                      style: const TextStyle(color: AppColors.red, fontSize: 12),
                    ),
                    const SizedBox(height: 10),
                  ],
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton(
                      onPressed: saving
                          ? null
                          : () async {
                              if (!formKey.currentState!.validate()) return;
                              setSheetState(() => saving = true);
                              final payload = <String, dynamic>{
                                for (final entry in controllers.entries)
                                  entry.key: entry.value.text.trim(),
                                for (final entry in dropdownValues.entries)
                                  entry.key: entry.value,
                              };
                              final success = isEditing
                                  ? await app.updateModuleRecord(
                                      widget.module.slug,
                                      existing['id'],
                                      payload,
                                    )
                                  : await app.createModuleRecord(
                                      widget.module.slug,
                                      payload,
                                    );
                              if (!context.mounted) return;
                              if (success) {
                                Navigator.of(sheetContext).pop(true);
                              } else {
                                setSheetState(() => saving = false);
                              }
                            },
                      style: FilledButton.styleFrom(
                        backgroundColor: isDark
                            ? AppColors.orange
                            : AppColors.navy,
                        foregroundColor: isDark ? AppColors.navy : Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: saving
                          ? SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: isDark ? AppColors.navy : Colors.white,
                              ),
                            )
                          : Text(isEditing ? 'Save changes' : 'Save to server'),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    for (final controller in controllers.values) {
      controller.dispose();
    }
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isEditing ? 'Record updated.' : 'Record saved to your server.',
          ),
        ),
      );
      await _load();
      if (mounted) {
        final app = context.read<AppProvider>();
        await app.loadDashboard();
        await app.loadAnalytics();
      }
    }
  }

  Future<void> _deleteRecord(Map<String, dynamic> record) async {
    final app = context.read<AppProvider>();
    if (!app.isAuthenticated || record['id'] == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete record?'),
        content: Text(
          'Remove "${record['title'] ?? widget.module.title}" permanently from your server?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final ok = await app.deleteModuleRecord(widget.module.slug, record['id']);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok ? 'Record deleted.' : app.error ?? 'Delete failed.'),
      ),
    );
    if (ok) {
      await _load();
      if (mounted) {
        await app.loadDashboard();
        await app.loadAnalytics();
      }
    }
  }

  void _showRecordDetails(Map<String, dynamic> record) {
    final app = context.read<AppProvider>();
    final skipKeys = {'id', 'createdAt', 'title', 'subtitle'};
    final entries = record.entries
        .where((e) => !skipKeys.contains(e.key) && e.value != null && '${e.value}'.isNotEmpty)
        .toList();

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 4, 22, 28),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  IconTile(
                    icon: widget.module.icon,
                    color: widget.module.color,
                    size: 42,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      record['title']?.toString() ?? widget.module.title,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              for (final entry in entries)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 125,
                        child: Text(
                          entry.key,
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          '${entry.value}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              if (app.isAuthenticated && record['id'] != null) ...[
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          _openForm(existing: record);
                        },
                        icon: const Icon(Icons.edit_outlined, size: 17),
                        label: const Text('Edit'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          _deleteRecord(record);
                        },
                        icon: const Icon(Icons.delete_outline, size: 17),
                        label: const Text('Delete'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.red,
                          side: const BorderSide(color: Color(0x44D94F45)),
                        ),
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

  TextInputType _keyboardType(ModuleField spec) {
    switch (spec.kind) {
      case FieldKind.phone:
        return TextInputType.phone;
      case FieldKind.number:
        return const TextInputType.numberWithOptions(decimal: true);
      case FieldKind.date:
        return TextInputType.datetime;
      case FieldKind.multiline:
        return TextInputType.multiline;
      case FieldKind.text:
      case FieldKind.dropdown:
        return TextInputType.text;
    }
  }

  void _showSecondaryAction() {
    if (widget.module.title == 'Estimates & Billing') {
      final app = context.read<AppProvider>();
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) =>
            DocumentGeneratorSheet(contractorName: app.contractorName),
      );
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 4, 22, 30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.module.secondaryAction,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 14),
            for (final record in widget.module.records)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: IconTile(
                  icon: widget.module.icon,
                  color: widget.module.color,
                  size: 38,
                ),
                title: Text(record, style: const TextStyle(fontSize: 13)),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final module = widget.module;
    if (module.slug == 'rent') {
      return RentScreen(module: module);
    }
    final app = context.watch<AppProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final allRecords = _rawRecords(app);
    final records = _filteredRecords(app);

    return Scaffold(
      appBar: AppBar(title: Text(module.title)),
      body: RefreshIndicator(
        onRefresh: _load,
        color: AppColors.orange,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
          children: [
            Container(
              padding: const EdgeInsets.all(19),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    module.color,
                    module.color.withValues(alpha: 0.82),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(module.icon, size: 32, color: Colors.white),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${allRecords.length} ${allRecords.length == 1 ? 'record' : 'records'}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    module.subtitle,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.85),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    module.intro,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      height: 1.32,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            if (app.isPreview) ...[
              const SizedBox(height: 13),
              const PreviewBanner(
                text: 'Preview mode · Sample records are for display only.',
              ),
            ],
            const SizedBox(height: 15),
            if (module.title == 'Map') ...[
              SiteMapPanel(sites: app.sites, hasKey: app.api.hasTomTomKey),
              const SizedBox(height: 15),
            ],
            if (module.title == 'Suggestions') ...[
              MaterialEstimatorPanel(onSaved: _load),
              const SizedBox(height: 15),
            ],
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 50,
                    child: FilledButton.icon(
                      onPressed: () => _openForm(),
                      icon: const Icon(Icons.add_rounded, size: 19),
                      label: Text(
                        module.primaryAction,
                        overflow: TextOverflow.ellipsis,
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: isDark
                            ? AppColors.orange
                            : AppColors.navy,
                        foregroundColor: isDark ? AppColors.navy : Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  height: 50,
                  child: OutlinedButton.icon(
                    onPressed: _showSecondaryAction,
                    icon: const Icon(Icons.list_alt_rounded, size: 18),
                    label: Text(
                      module.title == 'Estimates & Billing' ? 'TXT' : 'More',
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: isDark ? Colors.white : AppColors.navy,
                      side: BorderSide(color: Theme.of(context).dividerColor),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            if (allRecords.isNotEmpty) ...[
              TextField(
                decoration: const InputDecoration(
                  hintText: 'Search records...',
                  prefixIcon: Icon(Icons.search_rounded, size: 20),
                ),
                onChanged: (value) => setState(() => _search = value),
              ),
              if (module.filterOptions.length > 1) ...[
                const SizedBox(height: 10),
                SizedBox(
                  height: 36,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: module.filterOptions.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 7),
                    itemBuilder: (context, index) {
                      final option = module.filterOptions[index];
                      final selected = option == _selectedFilter;
                      return ChoiceChip(
                        label: Text(
                          option,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: selected
                                ? (isDark ? AppColors.navy : Colors.white)
                                : null,
                          ),
                        ),
                        selected: selected,
                        selectedColor: isDark
                            ? AppColors.orange
                            : AppColors.navy,
                        onSelected: (_) =>
                            setState(() => _selectedFilter = option),
                      );
                    },
                  ),
                ),
              ],
              const SizedBox(height: 16),
            ],
            SectionHeading(
              title: app.isPreview ? 'Sample records' : 'Saved records',
              trailing: app.isPreview ? 'Preview' : null,
            ),
            const SizedBox(height: 10),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(28),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (records.isNotEmpty)
              for (final record in records)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _RecordCard(
                    record: record,
                    module: module,
                    onTap: () => _showRecordDetails(record),
                  ),
                )
            else if (app.isAuthenticated)
              const EmptyPanel(
                icon: Icons.inbox_outlined,
                title: 'No matching records',
                message: 'Add a new record or clear your search filter.',
              )
            else
              for (final item in module.records)
                Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: _CapabilityCard(label: item, module: module),
                ),
            if (app.error != null && !app.isPreview) ...[
              const SizedBox(height: 12),
              Text(
                app.error!,
                style: const TextStyle(color: AppColors.red, fontSize: 12),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CapabilityCard extends StatelessWidget {
  const _CapabilityCard({required this.label, required this.module});

  final String label;
  final FeatureModule module;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      child: Row(
        children: [
          IconTile(icon: module.icon, color: module.color, size: 38),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          const Icon(
            Icons.arrow_forward_ios_rounded,
            size: 14,
            color: AppColors.muted,
          ),
        ],
      ),
    ),
  );
}

class _RecordCard extends StatelessWidget {
  const _RecordCard({
    required this.record,
    required this.module,
    required this.onTap,
  });

  final Map<String, dynamic> record;
  final FeatureModule module;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final status =
        record['status']?.toString() ??
        record['Attendance status']?.toString() ??
        record['Payment status']?.toString() ??
        record['Stock status']?.toString() ??
        record['Return status']?.toString() ??
        record['Status']?.toString();
    final subtitle =
        record['subtitle']?.toString() ??
        record['Site']?.toString() ??
        record['Supplier']?.toString() ??
        record['date']?.toString() ??
        '';

    return Card(
      child: ListTile(
        onTap: onTap,
        leading: IconTile(icon: module.icon, color: module.color, size: 40),
        title: Text(
          record['title']?.toString() ??
              record['name']?.toString() ??
              module.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Row(
            children: [
              if (subtitle.isNotEmpty)
                Flexible(
                  child: Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.muted,
                    ),
                  ),
                ),
              if (status != null && status.isNotEmpty) ...[
                if (subtitle.isNotEmpty) const SizedBox(width: 6),
                StatusChip(label: status),
              ],
            ],
          ),
        ),
        trailing: record['amount'] == null
            ? const Icon(Icons.chevron_right_rounded, size: 18)
            : Text(
                record['amount'].toString(),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                ),
              ),
      ),
    );
  }
}
