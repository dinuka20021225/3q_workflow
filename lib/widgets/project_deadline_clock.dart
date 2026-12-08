import 'dart:async';

import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';

class ProjectDeadlineClock extends StatefulWidget {
  const ProjectDeadlineClock({
    super.key,
    required this.builder,
    this.interval = const Duration(minutes: 1),
  });

  final Widget Function(BuildContext context, DateTime now) builder;
  final Duration interval;

  @override
  State<ProjectDeadlineClock> createState() => _ProjectDeadlineClockState();
}

class _ProjectDeadlineClockState extends State<ProjectDeadlineClock> {
  Timer? _tick;
  late final AppLifecycleListener _lifecycle;
  late DateTime _now;
  bool _visible = true;

  @override
  void initState() {
    super.initState();
    _now = clock.now();
    _schedule();
    _lifecycle = AppLifecycleListener(onResume: _refresh);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible = TickerMode.valuesOf(context).enabled;
    if (_visible) _now = clock.now();
  }

  void _schedule() {
    final interval = widget.interval.inMilliseconds;
    final delay = interval - _now.millisecondsSinceEpoch % interval;
    _tick = Timer(Duration(milliseconds: delay), _refresh);
  }

  void _refresh() {
    _tick?.cancel();
    _now = clock.now();
    final state = WidgetsBinding.instance.lifecycleState;
    if (_visible && (state == null || state == AppLifecycleState.resumed)) {
      setState(() {});
    }
    _schedule();
  }

  @override
  void dispose() {
    _tick?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _now);
}
