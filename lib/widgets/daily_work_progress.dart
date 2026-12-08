import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/work_schedule.dart';

class DailyWorkProgress extends StatefulWidget {
  const DailyWorkProgress({
    super.key,
    required this.userId,
    required this.day,
    required this.workingTime,
    required this.completedTasks,
    this.timerStatus,
    this.preferences,
    this.dateSelector,
    this.celebrate = true,
  });

  final String userId;
  final DateTime day;
  final Duration workingTime;
  final int completedTasks;
  final String? timerStatus;
  final SharedPreferencesAsync? preferences;
  final Widget? dateSelector;
  final bool celebrate;

  @override
  State<DailyWorkProgress> createState() => _DailyWorkProgressState();
}

class _DailyWorkProgressState extends State<DailyWorkProgress>
    with SingleTickerProviderStateMixin {
  late final _preferences = widget.preferences ?? SharedPreferencesAsync();
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 680),
  );
  late final _scale = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.13), weight: 40),
    TweenSequenceItem(tween: Tween(begin: 1.13, end: 1.0), weight: 60),
  ]).chain(CurveTween(curve: Curves.easeInOut)).animate(_pulse);
  late final AppLifecycleListener _lifecycle;
  Timer? _hideMessage;
  bool _checkedToday = false;
  bool _showMessage = false;

  Duration get _goal => WorkSchedule.capacity(widget.day);
  bool get _complete => _goal > Duration.zero && widget.workingTime >= _goal;
  bool get _visible {
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    return (lifecycle == null || lifecycle == AppLifecycleState.resumed) &&
        TickerMode.valuesOf(context).enabled &&
        ModalRoute.isCurrentOf(context) != false;
  }

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _checkAchievement);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _checkAchievement();
  }

  @override
  void didUpdateWidget(covariant DailyWorkProgress oldWidget) {
    super.didUpdateWidget(oldWidget);
    _checkAchievement();
  }

  void _checkAchievement() {
    if (!widget.celebrate || _checkedToday || !_complete || !_visible) return;
    _checkedToday = true;
    unawaited(_celebrate());
  }

  Future<void> _celebrate() async {
    final key = 'dailyWorkGoalCelebrated.${widget.userId}';
    final date = WorkSchedule.date(widget.day).toIso8601String();
    try {
      if (await _preferences.getString(key) == date) return;
    } catch (_) {
      // The goal can still be shown when device preferences are unavailable.
    }
    if (!mounted) return;
    if (!_visible || !_complete) {
      _checkedToday = false;
      return;
    }
    setState(() => _showMessage = true);
    if (!MediaQuery.disableAnimationsOf(context)) _pulse.forward();
    _hideMessage = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _showMessage = false);
    });
    try {
      await _preferences.setString(key, date);
    } catch (_) {
      // The in-memory check still prevents replay while the screen is open.
    }
  }

  @override
  void dispose() {
    _hideMessage?.cancel();
    _lifecycle.dispose();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final worked = WorkSchedule.format(widget.workingTime);
    final target = WorkSchedule.format(_goal);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  widget.dateSelector ??
                      Text(
                        MaterialLocalizations.of(context)
                            .formatFullDate(widget.day),
                        style: theme.textTheme.titleMedium,
                      ),
                  const SizedBox(height: 12),
                  Text(
                    '${widget.completedTasks} completed',
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _goal == Duration.zero
                        ? 'Non-working day'
                        : 'Working time · $worked / $target',
                    style: theme.textTheme.bodySmall,
                  ),
                  if (widget.timerStatus case final status?)
                    Text(
                      status,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            ScaleTransition(
              scale: _scale,
              child: WorkingTimeRing(
                workingTime: widget.workingTime,
                goal: _goal,
              ),
            ),
          ],
        ),
        AnimatedSwitcher(
          duration: reducedMotion
              ? Duration.zero
              : const Duration(milliseconds: 220),
          child: _showMessage && _complete
              ? Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Semantics(
                    liveRegion: true,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.primaryContainer,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.auto_awesome_rounded,
                              size: 20,
                              color: colors.onPrimaryContainer,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Good job! Daily goal reached',
                                style: theme.textTheme.labelLarge?.copyWith(
                                  color: colors.onPrimaryContainer,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}

class WorkingTimeRing extends StatelessWidget {
  const WorkingTimeRing({
    super.key,
    required this.workingTime,
    required this.goal,
  });

  final Duration workingTime;
  final Duration goal;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dayOff = goal == Duration.zero;
    final complete = !dayOff && workingTime >= goal;
    final progress = dayOff
        ? 0.0
        : (workingTime.inMicroseconds / goal.inMicroseconds).clamp(0.0, 1.0);
    final percent = complete ? 100 : (progress * 100).round().clamp(0, 99);
    return Semantics(
      label: 'Daily working time goal',
      value: dayOff
          ? 'Non-working day'
          : '${WorkSchedule.format(workingTime)} of ${WorkSchedule.format(goal)}, $percent percent',
      child: ExcludeSemantics(
        child: SizedBox.square(
          dimension: 76,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: complete ? 1 : 0, end: progress),
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 360),
                  builder: (context, value, _) => CircularProgressIndicator(
                    value: value,
                    strokeWidth: 7,
                    strokeCap: StrokeCap.round,
                    color: colors.primary,
                    backgroundColor: colors.outlineVariant,
                  ),
                ),
              ),
              if (complete)
                Icon(Icons.check_rounded, size: 32, color: colors.primary)
              else
                Padding(
                  padding: const EdgeInsets.all(13),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      dayOff ? 'Off' : '$percent%',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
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
