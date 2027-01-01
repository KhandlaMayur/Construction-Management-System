const List<String> defaultRentEquipment = [
  'Centering Plates',
  'Teka (Props)',
  'Aadi (Beams)',
  'Lafara (Channels)',
  'Scaffolding Frames',
  'Concrete Mixer',
  'Vibrator Machine',
  'Other',
];

String localIsoDate(DateTime dt) {
  final y = dt.year.toString().padLeft(4, '0');
  final m = dt.month.toString().padLeft(2, '0');
  final d = dt.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

DateTime? parseIsoDate(String? value) {
  if (value == null || value.isEmpty) return null;
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(value);
  if (match == null) return null;
  final y = int.parse(match.group(1)!);
  final m = int.parse(match.group(2)!);
  final d = int.parse(match.group(3)!);
  return DateTime.utc(y, m, d);
}

int calculateRentalDays(
  String startDate,
  String endDate, {
  bool allowFutureZero = false,
}) {
  final start = parseIsoDate(startDate);
  final end = parseIsoDate(endDate);
  if (start == null || end == null) return 0;
  final diff = end.difference(start).inDays;
  if (diff < 0) return allowFutureZero ? 0 : -1;
  return diff == 0 ? 1 : diff;
}

double roundCurrency(num value) =>
    (value * 100).roundToDouble() / 100.0;

String formatRupees(num amount) {
  final rounded = roundCurrency(amount);
  final isWhole = (rounded - rounded.roundToDouble()).abs() < 0.001;
  final absVal = rounded.abs();
  final parts = (isWhole ? absVal.round().toString() : absVal.toStringAsFixed(2))
      .split('.');
  final intPart = parts[0];
  final formattedInt = _formatIndianInt(intPart);
  final sign = rounded < 0 ? '-' : '';
  return isWhole ? '$sign₹$formattedInt' : '$sign₹$formattedInt.${parts[1]}';
}

String _formatIndianInt(String digits) {
  if (digits.length <= 3) return digits;
  final last3 = digits.substring(digits.length - 3);
  final rest = digits.substring(0, digits.length - 3);
  final buffer = StringBuffer();
  for (var i = 0; i < rest.length; i++) {
    if (i > 0 && (rest.length - i) % 2 == 0) {
      buffer.write(',');
    }
    buffer.write(rest[i]);
  }
  return '$buffer,$last3';
}

double _toDouble(dynamic value, [double fallback = 0]) {
  if (value is num) return value.toDouble();
  if (value is String) {
    return double.tryParse(value.replaceAll(RegExp(r'[^\d.-]'), '')) ?? fallback;
  }
  return fallback;
}

int _toInt(dynamic value, [int fallback = 0]) {
  if (value is num) return value.toInt();
  if (value is String) {
    return int.tryParse(value.trim()) ?? double.tryParse(value.trim())?.toInt() ?? fallback;
  }
  return fallback;
}

class EquipmentRate {
  const EquipmentRate({
    this.id,
    required this.equipmentName,
    required this.dailyRate,
  });

  final int? id;
  final String equipmentName;
  final double dailyRate;

  factory EquipmentRate.fromJson(Map<String, dynamic> json) => EquipmentRate(
    id: json['id'] == null ? null : _toInt(json['id']),
    equipmentName: (json['equipmentName'] ?? json['equipment_name'] ?? '').toString(),
    dailyRate: _toDouble(json['dailyRate'] ?? json['daily_rate']),
  );

  Map<String, dynamic> toJson() => {
    'equipmentName': equipmentName,
    'dailyRate': dailyRate,
  };
}

class RentalReceiptItem {
  const RentalReceiptItem({
    required this.equipmentName,
    required this.quantity,
    required this.dailyRate,
    this.startDate,
    this.returnDate,
    required this.totalDays,
    required this.totalRent,
  });

  final String equipmentName;
  final int quantity;
  final double dailyRate;
  final String? startDate;
  final String? returnDate;
  final int totalDays;
  final double totalRent;

  factory RentalReceiptItem.fromJson(Map<String, dynamic> json) =>
      RentalReceiptItem(
        equipmentName: (json['equipmentName'] ?? '').toString(),
        quantity: _toInt(json['quantity'], 1),
        dailyRate: _toDouble(json['dailyRate']),
        startDate: json['startDate']?.toString(),
        returnDate: json['returnDate']?.toString(),
        totalDays: _toInt(json['totalDays'], 1),
        totalRent: _toDouble(json['totalRent']),
      );
}

class RentalReceipt {
  const RentalReceipt({
    required this.receiptNo,
    required this.issuedDate,
    required this.equipmentName,
    required this.quantity,
    required this.supplier,
    required this.site,
    required this.dailyRate,
    required this.startDate,
    required this.returnDate,
    required this.totalDays,
    required this.totalRent,
    this.notes = '',
    this.items = const [],
  });

  final String receiptNo;
  final String issuedDate;
  final String equipmentName;
  final int quantity;
  final String supplier;
  final String site;
  final double dailyRate;
  final String startDate;
  final String returnDate;
  final int totalDays;
  final double totalRent;
  final String notes;
  final List<RentalReceiptItem> items;

  factory RentalReceipt.fromJson(Map<String, dynamic> json) {
    final rawItems = (json['items'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(RentalReceiptItem.fromJson)
        .toList();
    return RentalReceipt(
      receiptNo: (json['receiptNo'] ?? '').toString(),
      issuedDate: (json['issuedDate'] ?? json['returnDate'] ?? '').toString(),
      equipmentName: (json['equipmentName'] ?? '').toString(),
      quantity: _toInt(json['quantity'], 1),
      supplier: (json['supplier'] ?? '').toString(),
      site: (json['site'] ?? '').toString(),
      dailyRate: _toDouble(json['dailyRate']),
      startDate: (json['startDate'] ?? '').toString(),
      returnDate: (json['returnDate'] ?? '').toString(),
      totalDays: _toInt(json['totalDays'], 1),
      totalRent: _toDouble(json['totalRent']),
      notes: (json['notes'] ?? '').toString(),
      items: rawItems,
    );
  }

  factory RentalReceipt.fromRecord(RentalRecord record) => RentalReceipt(
    receiptNo: record.receiptNo ?? 'BP-RENT-${record.id.toString().padLeft(5, '0')}',
    issuedDate: record.returnDate ?? localIsoDate(DateTime.now()),
    equipmentName: record.equipmentName,
    quantity: record.quantity,
    supplier: record.supplier,
    site: record.site,
    dailyRate: record.dailyRate,
    startDate: record.startDate,
    returnDate: record.returnDate ?? localIsoDate(DateTime.now()),
    totalDays: record.totalDays,
    totalRent: record.totalRent,
    notes: record.notes,
    items: [
      RentalReceiptItem(
        equipmentName: record.equipmentName,
        quantity: record.quantity,
        dailyRate: record.dailyRate,
        startDate: record.startDate,
        returnDate: record.returnDate,
        totalDays: record.totalDays,
        totalRent: record.totalRent,
      ),
    ],
  );

  factory RentalReceipt.fromRecords(List<RentalRecord> records) {
    if (records.length == 1) return RentalReceipt.fromRecord(records.first);
    final first = records.first;
    final totalRent = roundCurrency(
      records.fold<double>(0, (sum, r) => sum + r.totalRent),
    );
    final totalQty = records.fold<int>(0, (sum, r) => sum + r.quantity);
    final maxDays = records.fold<int>(
      1,
      (max, r) => r.totalDays > max ? r.totalDays : max,
    );
    final startDates = records.map((r) => r.startDate).toList()..sort();
    return RentalReceipt(
      receiptNo:
          first.receiptNo ?? 'BP-RENT-${first.id.toString().padLeft(5, '0')}',
      issuedDate: first.returnDate ?? localIsoDate(DateTime.now()),
      equipmentName: '${records.length} Equipment Items',
      quantity: totalQty,
      supplier: first.supplier,
      site: first.site,
      dailyRate: 0,
      startDate: startDates.first,
      returnDate: first.returnDate ?? localIsoDate(DateTime.now()),
      totalDays: maxDays,
      totalRent: totalRent,
      notes: first.notes,
      items: records
          .map(
            (r) => RentalReceiptItem(
              equipmentName: r.equipmentName,
              quantity: r.quantity,
              dailyRate: r.dailyRate,
              startDate: r.startDate,
              returnDate: r.returnDate,
              totalDays: r.totalDays,
              totalRent: r.totalRent,
            ),
          )
          .toList(),
    );
  }

  String toFormattedText({String contractorName = 'Contractor'}) {
    final lineItems = items.isNotEmpty
        ? items
        : [
            RentalReceiptItem(
              equipmentName: equipmentName,
              quantity: quantity,
              dailyRate: dailyRate,
              startDate: startDate,
              returnDate: returnDate,
              totalDays: totalDays,
              totalRent: totalRent,
            ),
          ];

    final uniqueStarts = lineItems
        .map((e) => e.startDate ?? startDate)
        .toSet();
    final sameStartDate = uniqueStarts.length <= 1;

    final lines = <String>[
      '========================================',
      'BUILDPRO — EQUIPMENT RENT RECEIPT',
      '========================================',
      'Receipt No : $receiptNo',
      'Date       : $issuedDate',
      'Contractor : $contractorName',
      if (supplier.isNotEmpty) 'Supplier   : $supplier',
      if (site.isNotEmpty) 'Site       : $site',
      if (sameStartDate) 'Start Date : $startDate',
      'Return Date: $returnDate',
      if (sameStartDate)
        'Total Days : $totalDays ${totalDays == 1 ? 'day' : 'days'}',
      '----------------------------------------',
    ];

    if (lineItems.length == 1) {
      final item = lineItems.first;
      lines.addAll([
        'Equipment  : ${item.equipmentName}',
        'Quantity   : ${item.quantity} pcs',
        'Rate / day : ${formatRupees(item.dailyRate)} per pcs',
        if (!sameStartDate && item.startDate != null)
          'Start Date : ${item.startDate}',
        'Calculation: ${item.quantity} × ${formatRupees(item.dailyRate)} × ${item.totalDays}',
      ]);
    } else {
      lines.add('ITEMS (${lineItems.length}):');
      for (final item in lineItems) {
        final daysLabel = '${item.totalDays} ${item.totalDays == 1 ? 'day' : 'days'}';
        final dateNote = (!sameStartDate && item.startDate != null)
            ? ' [From ${item.startDate}, $daysLabel]'
            : ' [$daysLabel]';
        lines.add(
          '- ${item.equipmentName}$dateNote',
        );
        lines.add(
          '  ${item.quantity} pcs × ${formatRupees(item.dailyRate)}/day × ${item.totalDays} = ${formatRupees(item.totalRent)}',
        );
      }
    }

    lines.addAll([
      '----------------------------------------',
      'TOTAL RENT : ${formatRupees(totalRent)}',
      if (notes.isNotEmpty) 'Notes      : $notes',
      '========================================',
      'Status     : RETURNED',
      '========================================',
    ]);
    return lines.join('\n');
  }
}

class RentalRecord {
  const RentalRecord({
    required this.id,
    required this.equipmentName,
    required this.quantity,
    required this.supplier,
    required this.site,
    required this.dailyRate,
    required this.startDate,
    this.returnDate,
    required this.asOfDate,
    required this.totalDays,
    required this.totalRent,
    required this.status,
    this.receiptNo,
    this.receiptItemCount = 0,
    this.notes = '',
  });

  final int id;
  final String equipmentName;
  final int quantity;
  final String supplier;
  final String site;
  final double dailyRate;
  final String startDate;
  final String? returnDate;
  final String asOfDate;
  final int totalDays;
  final double totalRent;
  final String status;
  final String? receiptNo;
  final int receiptItemCount;
  final String notes;

  bool get isReturned => status.toLowerCase() == 'returned';
  bool get isActive => !isReturned;

  factory RentalRecord.fromJson(Map<String, dynamic> json) => RentalRecord(
    id: _toInt(json['id']),
    equipmentName: (json['equipmentName'] ?? json['equipment_name'] ?? '').toString(),
    quantity: _toInt(json['quantity'], 1),
    supplier: (json['supplier'] ?? '').toString(),
    site: (json['site'] ?? '').toString(),
    dailyRate: _toDouble(json['dailyRate'] ?? json['daily_rate']),
    startDate: (json['startDate'] ?? json['start_date'] ?? '').toString(),
    returnDate: json['returnDate']?.toString() ?? json['return_date']?.toString(),
    asOfDate: (json['asOfDate'] ?? json['returnDate'] ?? localIsoDate(DateTime.now())).toString(),
    totalDays: _toInt(json['totalDays'] ?? json['total_days']),
    totalRent: _toDouble(json['totalRent'] ?? json['total_rent']),
    status: (json['status'] ?? 'active').toString().toLowerCase(),
    receiptNo: json['receiptNo']?.toString() ?? json['receipt_no']?.toString(),
    receiptItemCount: _toInt(json['receiptItemCount']),
    notes: (json['notes'] ?? '').toString(),
  );
}

class EquipmentRentGroup {
  const EquipmentRentGroup({
    required this.equipmentName,
    required this.dailyRate,
    required this.recordCount,
    required this.activeCount,
    required this.returnedCount,
    required this.totalQuantity,
    required this.activeRent,
    required this.returnedRent,
    required this.totalRent,
    required this.records,
  });

  final String equipmentName;
  final double dailyRate;
  final int recordCount;
  final int activeCount;
  final int returnedCount;
  final int totalQuantity;
  final double activeRent;
  final double returnedRent;
  final double totalRent;
  final List<RentalRecord> records;

  factory EquipmentRentGroup.fromJson(Map<String, dynamic> json) =>
      EquipmentRentGroup(
        equipmentName: (json['equipmentName'] ?? '').toString(),
        dailyRate: _toDouble(json['dailyRate']),
        recordCount: _toInt(json['recordCount']),
        activeCount: _toInt(json['activeCount']),
        returnedCount: _toInt(json['returnedCount']),
        totalQuantity: _toInt(json['totalQuantity']),
        activeRent: _toDouble(json['activeRent']),
        returnedRent: _toDouble(json['returnedRent']),
        totalRent: _toDouble(json['totalRent']),
        records: (json['records'] as List<dynamic>? ?? [])
            .whereType<Map<String, dynamic>>()
            .map(RentalRecord.fromJson)
            .toList(),
      );
}

class RentalGrandTotal {
  const RentalGrandTotal({
    this.recordCount = 0,
    this.activeCount = 0,
    this.returnedCount = 0,
    this.totalQuantity = 0,
    this.activeRent = 0,
    this.returnedRent = 0,
    this.totalRent = 0,
  });

  final int recordCount;
  final int activeCount;
  final int returnedCount;
  final int totalQuantity;
  final double activeRent;
  final double returnedRent;
  final double totalRent;

  factory RentalGrandTotal.fromJson(Map<String, dynamic> json) =>
      RentalGrandTotal(
        recordCount: _toInt(json['recordCount']),
        activeCount: _toInt(json['activeCount']),
        returnedCount: _toInt(json['returnedCount']),
        totalQuantity: _toInt(json['totalQuantity']),
        activeRent: _toDouble(json['activeRent']),
        returnedRent: _toDouble(json['returnedRent']),
        totalRent: _toDouble(json['totalRent']),
      );
}

class RentalsDashboardData {
  const RentalsDashboardData({
    required this.today,
    required this.rates,
    required this.records,
    required this.equipmentSummary,
    required this.grandTotal,
  });

  final String today;
  final List<EquipmentRate> rates;
  final List<RentalRecord> records;
  final List<EquipmentRentGroup> equipmentSummary;
  final RentalGrandTotal grandTotal;

  factory RentalsDashboardData.fromJson(Map<String, dynamic> json) =>
      RentalsDashboardData(
        today: (json['today'] ?? localIsoDate(DateTime.now())).toString(),
        rates: (json['rates'] as List<dynamic>? ?? [])
            .whereType<Map<String, dynamic>>()
            .map(EquipmentRate.fromJson)
            .toList(),
        records: (json['records'] as List<dynamic>? ?? [])
            .whereType<Map<String, dynamic>>()
            .map(RentalRecord.fromJson)
            .toList(),
        equipmentSummary: (json['equipmentSummary'] as List<dynamic>? ?? [])
            .whereType<Map<String, dynamic>>()
            .map(EquipmentRentGroup.fromJson)
            .toList(),
        grandTotal: RentalGrandTotal.fromJson(
          (json['grandTotal'] as Map<String, dynamic>?) ?? const {},
        ),
      );

  static RentalsDashboardData preview() {
    final todayDt = DateTime.now();
    final today = localIsoDate(todayDt);
    final twoDaysAgo = localIsoDate(todayDt.subtract(const Duration(days: 2)));
    final threeDaysAgo = localIsoDate(todayDt.subtract(const Duration(days: 3)));
    final oneDayAgo = localIsoDate(todayDt.subtract(const Duration(days: 1)));

    const rates = [
      EquipmentRate(id: 1, equipmentName: 'Centering Plates', dailyRate: 50),
      EquipmentRate(id: 2, equipmentName: 'Teka (Props)', dailyRate: 10),
      EquipmentRate(id: 3, equipmentName: 'Aadi (Beams)', dailyRate: 25),
      EquipmentRate(id: 4, equipmentName: 'Lafara (Channels)', dailyRate: 20),
      EquipmentRate(id: 5, equipmentName: 'Scaffolding Frames', dailyRate: 40),
      EquipmentRate(id: 6, equipmentName: 'Concrete Mixer', dailyRate: 500),
      EquipmentRate(id: 7, equipmentName: 'Vibrator Machine', dailyRate: 250),
      EquipmentRate(id: 8, equipmentName: 'Other', dailyRate: 0),
    ];

    final plateRecord = RentalRecord(
      id: 1,
      equipmentName: 'Centering Plates',
      quantity: 1,
      supplier: 'Patel Shuttering House',
      site: 'Riverside Residency',
      dailyRate: 50,
      startDate: twoDaysAgo,
      returnDate: today,
      asOfDate: today,
      totalDays: 2,
      totalRent: 100,
      status: 'returned',
      receiptNo: 'BP-RENT-00001',
    );
    final tekaRecord = RentalRecord(
      id: 2,
      equipmentName: 'Teka (Props)',
      quantity: 4,
      supplier: 'Sharma Rentals',
      site: 'Riverside Residency',
      dailyRate: 10,
      startDate: threeDaysAgo,
      asOfDate: today,
      totalDays: 3,
      totalRent: 120,
      status: 'active',
    );
    final aadiRecord = RentalRecord(
      id: 3,
      equipmentName: 'Aadi (Beams)',
      quantity: 2,
      supplier: 'Patel Shuttering House',
      site: 'Greenfield Villa',
      dailyRate: 25,
      startDate: oneDayAgo,
      asOfDate: today,
      totalDays: 1,
      totalRent: 50,
      status: 'active',
    );

    return RentalsDashboardData(
      today: today,
      rates: rates,
      records: [plateRecord, tekaRecord, aadiRecord],
      equipmentSummary: [
        EquipmentRentGroup(
          equipmentName: 'Centering Plates',
          dailyRate: 50,
          recordCount: 1,
          activeCount: 0,
          returnedCount: 1,
          totalQuantity: 1,
          activeRent: 0,
          returnedRent: 100,
          totalRent: 100,
          records: [plateRecord],
        ),
        EquipmentRentGroup(
          equipmentName: 'Teka (Props)',
          dailyRate: 10,
          recordCount: 1,
          activeCount: 1,
          returnedCount: 0,
          totalQuantity: 4,
          activeRent: 120,
          returnedRent: 0,
          totalRent: 120,
          records: [tekaRecord],
        ),
        EquipmentRentGroup(
          equipmentName: 'Aadi (Beams)',
          dailyRate: 25,
          recordCount: 1,
          activeCount: 1,
          returnedCount: 0,
          totalQuantity: 2,
          activeRent: 50,
          returnedRent: 0,
          totalRent: 50,
          records: [aadiRecord],
        ),
      ],
      grandTotal: const RentalGrandTotal(
        recordCount: 3,
        activeCount: 2,
        returnedCount: 1,
        totalQuantity: 7,
        activeRent: 170,
        returnedRent: 100,
        totalRent: 270,
      ),
    );
  }
}
