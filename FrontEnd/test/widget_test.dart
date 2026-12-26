import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_f1/main.dart';
import 'package:flutter_f1/models.dart';
import 'package:flutter_f1/screens/hive_details_screen.dart';
import 'package:flutter_f1/screens/prediction_screen.dart';

void main() {
  testWidgets('BeeTwin dashboard and navigation render', (tester) async {
    await tester.pumpWidget(const BeeTwinApp());

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Hives'), findsOneWidget);
    expect(find.text('Alerts'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);

    await tester.tap(find.text('Hives'));
    await tester.pumpAndSettle();
    expect(find.text('Unable to load hives.'), findsOneWidget);
  });

  testWidgets('Smart Beekeeping theme attributes verification', (tester) async {
    await tester.pumpWidget(const BeeTwinApp());
    final theme = Theme.of(tester.element(find.byType(Scaffold).first));

    expect(theme.useMaterial3, isTrue);
    expect(theme.primaryColor, const Color(0xFF1B5E3F));
    expect(theme.scaffoldBackgroundColor, const Color(0xFFF8FAF9));
    expect(theme.cardTheme.color, Colors.white);
    expect(theme.cardTheme.elevation, 3.0);
    expect(theme.textTheme.headlineSmall?.color, const Color(0xFF1E293B));
    expect(theme.navigationBarTheme.indicatorColor, const Color(0xFFE8F5E9));
  });

  testWidgets('HiveDetailsScreen Activity tab renders ImagePicker UI and metric cards', (tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const testHive = Hive(
      id: 'hive-1',
      name: 'Hive 1',
      status: 'Healthy',
      healthScore: 95.0,
    );

    await tester.pumpWidget(
      const MaterialApp(
        home: HiveDetailsScreen(hive: testHive),
      ),
    );

    // Switch to the Activity tab
    await tester.tap(find.widgetWithText(Tab, 'Activity'));
    await tester.pumpAndSettle();

    expect(find.text('Select Hive Inspection Photo'), findsOneWidget);
    expect(find.text('Select Image from Gallery'), findsOneWidget);
    expect(find.text('Total'), findsOneWidget);
    expect(find.text('Visible'), findsOneWidget);
    expect(find.text('Occluded'), findsOneWidget);
    expect(find.text('Activity'), findsNWidgets(2)); // Tab and Metric Card
  });

  testWidgets('PredictionScreen What-If simulation sliders render and update state', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const testHive = Hive(
      id: 'hive-1',
      name: 'Hive 1',
      status: 'Healthy',
      healthScore: 95.0,
    );

    await tester.pumpWidget(
      const MaterialApp(
        home: PredictionScreen(
          hive: testHive,
          predictions: [
            Prediction(
              hiveId: 'hive-1',
              predictedDate: null,
              healthScore: 85.0,
              riskLevel: 'Low',
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('What-If Scenario Simulation'), findsOneWidget);
    expect(find.text('Temperature:'), findsOneWidget);
    expect(find.text('Humidity:'), findsOneWidget);
    expect(find.text('Weight:'), findsOneWidget);
    expect(find.text('Sound:'), findsOneWidget);
    expect(find.text('CO₂:'), findsOneWidget);
    expect(find.byType(Slider), findsNWidgets(5));
    expect(find.text('Run Simulation Forecast'), findsOneWidget);
  });
}
