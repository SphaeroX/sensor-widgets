import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sensor_widgets/data/platform/widget_launch_channel.dart';
import 'package:sensor_widgets/domain/widget_launch/widget_launch_link.dart';
import 'package:sensor_widgets/l10n/generated/app_localizations.dart';
import 'package:sensor_widgets/presentation/providers/storage_providers.dart';
import 'package:sensor_widgets/presentation/screens/detail/widget_detail_screen.dart';

/// Source of widget launch links; overridden in tests.
final widgetLaunchSourceProvider = Provider<WidgetLaunchSource>(
  (ref) => WidgetLaunchChannel(),
);

/// Wraps the start screen and opens [WidgetDetailScreen] when the app is
/// started or resumed from a tap on a home screen widget.
///
/// Without a surrounding `ProviderScope` (bare widget tests of the app shell)
/// it only shows [child].
class WidgetLaunchHandler extends StatefulWidget {
  final Widget child;

  const WidgetLaunchHandler({super.key, required this.child});

  @override
  State<WidgetLaunchHandler> createState() => _WidgetLaunchHandlerState();
}

class _WidgetLaunchHandlerState extends State<WidgetLaunchHandler> {
  StreamSubscription<String>? _subscription;
  ProviderContainer? _container;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_container != null) return;
    try {
      _container = ProviderScope.containerOf(context, listen: false);
    } on StateError {
      return;
    }
    final source = _container!.read(widgetLaunchSourceProvider);
    _subscription = source.links.listen(_open);
    source.initialLink().then((raw) {
      if (raw != null) _open(raw);
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  Future<void> _open(String raw) async {
    final link = WidgetLaunchLink.parse(raw);
    if (link == null) return;
    final widgets = await _container!
        .read(widgetDefinitionRepositoryProvider)
        .getWidgets();
    if (!mounted) return;
    final matches = widgets.where((w) => w.id == link.widgetId);
    if (matches.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).widgetLaunchUnknown),
        ),
      );
      return;
    }
    final navigator = Navigator.of(context);
    navigator.popUntil((route) => route.isFirst);
    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => WidgetDetailScreen(
          widgetDef: matches.first,
          itemField: link.itemField,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
