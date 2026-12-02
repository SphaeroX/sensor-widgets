import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sensor_widgets/app.dart';
import 'package:sensor_widgets/data/platform/widget_launch_channel.dart';
import 'package:sensor_widgets/data/repositories/widget_definition_repository.dart';
import 'package:sensor_widgets/domain/models/detail_series.dart';
import 'package:sensor_widgets/domain/models/widget_definition.dart';
import 'package:sensor_widgets/domain/models/widget_type.dart';
import 'package:sensor_widgets/presentation/controllers/history_detail_controller.dart';
import 'package:sensor_widgets/presentation/navigation/widget_launch_handler.dart';
import 'package:sensor_widgets/presentation/providers/storage_providers.dart';
import 'package:sensor_widgets/presentation/screens/detail/widget_detail_screen.dart';

class MockWidgetRepo extends Mock implements WidgetDefinitionRepository {}

class FakeLaunchSource implements WidgetLaunchSource {
  String? initial;
  final controller = StreamController<String>.broadcast();

  @override
  Future<String?> initialLink() async => initial;

  @override
  Stream<String> get links => controller.stream;

  Future<void> close() => controller.close();
}

void main() {
  const widget = WidgetDefinition(
    id: 'w1',
    type: WidgetType.historyChart,
    title: 'IAQ Index',
    connectionId: 'c',
    measurement: 'air',
    field: 'iaq',
  );

  late FakeLaunchSource source;
  late MockWidgetRepo repo;

  setUp(() {
    source = FakeLaunchSource();
    addTearDown(source.close);
    repo = MockWidgetRepo();
    when(() => repo.getWidgets()).thenAnswer((_) async => [widget]);
  });

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          widgetLaunchSourceProvider.overrideWithValue(source),
          widgetDefinitionRepositoryProvider.overrideWithValue(repo),
          historyDetailProvider.overrideWith(
            (ref, request) async => const <DetailSeries>[],
          ),
        ],
        child: const SensorWidgetsApp(
          home: Scaffold(body: Text('home', key: Key('home'))),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('cold start from a widget opens its detail screen', (
    tester,
  ) async {
    source.initial = 'influxwidget://widget/w1';
    await pump(tester);

    expect(find.byType(WidgetDetailScreen), findsOneWidget);
    expect(find.text('IAQ Index'), findsOneWidget);
  });

  testWidgets('a link while running opens the detail screen', (tester) async {
    await pump(tester);
    expect(find.byType(WidgetDetailScreen), findsNothing);

    source.controller.add('influxwidget://widget/w1?item=co2');
    await tester.pumpAndSettle();

    final screen = tester.widget<WidgetDetailScreen>(
      find.byType(WidgetDetailScreen),
    );
    expect(screen.widgetDef.id, 'w1');
    expect(screen.itemField, 'co2');
  });

  testWidgets('an unknown widget id shows a hint and stays home', (
    tester,
  ) async {
    source.initial = 'influxwidget://widget/gone';
    await pump(tester);

    expect(find.byType(WidgetDetailScreen), findsNothing);
    expect(find.byKey(const Key('home')), findsOneWidget);
    expect(
      find.text('Dieses Widget gibt es in der App nicht mehr.'),
      findsOneWidget,
    );
  });

  testWidgets('invalid links are ignored', (tester) async {
    source.initial = 'https://example.com';
    await pump(tester);

    expect(find.byType(WidgetDetailScreen), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
    verifyNever(() => repo.getWidgets());
  });

  testWidgets('without a launch link nothing happens', (tester) async {
    await pump(tester);
    expect(find.byKey(const Key('home')), findsOneWidget);
    expect(find.byType(WidgetDetailScreen), findsNothing);
    expect(find.byType(WidgetLaunchHandler), findsOneWidget);
  });
}
