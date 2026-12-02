import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sensor_widgets/domain/models/detail_series.dart';
import 'package:sensor_widgets/domain/models/widget_definition.dart';
import 'package:sensor_widgets/domain/services/history_detail_queries.dart';
import 'package:sensor_widgets/presentation/controllers/widgets_controller.dart';

/// Widget and time range of one detail screen load.
class HistoryDetailRequest {
  final WidgetDefinition widget;
  final String range;

  const HistoryDetailRequest({required this.widget, required this.range});

  @override
  bool operator ==(Object other) =>
      other is HistoryDetailRequest &&
      other.range == range &&
      (identical(other.widget, widget) ||
          jsonEncode(other.widget.toJson()) == jsonEncode(widget.toJson()));

  @override
  int get hashCode => Object.hash(widget.id, range);
}

/// Series of the detail screen. Errors are part of each [DetailSeries]
/// (readable, token-free) instead of failing the whole load, so one broken
/// multi-value row does not hide the others.
final historyDetailProvider = FutureProvider.autoDispose
    .family<List<DetailSeries>, HistoryDetailRequest>((ref, request) async {
      await ref.read(widgetsControllerProvider.future);
      final controller = ref.read(widgetsControllerProvider.notifier);
      final queries = buildDetailQueries(request.widget, request.range);

      final results = await Future.wait(
        queries.map((q) => controller.fetchPreviewData(q.definition)),
      );

      return [
        for (var i = 0; i < queries.length; i++)
          DetailSeries(
            key: queries[i].key,
            label: queries[i].label,
            unit: queries[i].unit,
            decimalPlaces: queries[i].decimalPlaces,
            points: results[i].historyPoints ?? const [],
            bucketErrors: results[i].bucketErrors,
            errorMessage: results[i].errorMessage,
          ),
      ];
    });
