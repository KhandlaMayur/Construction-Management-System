import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/feature_module.dart';
import '../models/rental_models.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/buildpro_widgets.dart';

class RentScreen extends StatefulWidget {
  const RentScreen({super.key, required this.module});

  final FeatureModule module;

  @override
  State<RentScreen> createState() => _RentScreenState();
}

class _RentScreenState extends State<RentScreen> {
  bool _loading = false;
  RentalsDashboardData? _data;
  String _search = '';
  String _selectedFilter = 'All';
  bool _groupByPerson = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final app = context.read<AppProvider>();
    if (!app.isAuthenticated) return;
    setState(() => _loading = true);
    final result = await app.loadRentals();
    if (!mounted) return;
    setState(() {
      _data = result;
      _loading = false;
    });
  }

  RentalsDashboardData _activeData(AppProvider app) {
    if (app.isAuthenticated) {
      return _data ??
          RentalsDashboardData(
            today: localIsoDate(DateTime.now()),
            rates: defaultRentEquipment
                .map((name) => EquipmentRate(equipmentName: name, dailyRate: 0))
                .toList(),
            records: const [],
            equipmentSummary: const [],
            grandTotal: const RentalGrandTotal(),
          );
    }
    return RentalsDashboardData.preview();
  }

  List<EquipmentRentGroup> _filteredGroups(RentalsDashboardData data) {
    final query = _search.trim().toLowerCase();
    final filtered = <EquipmentRentGroup>[];

    for (final group in data.equipmentSummary) {
      final matchingRecords = group.records.where((record) {
        if (_selectedFilter == 'Active' && !record.isActive) return false;
        if (_selectedFilter == 'Returned' && !record.isReturned) return false;
        if (query.isNotEmpty) {
          final blob = [
            record.equipmentName,
            record.supplier,
            record.site,
            record.startDate,
            record.returnDate ?? '',
            record.receiptNo ?? '',
            record.status,
            record.notes,
          ].join(' ').toLowerCase();
          return blob.contains(query);
        }
        return true;
      }).toList();

      if (matchingRecords.isEmpty) continue;

      double activeRent = 0;
      double returnedRent = 0;
      int activeCount = 0;
      int returnedCount = 0;
      int totalQty = 0;
      for (final r in matchingRecords) {
        totalQty += r.quantity;
        if (r.isReturned) {
          returnedCount += 1;
          returnedRent = roundCurrency(returnedRent + r.totalRent);
        } else {
          activeCount += 1;
          activeRent = roundCurrency(activeRent + r.totalRent);
        }
      }

      filtered.add(
        EquipmentRentGroup(
          equipmentName: group.equipmentName,
          dailyRate: group.dailyRate,
          recordCount: matchingRecords.length,
          activeCount: activeCount,
          returnedCount: returnedCount,
          totalQuantity: totalQty,
          activeRent: activeRent,
          returnedRent: returnedRent,
          totalRent: roundCurrency(activeRent + returnedRent),
          records: matchingRecords,
        ),
      );
    }

    return filtered;
  }

  RentalGrandTotal _sumGroups(List<EquipmentRentGroup> groups) {
    var recordCount = 0;
    var activeCount = 0;
    var returnedCount = 0;
    var totalQuantity = 0;
    double activeRent = 0;
    double returnedRent = 0;

    for (final group in groups) {
      recordCount += group.recordCount;
      activeCount += group.activeCount;
      returnedCount += group.returnedCount;
      totalQuantity += group.totalQuantity;
      activeRent = roundCurrency(activeRent + group.activeRent);
      returnedRent = roundCurrency(returnedRent + group.returnedRent);
    }

    return RentalGrandTotal(
      recordCount: recordCount,
      activeCount: activeCount,
      returnedCount: returnedCount,
      totalQuantity: totalQuantity,
      activeRent: activeRent,
      returnedRent: returnedRent,
      totalRent: roundCurrency(activeRent + returnedRent),
    );
  }

  void _requireAuthSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openRatesSheet() async {
    final app = context.read<AppProvider>();
    if (!app.isAuthenticated) {
      _requireAuthSnackBar(
        'Sign in to save equipment per-day rent rates to the database.',
      );
      return;
    }

    final currentRates = _activeData(app).rates;
    final updated = await showModalBottomSheet<List<EquipmentRate>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _EquipmentRatesSheet(initialRates: currentRates),
    );

    if (updated != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Equipment per-day rates saved.')),
      );
      await _load();
    }
  }

  Future<void> _openRentalForm({RentalRecord? existing}) async {
    final app = context.read<AppProvider>();
    if (!app.isAuthenticated) {
      _requireAuthSnackBar(
        'Sign in to save rental records. Preview figures are display only.',
      );
      return;
    }

    final data = _activeData(app);
    final result = await showModalBottomSheet<_RentalFormResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _RentalFormSheet(
        initialRates: data.rates,
        today: data.today,
        existing: existing,
        onRatesUpdated: _load,
      ),
    );

    if (result == null || !mounted) return;
    await _load();
    if (!mounted) return;
    await app.loadDashboard();
    if (!mounted) return;

    if (result.receipt != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Rental returned and receipt generated.'),
        ),
      );
      await _showReceiptSheet(result.receipt!);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            existing != null
                ? 'Rental record updated.'
                : result.savedCount > 1
                    ? '${result.savedCount} rental records saved to your server.'
                    : 'Rental record saved to your server.',
          ),
        ),
      );
    }
  }

  Future<void> _openReturnSheet(
    RentalRecord record, {
    bool preselectAllForPerson = false,
  }) async {
    final app = context.read<AppProvider>();
    if (!app.isAuthenticated) {
      _requireAuthSnackBar(
        'Sign in to return rentals and generate receipts.',
      );
      return;
    }

    final data = _activeData(app);
    final today = data.today;
    final initialReturn =
        calculateRentalDays(record.startDate, today) >= 0
            ? today
            : record.startDate;

    final personKey = record.supplier.trim().toLowerCase();
    final activeForPerson = personKey.isEmpty
        ? <RentalRecord>[record]
        : data.records
            .where(
              (r) =>
                  r.isActive && r.supplier.trim().toLowerCase() == personKey,
            )
            .toList();
    if (!activeForPerson.any((r) => r.id == record.id)) {
      activeForPerson.insert(0, record);
    }

    final receipt = await showModalBottomSheet<RentalReceipt>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _ReturnRentalSheet(
        primaryRecord: record,
        candidateRecords: activeForPerson,
        preselectAll: preselectAllForPerson,
        initialReturnDate: initialReturn,
      ),
    );

    if (receipt == null || !mounted) return;
    await _load();
    if (!mounted) return;
    await app.loadDashboard();
    if (!mounted) return;
    final itemCount = receipt.items.length;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          itemCount > 1
              ? '$itemCount items returned together under 1 receipt (${receipt.receiptNo}).'
              : 'Return saved and receipt generated.',
        ),
      ),
    );
    await _showReceiptSheet(receipt);
  }

  Future<void> _openReceiptForRecord(RentalRecord record) async {
    final app = context.read<AppProvider>();
    final receiptNo = record.receiptNo;
    if (receiptNo != null &&
        receiptNo.isNotEmpty &&
        record.receiptItemCount > 1 &&
        app.isAuthenticated) {
      final fetched = await app.loadRentalReceipt(receiptNo);
      if (!mounted) return;
      if (fetched != null) {
        await _showReceiptSheet(fetched);
        return;
      }
    }

    if (receiptNo != null && receiptNo.isNotEmpty) {
      final data = _activeData(app);
      final sameReceipt = data.records
          .where((r) => r.receiptNo == receiptNo)
          .toList();
      if (sameReceipt.length > 1) {
        await _showReceiptSheet(RentalReceipt.fromRecords(sameReceipt));
        return;
      }
    }

    await _showReceiptSheet(RentalReceipt.fromRecord(record));
  }

  List<_PersonRentGroup> _personGroups(RentalsDashboardData data) {
    final query = _search.trim().toLowerCase();
    final map = <String, List<RentalRecord>>{};
    final displayNames = <String, String>{};

    for (final record in data.records) {
      if (_selectedFilter == 'Active' && !record.isActive) continue;
      if (_selectedFilter == 'Returned' && !record.isReturned) continue;
      if (query.isNotEmpty) {
        final blob = [
          record.equipmentName,
          record.supplier,
          record.site,
          record.startDate,
          record.returnDate ?? '',
          record.receiptNo ?? '',
          record.status,
          record.notes,
        ].join(' ').toLowerCase();
        if (!blob.contains(query)) continue;
      }
      final trimmed = record.supplier.trim();
      final key = trimmed.isEmpty ? '__unnamed__' : trimmed.toLowerCase();
      displayNames.putIfAbsent(
        key,
        () => trimmed.isEmpty ? 'Unspecified person' : trimmed,
      );
      map.putIfAbsent(key, () => []).add(record);
    }

    final result = <_PersonRentGroup>[];
    for (final entry in map.entries) {
      final list = entry.value;
      double activeRent = 0;
      double returnedRent = 0;
      var activeCount = 0;
      var returnedCount = 0;
      var totalQty = 0;
      for (final r in list) {
        totalQty += r.quantity;
        if (r.isReturned) {
          returnedCount += 1;
          returnedRent = roundCurrency(returnedRent + r.totalRent);
        } else {
          activeCount += 1;
          activeRent = roundCurrency(activeRent + r.totalRent);
        }
      }
      result.add(
        _PersonRentGroup(
          personName: displayNames[entry.key]!,
          isNamed: entry.key != '__unnamed__',
          activeCount: activeCount,
          returnedCount: returnedCount,
          totalQuantity: totalQty,
          activeRent: activeRent,
          returnedRent: returnedRent,
          totalRent: roundCurrency(activeRent + returnedRent),
          records: list,
        ),
      );
    }

    result.sort((a, b) {
      if (a.isNamed != b.isNamed) return a.isNamed ? -1 : 1;
      if (b.activeCount != a.activeCount) {
        return b.activeCount.compareTo(a.activeCount);
      }
      return a.personName.toLowerCase().compareTo(b.personName.toLowerCase());
    });
    return result;
  }

  Future<void> _showReceiptSheet(RentalReceipt receipt) async {
    final app = context.read<AppProvider>();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _ReceiptSheet(
        receipt: receipt,
        contractorName: app.contractorName,
      ),
    );
  }

  Future<void> _deleteRecord(RentalRecord record) async {
    final app = context.read<AppProvider>();
    if (!app.isAuthenticated) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete rental record?'),
        content: Text(
          'Remove "${record.equipmentName} (${record.quantity} pcs)" permanently from your server?',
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
    final ok = await app.deleteRental(record.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok ? 'Rental deleted.' : app.error ?? 'Delete failed.'),
      ),
    );
    if (ok) {
      await _load();
      if (mounted) await app.loadDashboard();
    }
  }

  void _showDetails(RentalRecord record) {
    final app = context.read<AppProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final daysLabel = '${record.totalDays} ${record.totalDays == 1 ? 'day' : 'days'}';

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
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          record.equipmentName,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        StatusChip(
                          label: record.isReturned ? 'Returned' : 'Active',
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _DetailRow('Quantity', '${record.quantity} pcs'),
              _DetailRow('Per-day rent', '${formatRupees(record.dailyRate)} / pcs / day'),
              if (record.supplier.isNotEmpty)
                _DetailRow('Supplier', record.supplier),
              if (record.site.isNotEmpty) _DetailRow('Site', record.site),
              _DetailRow('Starting date', record.startDate),
              _DetailRow(
                record.isReturned ? 'Return date' : 'Calculated up to',
                record.isReturned
                    ? (record.returnDate ?? record.asOfDate)
                    : '${record.asOfDate} (Today)',
              ),
              _DetailRow('Total days', daysLabel),
              _DetailRow(
                'Calculation',
                '${record.quantity} × ${formatRupees(record.dailyRate)} × ${record.totalDays}',
              ),
              _DetailRow(
                'Total rent',
                formatRupees(record.totalRent),
                highlight: true,
              ),
              if (record.receiptNo != null && record.receiptNo!.isNotEmpty)
                _DetailRow('Receipt No', record.receiptNo!),
              if (record.notes.isNotEmpty) _DetailRow('Notes', record.notes),
              const SizedBox(height: 14),
              if (record.isActive && app.isAuthenticated)
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: FilledButton.icon(
                    onPressed: () {
                      Navigator.pop(sheetContext);
                      _openReturnSheet(record);
                    },
                    icon: const Icon(Icons.assignment_return_rounded, size: 18),
                    label: const Text('Return & Generate Receipt'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.green,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                    ),
                  ),
                )
              else if (record.isReturned)
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: FilledButton.icon(
                    onPressed: () {
                      Navigator.pop(sheetContext);
                      _openReceiptForRecord(record);
                    },
                    icon: const Icon(Icons.receipt_long_rounded, size: 18),
                    label: Text(
                      record.receiptItemCount > 1
                          ? 'View Combined Receipt (${record.receiptItemCount} items)'
                          : 'View Receipt',
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: isDark ? AppColors.orange : AppColors.navy,
                      foregroundColor: isDark ? AppColors.navy : Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                    ),
                  ),
                ),
              if (app.isAuthenticated) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          _openRentalForm(existing: record);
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

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    final module = widget.module;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final data = _activeData(app);
    final groups = _filteredGroups(data);
    final grandTotal = _sumGroups(groups);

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
                          '${data.grandTotal.recordCount} ${data.grandTotal.recordCount == 1 ? 'record' : 'records'}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    module.subtitle,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.86),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Set per-day equipment rent, calculate active & return rent automatically, and generate receipts.',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      height: 1.32,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _HeroChip(
                        label: '${data.grandTotal.activeCount} Active',
                      ),
                      _HeroChip(
                        label: '${data.grandTotal.returnedCount} Returned',
                      ),
                      _HeroChip(
                        label:
                            'Total: ${formatRupees(data.grandTotal.totalRent)}',
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (app.isPreview) ...[
              const SizedBox(height: 13),
              const PreviewBanner(
                text: 'Preview mode · Sample rent data for display only.',
              ),
            ],
            const SizedBox(height: 15),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 50,
                    child: FilledButton.icon(
                      onPressed: () => _openRentalForm(),
                      icon: const Icon(Icons.add_rounded, size: 19),
                      label: const Text(
                        'Add rental',
                        overflow: TextOverflow.ellipsis,
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor:
                            isDark ? AppColors.orange : AppColors.navy,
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
                    onPressed: _openRatesSheet,
                    icon: const Icon(Icons.tune_rounded, size: 18),
                    label: const Text('Rates'),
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
            const SizedBox(height: 18),
            if (data.records.isNotEmpty) ...[
              TextField(
                decoration: const InputDecoration(
                  hintText: 'Search equipment, supplier, site...',
                  prefixIcon: Icon(Icons.search_rounded, size: 20),
                ),
                onChanged: (value) => setState(() => _search = value),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: 3,
                  separatorBuilder: (_, _) => const SizedBox(width: 7),
                  itemBuilder: (context, index) {
                    const options = ['All', 'Active', 'Returned'];
                    final option = options[index];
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
                      selectedColor: isDark ? AppColors.orange : AppColors.navy,
                      onSelected: (_) =>
                          setState(() => _selectedFilter = option),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _ViewSwitchButton(
                      label: 'By Equipment',
                      icon: Icons.construction_rounded,
                      selected: !_groupByPerson,
                      onTap: () => setState(() => _groupByPerson = false),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ViewSwitchButton(
                      label: 'By Person',
                      icon: Icons.person_outline_rounded,
                      selected: _groupByPerson,
                      onTap: () => setState(() => _groupByPerson = true),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
            ],
            SectionHeading(
              title: _groupByPerson
                  ? (app.isPreview
                      ? 'Person-wise rent (Sample)'
                      : 'Person-wise rent')
                  : (app.isPreview
                      ? 'Equipment-wise rent (Sample)'
                      : 'Equipment-wise rent'),
              trailing: _groupByPerson
                  ? '${_personGroups(data).length} ${_personGroups(data).length == 1 ? 'person' : 'people'}'
                  : '${groups.length} ${groups.length == 1 ? 'section' : 'sections'}',
            ),
            const SizedBox(height: 10),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(28),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (groups.isEmpty)
              const EmptyPanel(
                icon: Icons.construction_rounded,
                title: 'No matching rentals',
                message:
                    'Tap "Add rental" to set per-day equipment rent and save your first rental.',
              )
            else if (_groupByPerson) ...[
              for (final person in _personGroups(data)) ...[
                _PersonSectionCard(
                  group: person,
                  isAuthenticated: app.isAuthenticated,
                  onTapRecord: _showDetails,
                  onReturnRecord: (record) => _openReturnSheet(record),
                  onReturnAll: (firstActive) => _openReturnSheet(
                    firstActive,
                    preselectAllForPerson: true,
                  ),
                  onReceiptRecord: _openReceiptForRecord,
                ),
                const SizedBox(height: 14),
              ],
              _GrandTotalCard(
                groups: groups,
                grandTotal: grandTotal,
              ),
            ] else ...[
              for (final group in groups) ...[
                _EquipmentSectionCard(
                  group: group,
                  isAuthenticated: app.isAuthenticated,
                  onTapRecord: _showDetails,
                  onReturnRecord: (record) => _openReturnSheet(record),
                  onReceiptRecord: _openReceiptForRecord,
                ),
                const SizedBox(height: 14),
              ],
              _GrandTotalCard(
                groups: groups,
                grandTotal: grandTotal,
              ),
            ],
            if (app.error != null && app.isAuthenticated) ...[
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

class _HeroChip extends StatelessWidget {
  const _HeroChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.2),
      borderRadius: BorderRadius.circular(18),
    ),
    child: Text(
      label,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 11,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

class _EquipmentSectionCard extends StatelessWidget {
  const _EquipmentSectionCard({
    required this.group,
    required this.isAuthenticated,
    required this.onTapRecord,
    required this.onReturnRecord,
    required this.onReceiptRecord,
  });

  final EquipmentRentGroup group;
  final bool isAuthenticated;
  final ValueChanged<RentalRecord> onTapRecord;
  final ValueChanged<RentalRecord> onReturnRecord;
  final ValueChanged<RentalRecord> onReceiptRecord;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.orange.withValues(alpha: 0.14)
                  : const Color(0xFFFFF4EA),
              border: Border(
                bottom: BorderSide(color: Theme.of(context).dividerColor),
              ),
            ),
            child: Row(
              children: [
                const IconTile(
                  icon: Icons.construction_rounded,
                  color: AppColors.orange,
                  size: 38,
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        group.equipmentName,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${formatRupees(group.dailyRate)}/day · ${group.totalQuantity} pcs · ${group.activeCount} active · ${group.returnedCount} returned',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.muted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      formatRupees(group.totalRent),
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                        color: AppColors.orange,
                      ),
                    ),
                    const Text(
                      'Equipment total',
                      style: TextStyle(
                        fontSize: 10,
                        color: AppColors.muted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          for (var i = 0; i < group.records.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                indent: 15,
                endIndent: 15,
                color: Theme.of(context).dividerColor,
              ),
            _RentalRecordRow(
              record: group.records[i],
              isAuthenticated: isAuthenticated,
              onTap: () => onTapRecord(group.records[i]),
              onReturn: () => onReturnRecord(group.records[i]),
              onReceipt: () => onReceiptRecord(group.records[i]),
            ),
          ],
        ],
      ),
    );
  }
}

class _RentalRecordRow extends StatelessWidget {
  const _RentalRecordRow({
    required this.record,
    required this.isAuthenticated,
    required this.onTap,
    required this.onReturn,
    required this.onReceipt,
  });

  final RentalRecord record;
  final bool isAuthenticated;
  final VoidCallback onTap;
  final VoidCallback onReturn;
  final VoidCallback onReceipt;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final title = [
      if (record.supplier.isNotEmpty) record.supplier,
      if (record.site.isNotEmpty) record.site,
    ].join(' · ');
    final displayTitle = title.isNotEmpty ? title : '${record.quantity} pcs rental';
    final dateText = record.isReturned
        ? '${record.startDate} → ${record.returnDate ?? record.asOfDate}'
        : 'Start: ${record.startDate} → Today';
    final dayLabel = '${record.totalDays} ${record.totalDays == 1 ? 'day' : 'days'}';

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(15, 13, 15, 13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    displayTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                StatusChip(label: record.isReturned ? 'Returned' : 'Active'),
              ],
            ),
            const SizedBox(height: 5),
            Text(
              '$dateText · $dayLabel',
              style: const TextStyle(
                color: AppColors.muted,
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${record.quantity} pcs × ${formatRupees(record.dailyRate)}/day × ${record.totalDays} = ${formatRupees(record.totalRent)}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white : AppColors.ink,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (record.isActive && isAuthenticated)
                  SizedBox(
                    height: 34,
                    child: FilledButton.icon(
                      onPressed: onReturn,
                      icon: const Icon(Icons.assignment_return_rounded, size: 15),
                      label: const Text(
                        'Return',
                        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.green,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 11),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  )
                else if (record.isReturned)
                  SizedBox(
                    height: 34,
                    child: OutlinedButton.icon(
                      onPressed: onReceipt,
                      icon: const Icon(Icons.receipt_long_rounded, size: 15),
                      label: Text(
                        record.receiptItemCount > 1
                            ? 'Receipt (${record.receiptItemCount})'
                            : 'Receipt',
                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: isDark ? AppColors.orange : AppColors.navy,
                        side: BorderSide(color: Theme.of(context).dividerColor),
                        padding: const EdgeInsets.symmetric(horizontal: 11),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _GrandTotalCard extends StatelessWidget {
  const _GrandTotalCard({
    required this.groups,
    required this.grandTotal,
  });

  final List<EquipmentRentGroup> groups;
  final RentalGrandTotal grandTotal;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.navy,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: AppColors.orange.withValues(alpha: 0.35),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.calculate_rounded, color: AppColors.orange, size: 22),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Whole Equipment Rent Summary',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (final group in groups)
            Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${group.equipmentName} (${group.totalQuantity} pcs)',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.82),
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                  Text(
                    formatRupees(group.totalRent),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Divider(
              color: Colors.white.withValues(alpha: 0.18),
              height: 1,
            ),
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Active rent (${grandTotal.activeCount})',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.72),
                    fontSize: 12,
                  ),
                ),
              ),
              Text(
                formatRupees(grandTotal.activeRent),
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.9),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Returned rent (${grandTotal.returnedCount})',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.72),
                    fontSize: 12,
                  ),
                ),
              ),
              Text(
                formatRupees(grandTotal.returnedRent),
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.9),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.orange.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Total Equipment Rent',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text(
                  formatRupees(grandTotal.totalRent),
                  style: const TextStyle(
                    color: AppColors.orange,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RentalFormResult {
  const _RentalFormResult({this.receipt, this.savedCount = 1});

  final RentalReceipt? receipt;
  final int savedCount;
}

class _RentalLineDraft {
  _RentalLineDraft({
    required this.equipmentName,
    required String initialQty,
  }) : qtyController = TextEditingController(text: initialQty);

  String equipmentName;
  final TextEditingController qtyController;

  int get qty => int.tryParse(qtyController.text.trim()) ?? 0;

  void dispose() {
    qtyController.dispose();
  }
}

class _RentalFormSheet extends StatefulWidget {
  const _RentalFormSheet({
    required this.initialRates,
    required this.today,
    this.existing,
    this.onRatesUpdated,
  });

  final List<EquipmentRate> initialRates;
  final String today;
  final RentalRecord? existing;
  final Future<void> Function()? onRatesUpdated;

  @override
  State<_RentalFormSheet> createState() => _RentalFormSheetState();
}

class _RentalFormSheetState extends State<_RentalFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late List<EquipmentRate> _rates;
  final Map<String, TextEditingController> _rateControllers = {};
  final _customEquipmentController = TextEditingController();

  late List<_RentalLineDraft> _items;
  late TextEditingController _supplierController;
  late TextEditingController _siteController;
  late TextEditingController _startDateController;
  late TextEditingController _returnDateController;
  late TextEditingController _notesController;

  String _status = 'active';
  bool _showAllRates = false;
  bool _savingRates = false;
  bool _saving = false;
  String? _localError;

  @override
  void initState() {
    super.initState();
    _rates = _normalizeRates(widget.initialRates, widget.existing?.equipmentName);
    for (final rate in _rates) {
      _rateControllers[rate.equipmentName] = TextEditingController(
        text: _numText(rate.dailyRate),
      );
    }

    final existing = widget.existing;
    _items = [
      _RentalLineDraft(
        equipmentName: existing?.equipmentName ?? _rates.first.equipmentName,
        initialQty: existing != null ? '${existing.quantity}' : '1',
      ),
    ];

    _supplierController = TextEditingController(text: existing?.supplier ?? '');
    _siteController = TextEditingController(text: existing?.site ?? '');
    _startDateController = TextEditingController(
      text: existing?.startDate ?? widget.today,
    );
    _returnDateController = TextEditingController(
      text: existing?.returnDate ?? widget.today,
    );
    _notesController = TextEditingController(text: existing?.notes ?? '');
    _status = existing?.isReturned == true ? 'returned' : 'active';
  }

  List<EquipmentRate> _normalizeRates(
    List<EquipmentRate> initial,
    String? includeName,
  ) {
    final map = <String, EquipmentRate>{};
    for (final name in defaultRentEquipment) {
      map[name.toLowerCase()] = EquipmentRate(equipmentName: name, dailyRate: 0);
    }
    for (final rate in initial) {
      if (rate.equipmentName.trim().isEmpty) continue;
      map[rate.equipmentName.toLowerCase()] = rate;
    }
    if (includeName != null &&
        includeName.trim().isNotEmpty &&
        !map.containsKey(includeName.toLowerCase())) {
      map[includeName.toLowerCase()] =
          EquipmentRate(equipmentName: includeName, dailyRate: 0);
    }
    return map.values.toList();
  }

  String _numText(double value) {
    if (value == 0) return '';
    return value == value.roundToDouble()
        ? value.round().toString()
        : value.toStringAsFixed(2);
  }

  double _rateFor(String equipmentName) {
    final found = _rates.firstWhere(
      (r) => r.equipmentName.toLowerCase() == equipmentName.toLowerCase(),
      orElse: () => EquipmentRate(equipmentName: equipmentName, dailyRate: 0),
    );
    return found.dailyRate;
  }

  @override
  void dispose() {
    for (final c in _rateControllers.values) {
      c.dispose();
    }
    for (final item in _items) {
      item.dispose();
    }
    _customEquipmentController.dispose();
    _supplierController.dispose();
    _siteController.dispose();
    _startDateController.dispose();
    _returnDateController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  String get _liveEndDate =>
      _status == 'returned' ? _returnDateController.text.trim() : widget.today;

  int get _liveDays => calculateRentalDays(
    _startDateController.text.trim(),
    _liveEndDate,
    allowFutureZero: _status == 'active',
  );

  double _lineTotal(_RentalLineDraft item) {
    if (_liveDays < 0 || item.qty <= 0) return 0;
    return roundCurrency(item.qty * _rateFor(item.equipmentName) * _liveDays);
  }

  double get _liveGrandTotal => roundCurrency(
    _items.fold<double>(0, (sum, item) => sum + _lineTotal(item)),
  );

  bool get _hasZeroRateItem =>
      _items.any((item) => _rateFor(item.equipmentName) <= 0);

  void _addEquipmentRow() {
    final usedNames = _items.map((e) => e.equipmentName.toLowerCase()).toSet();
    final nextEquipment = _rates
        .map((r) => r.equipmentName)
        .firstWhere(
          (name) => !usedNames.contains(name.toLowerCase()),
          orElse: () => _rates.first.equipmentName,
        );
    setState(() {
      _items.add(
        _RentalLineDraft(equipmentName: nextEquipment, initialQty: '1'),
      );
    });
  }

  void _removeEquipmentRow(int index) {
    if (_items.length <= 1) return;
    setState(() {
      final removed = _items.removeAt(index);
      removed.dispose();
    });
  }

  Future<void> _pickDate(TextEditingController controller, {DateTime? first}) async {
    final initial = DateTime.tryParse(controller.text.trim()) ?? DateTime.now();
    final minDate = first ?? DateTime(2020);
    final safeInitial = initial.isBefore(minDate) ? minDate : initial;
    final picked = await showDatePicker(
      context: context,
      initialDate: safeInitial,
      firstDate: minDate,
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      setState(() {
        controller.text = localIsoDate(picked);
        _localError = null;
      });
    }
  }

  void _addCustomEquipment() {
    final name = _customEquipmentController.text.trim();
    if (name.isEmpty) return;
    final exists = _rates.any(
      (r) => r.equipmentName.toLowerCase() == name.toLowerCase(),
    );
    if (!exists) {
      setState(() {
        _rates = [
          ..._rates,
          EquipmentRate(equipmentName: name, dailyRate: 0),
        ];
        _rateControllers[name] = TextEditingController();
        _customEquipmentController.clear();
      });
    } else {
      _customEquipmentController.clear();
    }
  }

  Future<void> _saveAllRates() async {
    final app = context.read<AppProvider>();
    setState(() {
      _savingRates = true;
      _localError = null;
    });

    final payload = <EquipmentRate>[];
    for (final rate in _rates) {
      final raw = _rateControllers[rate.equipmentName]?.text.trim() ?? '';
      final parsed = raw.isEmpty ? 0.0 : double.tryParse(raw);
      if (parsed == null || parsed < 0) {
        setState(() {
          _savingRates = false;
          _localError = 'Enter a valid per-day rent for ${rate.equipmentName}.';
        });
        return;
      }
      payload.add(
        EquipmentRate(
          id: rate.id,
          equipmentName: rate.equipmentName,
          dailyRate: roundCurrency(parsed),
        ),
      );
    }

    final saved = await app.saveEquipmentRates(payload);
    if (!mounted) return;
    if (saved == null) {
      setState(() {
        _savingRates = false;
        _localError = app.error ?? 'Could not save equipment rates.';
      });
      return;
    }

    setState(() {
      _rates = _normalizeRates(saved, _items.first.equipmentName);
      for (final rate in _rates) {
        _rateControllers[rate.equipmentName] ??= TextEditingController();
        _rateControllers[rate.equipmentName]!.text = _numText(rate.dailyRate);
      }
      _savingRates = false;
      _showAllRates = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('All equipment per-day rates saved to DB.')),
    );
    await widget.onRatesUpdated?.call();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_status == 'returned' && _liveDays < 0) {
      setState(() => _localError = 'Return date cannot be before starting date.');
      return;
    }

    final app = context.read<AppProvider>();
    setState(() {
      _saving = true;
      _localError = null;
    });

    final isEditing = widget.existing != null;
    final Map<String, dynamic>? response;

    if (isEditing) {
      final item = _items.first;
      response = await app.updateRental(widget.existing!.id, {
        'equipmentName': item.equipmentName,
        'quantity': item.qty,
        'supplier': _supplierController.text.trim(),
        'site': _siteController.text.trim(),
        'startDate': _startDateController.text.trim(),
        if (_status == 'returned')
          'returnDate': _returnDateController.text.trim(),
        'status': _status,
        'notes': _notesController.text.trim(),
      });
    } else {
      response = await app.createRentalsBatch({
        'items': _items
            .map(
              (item) => {
                'equipmentName': item.equipmentName,
                'quantity': item.qty,
              },
            )
            .toList(),
        'supplier': _supplierController.text.trim(),
        'site': _siteController.text.trim(),
        'startDate': _startDateController.text.trim(),
        if (_status == 'returned')
          'returnDate': _returnDateController.text.trim(),
        'status': _status,
        'notes': _notesController.text.trim(),
      });
    }

    if (!mounted) return;
    if (response == null) {
      setState(() {
        _saving = false;
        _localError = app.error ?? 'Could not save rental record.';
      });
      return;
    }

    RentalReceipt? receipt;
    final receiptJson = response['receipt'];
    if (receiptJson is Map<String, dynamic>) {
      receipt = RentalReceipt.fromJson(receiptJson);
    }

    Navigator.of(context).pop(
      _RentalFormResult(receipt: receipt, savedCount: _items.length),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isEditing = widget.existing != null;
    final isReturn = _status == 'returned';
    final dayLabel = _liveDays < 0
        ? 'Invalid dates'
        : '$_liveDays ${_liveDays == 1 ? 'day' : 'days'}';

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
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
              const SizedBox(height: 16),
              Text(
                isEditing ? 'Update Rental' : 'Add Rental',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Rates are applied automatically from "Set all equipment rent".',
                style: TextStyle(color: AppColors.muted, fontSize: 12),
              ),
              const SizedBox(height: 16),

              // Equipment Section Header + Set All Rates Toggle
              Row(
                children: [
                  const Text(
                    'Equipment Section',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                  ),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: () =>
                        setState(() => _showAllRates = !_showAllRates),
                    icon: Icon(
                      _showAllRates
                          ? Icons.expand_less_rounded
                          : Icons.tune_rounded,
                      size: 16,
                    ),
                    label: Text(
                      _showAllRates
                          ? 'Hide rates'
                          : 'Set all equipment rent',
                      style: const TextStyle(fontSize: 12),
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.orange,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ],
              ),
              if (_showAllRates) ...[
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.navySoft : const Color(0xFFFFF8F2),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppColors.orange.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Per-day rent for each equipment (₹ / pcs / day)',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 10),
                      for (final rate in _rates)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  rate.equipmentName,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 112,
                                child: TextFormField(
                                  controller:
                                      _rateControllers[rate.equipmentName],
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  decoration: const InputDecoration(
                                    prefixText: '₹ ',
                                    hintText: '50',
                                    contentPadding: EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 10,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _customEquipmentController,
                              textCapitalization: TextCapitalization.words,
                              decoration: const InputDecoration(
                                hintText: 'Add custom equipment...',
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton(
                            onPressed: _addCustomEquipment,
                            child: const Text('Add'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        height: 42,
                        child: FilledButton.icon(
                          onPressed: _savingRates ? null : _saveAllRates,
                          icon: _savingRates
                              ? const SizedBox(
                                  width: 15,
                                  height: 15,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.save_outlined, size: 17),
                          label: const Text('Save all equipment rates'),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.orange,
                            foregroundColor: AppColors.navy,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(11),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 8),

              // Multiple Equipment Rows (no manual per-day rent input!)
              for (var i = 0; i < _items.length; i++) ...[
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.navySoft : Colors.white,
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: Theme.of(context).dividerColor),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!isEditing)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              Text(
                                'Equipment #${i + 1}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.muted,
                                ),
                              ),
                              const Spacer(),
                              if (_items.length > 1)
                                InkWell(
                                  onTap: () => _removeEquipmentRow(i),
                                  borderRadius: BorderRadius.circular(8),
                                  child: const Padding(
                                    padding: EdgeInsets.all(2),
                                    child: Icon(
                                      Icons.delete_outline_rounded,
                                      size: 18,
                                      color: AppColors.red,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 3,
                            child: DropdownButtonFormField<String>(
                              key: ValueKey('eq_${i}_${_items[i].equipmentName}'),
                              initialValue: _items[i].equipmentName,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Equipment',
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 12,
                                ),
                              ),
                              items: _rates
                                  .map(
                                    (rate) => DropdownMenuItem(
                                      value: rate.equipmentName,
                                      child: Text(
                                        '${rate.equipmentName} (${formatRupees(rate.dailyRate)}/day)',
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 13),
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (value) {
                                if (value == null) return;
                                setState(() {
                                  _items[i].equipmentName = value;
                                });
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 1,
                            child: TextFormField(
                              controller: _items[i].qtyController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Qty',
                                hintText: '1',
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 12,
                                ),
                              ),
                              onChanged: (_) => setState(() {}),
                              validator: (v) {
                                final n = int.tryParse(v?.trim() ?? '');
                                if (n == null || n < 1) return 'Min 1';
                                return null;
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              _rateFor(_items[i].equipmentName) > 0
                                  ? 'Saved rate: ${formatRupees(_rateFor(_items[i].equipmentName))}/day'
                                  : 'Rate: ₹0/day · tap "Set all equipment rent"',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: _rateFor(_items[i].equipmentName) > 0
                                    ? AppColors.muted
                                    : AppColors.orange,
                              ),
                            ),
                          ),
                          Text(
                            formatRupees(_lineTotal(_items[i])),
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.orange,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
              if (!isEditing)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: SizedBox(
                    width: double.infinity,
                    height: 42,
                    child: OutlinedButton.icon(
                      onPressed: _addEquipmentRow,
                      icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                      label: const Text(
                        'Add another equipment',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.orange,
                        side: BorderSide(
                          color: AppColors.orange.withValues(alpha: 0.55),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ),
              if (_hasZeroRateItem && !_showAllRates)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    'Tip: One or more selected items have ₹0/day rate. Open "Set all equipment rent" above to set their rent.',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.orange,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),

              TextFormField(
                controller: _supplierController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Person / Supplier (optional)',
                  hintText: 'e.g. Patel Shuttering House',
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _siteController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Site (optional)',
                  hintText: 'e.g. Riverside Residency',
                ),
              ),
              const SizedBox(height: 12),

              // Starting date ONLY (Return date removed!)
              TextFormField(
                controller: _startDateController,
                readOnly: true,
                decoration: const InputDecoration(
                  labelText: 'Starting date',
                  suffixIcon: Icon(Icons.calendar_today_rounded, size: 18),
                ),
                onTap: () => _pickDate(_startDateController),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Select starting date' : null,
              ),
              const SizedBox(height: 14),

              const Text(
                'Status & Rent Calculation',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _StatusActionButton(
                      label: 'Active',
                      icon: Icons.play_circle_outline_rounded,
                      selected: !isReturn,
                      selectedColor: const Color(0xFF4677E8),
                      onTap: () => setState(() {
                        _status = 'active';
                        _localError = null;
                      }),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatusActionButton(
                      label: 'Return',
                      icon: Icons.assignment_return_rounded,
                      selected: isReturn,
                      selectedColor: AppColors.green,
                      onTap: () => setState(() {
                        _status = 'returned';
                        if (_returnDateController.text.trim().isEmpty) {
                          _returnDateController.text = widget.today;
                        }
                        _localError = null;
                      }),
                    ),
                  ),
                ],
              ),
              if (isReturn) ...[
                const SizedBox(height: 8),
                InkWell(
                  onTap: () => _pickDate(
                    _returnDateController,
                    first: DateTime.tryParse(_startDateController.text.trim()),
                  ),
                  borderRadius: BorderRadius.circular(10),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 6,
                      horizontal: 4,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.event_available_rounded,
                          size: 16,
                          color: AppColors.green,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Return date: ${_returnDateController.text} (Auto: today)',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const Spacer(),
                        const Text(
                          'Change',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.orange,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 10),

              // Live Calculated Rent Preview (all selected equipment lines + total)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: (isReturn ? AppColors.green : const Color(0xFF4677E8))
                      .withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: (isReturn ? AppColors.green : const Color(0xFF4677E8))
                        .withValues(alpha: 0.35),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          isReturn
                              ? Icons.receipt_long_rounded
                              : Icons.calculate_rounded,
                          size: 18,
                          color: isReturn
                              ? AppColors.green
                              : const Color(0xFF4677E8),
                        ),
                        const SizedBox(width: 7),
                        Text(
                          isReturn
                              ? 'Return Rent & Receipt Preview'
                              : 'Active Rent Calculation (from Starting Date)',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: isReturn
                                ? AppColors.green
                                : const Color(0xFF4677E8),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${_startDateController.text} → $_liveEndDate · $dayLabel',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    for (final item in _items)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${item.equipmentName}: ${item.qty} pcs × ${formatRupees(_rateFor(item.equipmentName))} × ${_liveDays < 0 ? 0 : _liveDays}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.muted,
                                ),
                              ),
                            ),
                            Text(
                              formatRupees(_lineTotal(item)),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    const Divider(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _items.length > 1
                                ? 'Total (${_items.length} equipment items)'
                                : 'Total Rent',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        Text(
                          formatRupees(_liveGrandTotal),
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: isReturn
                                ? AppColors.green
                                : (isDark ? Colors.white : AppColors.navy),
                          ),
                        ),
                      ],
                    ),
                    if (isReturn) ...[
                      const SizedBox(height: 4),
                      const Text(
                        'Saving will automatically generate a rental receipt.',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.green,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _notesController,
                maxLines: 2,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Notes (optional)',
                  hintText: 'Condition, transport, remarks...',
                ),
              ),
              if (_localError != null) ...[
                const SizedBox(height: 10),
                Text(
                  _localError!,
                  style: const TextStyle(color: AppColors.red, fontSize: 12),
                ),
              ],
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  onPressed: _saving ? null : _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: isReturn
                        ? AppColors.green
                        : (isDark ? AppColors.orange : AppColors.navy),
                    foregroundColor: isReturn
                        ? Colors.white
                        : (isDark ? AppColors.navy : Colors.white),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: _saving
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          isReturn
                              ? 'Return & Generate Receipt'
                              : (isEditing
                                  ? 'Save changes'
                                  : _items.length > 1
                                      ? 'Save ${_items.length} records'
                                      : 'Save record'),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusActionButton extends StatelessWidget {
  const _StatusActionButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.selectedColor,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final Color selectedColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: selected
          ? selectedColor.withValues(alpha: 0.14)
          : (isDark ? AppColors.navySoft : Colors.white),
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: Container(
          height: 46,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: selected ? selectedColor : Theme.of(context).dividerColor,
              width: selected ? 1.8 : 1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 18,
                color: selected ? selectedColor : AppColors.muted,
              ),
              const SizedBox(width: 7),
              Text(
                label,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13.5,
                  color: selected
                      ? selectedColor
                      : (isDark ? Colors.white70 : AppColors.ink),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EquipmentRatesSheet extends StatefulWidget {
  const _EquipmentRatesSheet({required this.initialRates});

  final List<EquipmentRate> initialRates;

  @override
  State<_EquipmentRatesSheet> createState() => _EquipmentRatesSheetState();
}

class _EquipmentRatesSheetState extends State<_EquipmentRatesSheet> {
  late List<EquipmentRate> _rates;
  final Map<String, TextEditingController> _controllers = {};
  final _customName = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final map = <String, EquipmentRate>{};
    for (final name in defaultRentEquipment) {
      map[name.toLowerCase()] = EquipmentRate(equipmentName: name, dailyRate: 0);
    }
    for (final r in widget.initialRates) {
      map[r.equipmentName.toLowerCase()] = r;
    }
    _rates = map.values.toList();
    for (final r in _rates) {
      final text = r.dailyRate == 0
          ? ''
          : (r.dailyRate == r.dailyRate.roundToDouble()
                ? r.dailyRate.round().toString()
                : r.dailyRate.toStringAsFixed(2));
      _controllers[r.equipmentName] = TextEditingController(text: text);
    }
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    _customName.dispose();
    super.dispose();
  }

  void _addCustom() {
    final name = _customName.text.trim();
    if (name.isEmpty) return;
    if (!_rates.any((r) => r.equipmentName.toLowerCase() == name.toLowerCase())) {
      setState(() {
        _rates = [..._rates, EquipmentRate(equipmentName: name, dailyRate: 0)];
        _controllers[name] = TextEditingController();
      });
    }
    _customName.clear();
  }

  Future<void> _save() async {
    final app = context.read<AppProvider>();
    setState(() {
      _saving = true;
      _error = null;
    });

    final payload = <EquipmentRate>[];
    for (final r in _rates) {
      final raw = _controllers[r.equipmentName]?.text.trim() ?? '';
      final parsed = raw.isEmpty ? 0.0 : double.tryParse(raw);
      if (parsed == null || parsed < 0) {
        setState(() {
          _saving = false;
          _error = 'Enter a valid ₹/day rate for ${r.equipmentName}.';
        });
        return;
      }
      payload.add(
        EquipmentRate(
          id: r.id,
          equipmentName: r.equipmentName,
          dailyRate: roundCurrency(parsed),
        ),
      );
    }

    final saved = await app.saveEquipmentRates(payload);
    if (!mounted) return;
    if (saved == null) {
      setState(() {
        _saving = false;
        _error = app.error ?? 'Could not save rates.';
      });
      return;
    }
    Navigator.of(context).pop(saved);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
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
            const SizedBox(height: 16),
            const Text(
              'Equipment Per-Day Rent Rates',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            const Text(
              'Set each equipment daily rent separately (e.g. Centering Plates = ₹50/day).',
              style: TextStyle(color: AppColors.muted, fontSize: 12),
            ),
            const SizedBox(height: 16),
            for (final rate in _rates)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    const IconTile(
                      icon: Icons.construction_rounded,
                      color: AppColors.orange,
                      size: 36,
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Text(
                        rate.equipmentName,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 120,
                      child: TextField(
                        controller: _controllers[rate.equipmentName],
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          prefixText: '₹ ',
                          suffixText: '/day',
                          hintText: '0',
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 10,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _customName,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      hintText: 'Add custom equipment...',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: _addCustom,
                  icon: const Icon(Icons.add_rounded, size: 17),
                  label: const Text('Add'),
                ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: const TextStyle(color: AppColors.red, fontSize: 12),
              ),
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton(
                onPressed: _saving ? null : _save,
                style: FilledButton.styleFrom(
                  backgroundColor: isDark ? AppColors.orange : AppColors.navy,
                  foregroundColor: isDark ? AppColors.navy : Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: _saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Save Rates to Database'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PersonRentGroup {
  const _PersonRentGroup({
    required this.personName,
    required this.isNamed,
    required this.activeCount,
    required this.returnedCount,
    required this.totalQuantity,
    required this.activeRent,
    required this.returnedRent,
    required this.totalRent,
    required this.records,
  });

  final String personName;
  final bool isNamed;
  final int activeCount;
  final int returnedCount;
  final int totalQuantity;
  final double activeRent;
  final double returnedRent;
  final double totalRent;
  final List<RentalRecord> records;

  List<RentalRecord> get activeRecords =>
      records.where((r) => r.isActive).toList();
}

class _ViewSwitchButton extends StatelessWidget {
  const _ViewSwitchButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeBg = isDark ? AppColors.orange : AppColors.navy;
    final activeFg = isDark ? AppColors.navy : Colors.white;
    return Material(
      color: selected
          ? activeBg
          : (isDark ? AppColors.navySoft : Colors.white),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 40,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? activeBg : Theme.of(context).dividerColor,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected ? activeFg : AppColors.muted,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: selected
                      ? activeFg
                      : (isDark ? Colors.white70 : AppColors.ink),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PersonSectionCard extends StatelessWidget {
  const _PersonSectionCard({
    required this.group,
    required this.isAuthenticated,
    required this.onTapRecord,
    required this.onReturnRecord,
    required this.onReturnAll,
    required this.onReceiptRecord,
  });

  final _PersonRentGroup group;
  final bool isAuthenticated;
  final ValueChanged<RentalRecord> onTapRecord;
  final ValueChanged<RentalRecord> onReturnRecord;
  final ValueChanged<RentalRecord> onReturnAll;
  final ValueChanged<RentalRecord> onReceiptRecord;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeItems = group.activeRecords;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFF4677E8).withValues(alpha: 0.14)
                  : const Color(0xFFF1F5FF),
              border: Border(
                bottom: BorderSide(color: Theme.of(context).dividerColor),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const IconTile(
                      icon: Icons.person_rounded,
                      color: Color(0xFF4677E8),
                      size: 38,
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            group.personName,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${group.records.length} ${group.records.length == 1 ? 'item' : 'items'} · ${group.totalQuantity} pcs · ${group.activeCount} active',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.muted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          formatRupees(group.totalRent),
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 16,
                            color: Color(0xFF4677E8),
                          ),
                        ),
                        const Text(
                          'Person total',
                          style: TextStyle(
                            fontSize: 10,
                            color: AppColors.muted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                if (activeItems.length > 1 && isAuthenticated && group.isNamed) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    height: 38,
                    child: FilledButton.icon(
                      onPressed: () => onReturnAll(activeItems.first),
                      icon: const Icon(Icons.assignment_return_rounded, size: 16),
                      label: Text(
                        'Return All ${activeItems.length} Items Together (${formatRupees(group.activeRent)}) · 1 Receipt',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.green,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(11),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          for (var i = 0; i < group.records.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                indent: 15,
                endIndent: 15,
                color: Theme.of(context).dividerColor,
              ),
            _PersonRentalRow(
              record: group.records[i],
              isAuthenticated: isAuthenticated,
              onTap: () => onTapRecord(group.records[i]),
              onReturn: () => onReturnRecord(group.records[i]),
              onReceipt: () => onReceiptRecord(group.records[i]),
            ),
          ],
        ],
      ),
    );
  }
}

class _PersonRentalRow extends StatelessWidget {
  const _PersonRentalRow({
    required this.record,
    required this.isAuthenticated,
    required this.onTap,
    required this.onReturn,
    required this.onReceipt,
  });

  final RentalRecord record;
  final bool isAuthenticated;
  final VoidCallback onTap;
  final VoidCallback onReturn;
  final VoidCallback onReceipt;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dateText = record.isReturned
        ? '${record.startDate} → ${record.returnDate ?? record.asOfDate}'
        : 'Start: ${record.startDate} → Today';
    final dayLabel =
        '${record.totalDays} ${record.totalDays == 1 ? 'day' : 'days'}';

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(15, 13, 15, 13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    record.equipmentName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                StatusChip(label: record.isReturned ? 'Returned' : 'Active'),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '$dateText · $dayLabel${record.site.isNotEmpty ? ' · ${record.site}' : ''}',
              style: const TextStyle(
                color: AppColors.muted,
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${record.quantity} pcs × ${formatRupees(record.dailyRate)}/day × ${record.totalDays} = ${formatRupees(record.totalRent)}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white : AppColors.ink,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (record.isActive && isAuthenticated)
                  SizedBox(
                    height: 34,
                    child: FilledButton.icon(
                      onPressed: onReturn,
                      icon: const Icon(Icons.assignment_return_rounded, size: 15),
                      label: const Text(
                        'Return',
                        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.green,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 11),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  )
                else if (record.isReturned)
                  SizedBox(
                    height: 34,
                    child: OutlinedButton.icon(
                      onPressed: onReceipt,
                      icon: const Icon(Icons.receipt_long_rounded, size: 15),
                      label: Text(
                        record.receiptItemCount > 1
                            ? 'Receipt (${record.receiptItemCount})'
                            : 'Receipt',
                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: isDark ? AppColors.orange : AppColors.navy,
                        side: BorderSide(color: Theme.of(context).dividerColor),
                        padding: const EdgeInsets.symmetric(horizontal: 11),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ReturnRentalSheet extends StatefulWidget {
  const _ReturnRentalSheet({
    required this.primaryRecord,
    required this.candidateRecords,
    required this.preselectAll,
    required this.initialReturnDate,
  });

  final RentalRecord primaryRecord;
  final List<RentalRecord> candidateRecords;
  final bool preselectAll;
  final String initialReturnDate;

  @override
  State<_ReturnRentalSheet> createState() => _ReturnRentalSheetState();
}

class _ReturnRentalSheetState extends State<_ReturnRentalSheet> {
  late final TextEditingController _returnDateController;
  late final TextEditingController _notesController;
  late final Set<int> _selectedIds;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _returnDateController =
        TextEditingController(text: widget.initialReturnDate);
    _notesController = TextEditingController(text: widget.primaryRecord.notes);
    _selectedIds = widget.preselectAll
        ? widget.candidateRecords.map((r) => r.id).toSet()
        : {widget.primaryRecord.id};
  }

  @override
  void dispose() {
    _returnDateController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  List<RentalRecord> get _selectedRecords => widget.candidateRecords
      .where((r) => _selectedIds.contains(r.id))
      .toList();

  int _daysFor(RentalRecord r) => calculateRentalDays(
    r.startDate,
    _returnDateController.text.trim(),
  );

  double _rentFor(RentalRecord r) {
    final days = _daysFor(r);
    if (days < 0) return 0;
    return roundCurrency(r.quantity * r.dailyRate * days);
  }

  double get _totalRent => roundCurrency(
    _selectedRecords.fold<double>(0, (sum, r) => sum + _rentFor(r)),
  );

  bool get _hasInvalidDate => _selectedRecords.any((r) => _daysFor(r) < 0);

  DateTime get _earliestStart {
    DateTime? minDate;
    for (final r in widget.candidateRecords) {
      final dt = DateTime.tryParse(r.startDate);
      if (dt != null && (minDate == null || dt.isBefore(minDate))) {
        minDate = dt;
      }
    }
    return minDate ?? DateTime(2020);
  }

  Future<void> _pickReturnDate() async {
    final start = _earliestStart;
    final initial =
        DateTime.tryParse(_returnDateController.text.trim()) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(start) ? start : initial,
      firstDate: start,
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      setState(() {
        _returnDateController.text = localIsoDate(picked);
        _error = null;
      });
    }
  }

  Future<void> _confirmReturn() async {
    final selected = _selectedRecords;
    if (selected.isEmpty) {
      setState(() => _error = 'Select at least one equipment item to return.');
      return;
    }
    if (_hasInvalidDate) {
      final bad = selected.firstWhere((r) => _daysFor(r) < 0);
      setState(
        () => _error =
            'Return date cannot be before ${bad.startDate} (${bad.equipmentName}).',
      );
      return;
    }

    final app = context.read<AppProvider>();
    setState(() {
      _saving = true;
      _error = null;
    });

    final Map<String, dynamic>? response;
    if (selected.length == 1) {
      response = await app.returnRental(
        selected.first.id,
        returnDate: _returnDateController.text.trim(),
        notes: _notesController.text.trim(),
      );
    } else {
      response = await app.returnRentalsBatch(
        selected.map((r) => r.id).toList(),
        returnDate: _returnDateController.text.trim(),
        notes: _notesController.text.trim(),
      );
    }

    if (!mounted) return;
    if (response == null) {
      setState(() {
        _saving = false;
        _error = app.error ?? 'Could not complete return.';
      });
      return;
    }
    final receiptJson = response['receipt'];
    final receipt = receiptJson is Map<String, dynamic>
        ? RentalReceipt.fromJson(receiptJson)
        : RentalReceipt.fromRecords(selected);
    Navigator.of(context).pop(receipt);
  }

  @override
  Widget build(BuildContext context) {
    final hasMultiple = widget.candidateRecords.length > 1;
    final selected = _selectedRecords;
    final allSelected =
        _selectedIds.length == widget.candidateRecords.length;
    final personName = widget.primaryRecord.supplier.trim();

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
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
            const SizedBox(height: 16),
            Text(
              selected.length > 1
                  ? 'Return ${selected.length} Items & Generate 1 Receipt'
                  : 'Return Equipment & Generate Receipt',
              style: const TextStyle(fontSize: 18.5, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              hasMultiple && personName.isNotEmpty
                  ? '$personName has ${widget.candidateRecords.length} active items — select items returned today for a single combined receipt.'
                  : '${widget.primaryRecord.equipmentName} · ${widget.primaryRecord.quantity} pcs (${formatRupees(widget.primaryRecord.dailyRate)}/day)',
              style: const TextStyle(color: AppColors.muted, fontSize: 12),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _returnDateController,
              readOnly: true,
              decoration: const InputDecoration(
                labelText: 'Return date',
                suffixIcon: Icon(Icons.calendar_today_rounded, size: 18),
              ),
              onTap: _pickReturnDate,
            ),
            const SizedBox(height: 14),
            if (hasMultiple) ...[
              Row(
                children: [
                  Text(
                    'Select items to return (${selected.length}/${widget.candidateRecords.length})',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => setState(() {
                      if (allSelected) {
                        _selectedIds
                          ..clear()
                          ..add(widget.primaryRecord.id);
                      } else {
                        _selectedIds
                            .addAll(widget.candidateRecords.map((r) => r.id));
                      }
                      _error = null;
                    }),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.orange,
                      visualDensity: VisualDensity.compact,
                    ),
                    child: Text(allSelected ? 'Only 1 item' : 'Select all'),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              for (final item in widget.candidateRecords) ...[
                Builder(
                  builder: (context) {
                    final checked = _selectedIds.contains(item.id);
                    final days = _daysFor(item);
                    final lineRent = _rentFor(item);
                    final invalid = days < 0;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(
                          color: invalid && checked
                              ? AppColors.red
                              : checked
                                  ? AppColors.green
                                  : Theme.of(context).dividerColor,
                          width: checked ? 1.4 : 1,
                        ),
                        color: checked
                            ? AppColors.green.withValues(alpha: 0.07)
                            : null,
                      ),
                      child: CheckboxListTile(
                        value: checked,
                        activeColor: AppColors.green,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 2,
                        ),
                        controlAffinity: ListTileControlAffinity.leading,
                        onChanged: (val) => setState(() {
                          if (val == true) {
                            _selectedIds.add(item.id);
                          } else {
                            _selectedIds.remove(item.id);
                          }
                          _error = null;
                        }),
                        title: Text(
                          '${item.equipmentName} (${item.quantity} pcs)',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: Text(
                          invalid
                              ? 'Start date ${item.startDate} is after return date'
                              : 'From ${item.startDate} · $days ${days == 1 ? 'day' : 'days'} × ${formatRupees(item.dailyRate)}/day',
                          style: TextStyle(
                            fontSize: 11,
                            color: invalid ? AppColors.red : AppColors.muted,
                          ),
                        ),
                        secondary: Text(
                          formatRupees(lineRent),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: checked ? AppColors.green : AppColors.muted,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ] else
              _DetailRow('Starting date', widget.primaryRecord.startDate),
            const SizedBox(height: 8),
            TextField(
              controller: _notesController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Return notes (optional)',
                hintText: 'Condition, damage, remarks...',
              ),
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.green.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppColors.green.withValues(alpha: 0.35),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final item in selected)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${item.equipmentName}: ${item.quantity} × ${formatRupees(item.dailyRate)} × ${_daysFor(item) < 0 ? 0 : _daysFor(item)}d',
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.muted,
                              ),
                            ),
                          ),
                          Text(
                            formatRupees(_rentFor(item)),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (selected.isNotEmpty) const Divider(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          selected.length > 1
                              ? 'Single Receipt Total (${selected.length} items)'
                              : 'Total Rent',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Text(
                        formatRupees(_totalRent),
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          color: AppColors.green,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: const TextStyle(color: AppColors.red, fontSize: 12),
              ),
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton.icon(
                onPressed: _saving ? null : _confirmReturn,
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.receipt_long_rounded, size: 18),
                label: Text(
                  selected.length > 1
                      ? 'Return ${selected.length} Items & Generate 1 Receipt'
                      : 'Confirm Return & Generate Receipt',
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.green,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReceiptSheet extends StatelessWidget {
  const _ReceiptSheet({
    required this.receipt,
    required this.contractorName,
  });

  final RentalReceipt receipt;
  final String contractorName;

  Future<void> _shareReceipt(
    BuildContext context,
    String receiptText,
  ) async {
    try {
      final box = context.findRenderObject() as RenderBox?;
      final origin = box != null
          ? box.localToGlobal(Offset.zero) & box.size
          : null;
      await SharePlus.instance.share(
        ShareParams(
          text: receiptText,
          subject: 'BuildPro Rent Receipt - ${receipt.receiptNo}',
          sharePositionOrigin: origin,
        ),
      );
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not open share sheet on this device. Tap Copy Receipt instead.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final receiptText = receipt.toFormattedText(contractorName: contractorName);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 26),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const IconTile(
                  icon: Icons.receipt_long_rounded,
                  color: AppColors.green,
                  size: 42,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Rental Receipt Generated',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        receipt.receiptNo,
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const StatusChip(label: 'Returned'),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkBg : AppColors.background,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Theme.of(context).dividerColor),
              ),
              child: SelectableText(
                receiptText,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11.5,
                  height: 1.45,
                ),
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: Builder(
                builder: (buttonContext) => FilledButton.icon(
                  onPressed: () => _shareReceipt(buttonContext, receiptText),
                  icon: const Icon(Icons.share_rounded, size: 19),
                  label: const Text(
                    'Share Receipt',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.green,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                    ),
                    child: const Text('Close'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: receiptText));
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Rent receipt copied to clipboard.'),
                        ),
                      );
                    },
                    icon: const Icon(Icons.copy_rounded, size: 17),
                    label: const Text('Copy Receipt'),
                    style: FilledButton.styleFrom(
                      backgroundColor: isDark ? AppColors.orange : AppColors.navy,
                      foregroundColor: isDark ? AppColors.navy : Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow(this.label, this.value, {this.highlight = false});

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 9),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 128,
          child: Text(
            label,
            style: const TextStyle(color: AppColors.muted, fontSize: 12),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontWeight: highlight ? FontWeight.w900 : FontWeight.w700,
              fontSize: highlight ? 15 : 13,
              color: highlight ? AppColors.orange : null,
            ),
          ),
        ),
      ],
    ),
  );
}
