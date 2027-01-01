import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nirman365/app.dart';
import 'package:nirman365/models/dashboard_data.dart';
import 'package:nirman365/models/feature_module.dart';
import 'package:nirman365/models/rental_models.dart';
import 'package:nirman365/providers/app_provider.dart';
import 'package:nirman365/screens/module_screen.dart';
import 'package:nirman365/services/api_client.dart';
import 'package:nirman365/services/material_estimator.dart';
import 'package:provider/provider.dart';

void main() {
  test('all requested construction modules are registered', () {
    expect(featureModules, hasLength(15));
    expect(featureModules.map((module) => module.title).toSet(), hasLength(15));
    for (final module in featureModules) {
      expect(module.fieldSpecs, isNotEmpty);
    }
  });

  test('monthly analytics parses API values and handles no attendance', () {
    final month = MonthlyAnalytics.fromJson({
      'month': '2026-03',
      'expenses': '1200.50',
      'purchases': 300,
      'present': '3',
      'attendanceTotal': 4,
    });
    final emptyMonth = MonthlyAnalytics.fromJson({'month': '2026-04'});

    expect(month.expenses, 1200.5);
    expect(month.monthLabel, 'Mar');
    expect(month.attendanceRate, 0.75);
    expect(emptyMonth.attendanceRate, isNull);
  });

  test('material estimator calculates concrete and brickwork quantities', () {
    final slab = MaterialEstimator.calculate(
      type: StructureType.slab,
      lengthMeters: 10,
      widthMeters: 6,
      heightMeters: 0.15,
    );
    expect(slab.volumeCubicMeters, closeTo(9.0, 0.01));
    expect(slab.cementBags, greaterThan(0));
    expect(slab.sandCubicFeet, greaterThan(0));
    expect(slab.aggregateCubicFeet, greaterThan(0));
    expect(slab.steelKg, greaterThan(0));

    final wall = MaterialEstimator.calculate(
      type: StructureType.brickWall9,
      lengthMeters: 10,
      widthMeters: 0.23,
      heightMeters: 3.0,
    );
    expect(wall.bricks, greaterThan(3000));
    expect(wall.cementBags, greaterThan(0));
  });

  test('dashboard data parses alert lists and site progress', () {
    final site = Site.fromJson({
      'id': 42,
      'name': 'Tower A',
      'location': 'Surat',
      'progress': 65,
      'budget': '₹15,00,000',
    });
    expect(site.progress, closeTo(0.65, 0.001));
    expect(site.budget, '₹15,00,000');

    final data = DashboardData.fromJson({
      'stats': {'activeSites': 2, 'workers': 40},
      'upcomingReturns': [
        {'title': 'Plates', 'subtitle': '120 pcs'},
      ],
      'lowStockAlerts': [
        {'title': 'Steel', 'subtitle': '18 kg'},
      ],
    });
    expect(data.activeSites, 2);
    expect(data.upcomingReturns, hasLength(1));
    expect(data.lowStockAlerts, hasLength(1));
  });

  testWidgets('startup offers the BuildPro get-started flow', (tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AppProvider(ApiClient(), restoreSession: false),
        child: const BuildProApp(),
      ),
    );

    expect(find.text('BuildPro'), findsOneWidget);
    expect(find.text('Get started'), findsOneWidget);
    expect(find.text('Explore the preview'), findsOneWidget);
  });

  testWidgets('preview opens the service dashboard', (tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AppProvider(ApiClient(), restoreSession: false),
        child: const BuildProApp(),
      ),
    );
    await tester.tap(find.text('Explore the preview'));
    await tester.pump();

    expect(
      find.text('Preview mode · Sample figures are not synced data.'),
      findsOneWidget,
    );
    await tester.dragUntilVisible(
      find.text('Services'),
      find.byType(Scrollable).first,
      const Offset(0, -350),
    );
    await tester.pump();
    expect(find.text('Services'), findsOneWidget);
    expect(find.text('Attendance'), findsWidgets);
  });

  test('rental calculations compute days, rent, and receipt text accurately', () {
    expect(calculateRentalDays('2027-01-01', '2027-01-03'), 2);
    expect(calculateRentalDays('2027-01-01', '2027-01-01'), 1);
    expect(
      calculateRentalDays('2027-01-05', '2027-01-01', allowFutureZero: true),
      0,
    );
    expect(calculateRentalDays('2027-01-05', '2027-01-01'), -1);
    expect(formatRupees(100), '₹100');
    expect(formatRupees(150000), '₹1,50,000');

    const receipt = RentalReceipt(
      receiptNo: 'BP-RENT-00001',
      issuedDate: '2027-01-03',
      equipmentName: 'Centering Plates',
      quantity: 1,
      supplier: 'Patel Shuttering',
      site: 'Riverside',
      dailyRate: 50,
      startDate: '2027-01-01',
      returnDate: '2027-01-03',
      totalDays: 2,
      totalRent: 100,
    );
    final text = receipt.toFormattedText(contractorName: 'Mayur');
    expect(text, contains('BP-RENT-00001'));
    expect(text, contains('Centering Plates'));
    expect(text, contains('2027-01-01'));
    expect(text, contains('2027-01-03'));
    expect(text, contains('₹100'));

    const multiReceipt = RentalReceipt(
      receiptNo: 'BP-RENT-00010',
      issuedDate: '2027-01-03',
      equipmentName: '2 Equipment Items',
      quantity: 5,
      supplier: 'Patel Shuttering',
      site: 'Riverside',
      dailyRate: 0,
      startDate: '2027-01-01',
      returnDate: '2027-01-03',
      totalDays: 2,
      totalRent: 220,
      items: [
        RentalReceiptItem(
          equipmentName: 'Centering Plates',
          quantity: 1,
          dailyRate: 50,
          totalDays: 2,
          totalRent: 100,
        ),
        RentalReceiptItem(
          equipmentName: 'Teka (Props)',
          quantity: 4,
          dailyRate: 15,
          totalDays: 2,
          totalRent: 120,
        ),
      ],
    );
    final multiText = multiReceipt.toFormattedText(contractorName: 'Mayur');
    expect(multiText, contains('ITEMS (2):'));
    expect(multiText, contains('Centering Plates'));
    expect(multiText, contains('Teka (Props)'));
    expect(multiText, contains('₹220'));
  });

  testWidgets('rent module renders equipment-wise sections and grand total', (
    tester,
  ) async {
    final app = AppProvider(ApiClient(), restoreSession: false)..openPreview();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: app,
        child: MaterialApp(home: ModuleScreen(module: featureModules[2])),
      ),
    );
    await tester.pump();

    expect(find.text('Add rental'), findsOneWidget);
    expect(find.text('Rates'), findsOneWidget);
    await tester.dragUntilVisible(
      find.text('Centering Plates'),
      find.byType(Scrollable).first,
      const Offset(0, -300),
    );
    expect(find.text('Centering Plates'), findsWidgets);
    expect(find.text('₹100'), findsWidgets);
    await tester.dragUntilVisible(
      find.text('Teka (Props)'),
      find.byType(Scrollable).first,
      const Offset(0, -300),
    );
    expect(find.text('Teka (Props)'), findsWidgets);
    await tester.dragUntilVisible(
      find.text('Whole Equipment Rent Summary'),
      find.byType(Scrollable).first,
      const Offset(0, -350),
    );
    expect(find.text('Whole Equipment Rent Summary'), findsOneWidget);
    expect(find.text('₹270'), findsOneWidget);

    // Switch back up to toggle By Person view
    await tester.dragUntilVisible(
      find.text('By Person'),
      find.byType(Scrollable).first,
      const Offset(0, 350),
    );
    await tester.tap(find.text('By Person'));
    await tester.pumpAndSettle();
    expect(find.text('Person-wise rent (Sample)'), findsOneWidget);
    expect(find.text('Patel Shuttering House'), findsOneWidget);
  });

  testWidgets('suggestions module renders interactive estimator', (
    tester,
  ) async {
    final app = AppProvider(ApiClient(), restoreSession: false)..openPreview();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: app,
        child: MaterialApp(home: ModuleScreen(module: featureModules[6])),
      ),
    );

    expect(find.text('Interactive Quantity Estimator'), findsOneWidget);
    expect(find.text('Cement (50kg)'), findsOneWidget);
    expect(find.text('Sand'), findsOneWidget);
  });

  testWidgets('register returns to login tab and wrong password shows error', (
    tester,
  ) async {
    final mockClient = MockClient((request) async {
      final body = request.body.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(request.body) as Map<String, dynamic>;
      if (request.url.path == '/api/auth/register') {
        return http.Response(
          jsonEncode({
            'token': 'unused',
            'user': {'id': 1, 'name': body['name'], 'mobile': body['mobile']},
          }),
          201,
        );
      }
      if (request.url.path == '/api/auth/login') {
        if (body['mobile'] == '9876543210' &&
            body['password'] == 'Password123') {
          return http.Response(
            jsonEncode({
              'token': 'valid-jwt-token',
              'user': {
                'id': 1,
                'name': 'Mayur Contractor',
                'mobile': '9876543210',
              },
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode({'message': 'Incorrect mobile number or password.'}),
          401,
        );
      }
      if (request.url.path == '/api/dashboard') {
        return http.Response(
          jsonEncode({
            'data': {
              'stats': {
                'activeSites': 1,
                'workers': 10,
                'attendance': '90%',
                'expenses': '₹10,000',
                'rentals': 2,
                'pendingPayments': '₹0',
              },
              'sites': [],
              'transactions': [],
              'activities': [],
              'pendingItems': [],
            },
          }),
          200,
        );
      }
      return http.Response('{}', 404);
    });

    final api = ApiClient(client: mockClient);
    final app = AppProvider(api, restoreSession: false);
    // Avoid touching platform secure storage channel inside widget test by checking auth state transitions directly.
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: app,
        child: const BuildProApp(),
      ),
    );

    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();

    // Switch to Register tab and create account.
    await tester.tap(find.text('Register'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Full name'),
      'Mayur Contractor',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Mobile number'),
      '9876543210',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'Password123',
    );
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();

    // Must redirect back to Login tab with success banner and NOT authenticate yet.
    expect(app.isAuthenticated, isFalse);
    expect(find.text('Sign in'), findsOneWidget);
    expect(
      find.text(
        'Registration successful! Please login with your mobile number and password.',
      ),
      findsOneWidget,
    );

    // Wrong password shows red error message and stays on login.
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'WrongPass',
    );
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    expect(app.isAuthenticated, isFalse);
    expect(find.text('Incorrect mobile number or password.'), findsOneWidget);
  });
}
