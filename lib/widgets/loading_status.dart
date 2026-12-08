import 'package:material_ui/material_ui.dart';

class LoadingStatus extends StatelessWidget {
  const LoadingStatus(this.message, {super.key, this.compact = false});

  final String message;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final indicator = ExcludeSemantics(
      child: SizedBox.square(
        dimension: compact ? 16 : 28,
        child: CircularProgressIndicator(strokeWidth: compact ? 2 : 3),
      ),
    );
    final label = Text(message, textAlign: TextAlign.center);
    return Semantics(
      container: true,
      liveRegion: true,
      child: compact
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                indicator,
                const SizedBox(width: 8),
                Flexible(child: label),
              ],
            )
          : Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [indicator, const SizedBox(height: 12), label],
                ),
              ),
            ),
    );
  }
}
