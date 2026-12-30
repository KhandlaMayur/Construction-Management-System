class Contractor {
  const Contractor({required this.name, this.mobile = ''});

  final String name;
  final String mobile;

  factory Contractor.fromJson(Map<String, dynamic> json) => Contractor(
    name: json['name'] as String? ?? 'Contractor',
    mobile: json['mobile'] as String? ?? '',
  );
}

class Site {
  const Site({
    required this.id,
    required this.name,
    this.location = '',
    this.status = 'In progress',
    this.budget,
    this.progress,
    this.deadline,
    this.client,
    this.latitude,
    this.longitude,
  });

  final String id;
  final String name;
  final String location;
  final String status;
  final String? budget;
  final double? progress;
  final String? deadline;
  final String? client;
  final double? latitude;
  final double? longitude;

  factory Site.fromJson(Map<String, dynamic> json) {
    final rawProgress = json['progress'];
    double? parsedProgress;
    if (rawProgress is num) {
      parsedProgress = (rawProgress > 1 ? rawProgress / 100 : rawProgress)
          .clamp(0.0, 1.0)
          .toDouble();
    } else if (rawProgress != null) {
      final numeric = double.tryParse('$rawProgress'.replaceAll('%', ''));
      if (numeric != null) {
        parsedProgress = (numeric > 1 ? numeric / 100 : numeric)
            .clamp(0.0, 1.0)
            .toDouble();
      }
    }
    return Site(
      id: '${json['id'] ?? ''}',
      name: json['name'] as String? ?? 'Unnamed site',
      location: json['location'] as String? ?? '',
      status: (json['status'] as String?)?.isNotEmpty == true
          ? json['status'] as String
          : 'In progress',
      budget: json['budget']?.toString(),
      progress: parsedProgress,
      deadline: json['deadline']?.toString(),
      client: json['client']?.toString(),
      latitude: _double(json['latitude']),
      longitude: _double(json['longitude']),
    );
  }

  static double? _double(dynamic value) =>
      value is num ? value.toDouble() : double.tryParse('$value');
}

class DashboardData {
  const DashboardData({
    this.activeSites,
    this.workers,
    this.attendance,
    this.expenses,
    this.rentals,
    this.pendingPayments,
    this.transactions = const [],
    this.activities = const [],
    this.pendingItems = const [],
    this.upcomingReturns = const [],
    this.lowStockAlerts = const [],
  });

  final int? activeSites;
  final int? workers;
  final String? attendance;
  final String? expenses;
  final int? rentals;
  final String? pendingPayments;
  final List<Map<String, dynamic>> transactions;
  final List<Map<String, dynamic>> activities;
  final List<Map<String, dynamic>> pendingItems;
  final List<Map<String, dynamic>> upcomingReturns;
  final List<Map<String, dynamic>> lowStockAlerts;

  factory DashboardData.fromJson(Map<String, dynamic> json) {
    final stats = (json['stats'] as Map<String, dynamic>?) ?? json;
    List<Map<String, dynamic>> listOfMaps(String key) =>
        ((json[key] as List<dynamic>?) ?? [])
            .whereType<Map<String, dynamic>>()
            .toList();
    return DashboardData(
      activeSites: _int(stats['activeSites']),
      workers: _int(stats['workers']),
      attendance: stats['attendance']?.toString(),
      expenses: stats['expenses']?.toString(),
      rentals: _int(stats['rentals']),
      pendingPayments: stats['pendingPayments']?.toString(),
      transactions: listOfMaps('transactions'),
      activities: listOfMaps('activities'),
      pendingItems: listOfMaps('pendingItems'),
      upcomingReturns: listOfMaps('upcomingReturns'),
      lowStockAlerts: listOfMaps('lowStockAlerts'),
    );
  }

  static int? _int(dynamic value) =>
      value is num ? value.toInt() : int.tryParse('$value');
}

class MonthlyAnalytics {
  const MonthlyAnalytics({
    required this.month,
    required this.expenses,
    required this.purchases,
    required this.present,
    required this.attendanceTotal,
  });

  final String month;
  final double expenses;
  final double purchases;
  final int present;
  final int attendanceTotal;

  double? get attendanceRate =>
      attendanceTotal == 0 ? null : present / attendanceTotal;

  String get monthLabel {
    final date = DateTime.tryParse('$month-01');
    if (date == null) return month;
    const labels = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return labels[date.month - 1];
  }

  factory MonthlyAnalytics.fromJson(Map<String, dynamic> json) =>
      MonthlyAnalytics(
        month: json['month']?.toString() ?? '',
        expenses: _number(json['expenses']),
        purchases: _number(json['purchases']),
        present: _int(json['present']),
        attendanceTotal: _int(json['attendanceTotal']),
      );

  static double _number(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse('$value') ?? 0;
  }

  static int _int(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse('$value') ?? 0;
  }
}
