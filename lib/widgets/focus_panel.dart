import 'package:material_ui/material_ui.dart';

import '../constants/app_colors.dart';

class FocusPanel extends StatelessWidget {
  const FocusPanel({
    super.key,
    required this.icon,
    required this.title,
    this.description,
    this.child,
  });

  final IconData icon;
  final String title;
  final String? description;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SizedBox(
      width: double.infinity,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF142F31), Color(0xFF17594E)],
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x22142F31),
              blurRadius: 22,
              offset: Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              const PositionedDirectional(
                end: -46,
                top: -56,
                child: ExcludeSemantics(
                  child: Icon(
                    Icons.grid_view_rounded,
                    size: 220,
                    color: Color(0x17FFFFFF),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: const Color(0x26FFFFFF),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Icon(icon, color: AppColors.mint, size: 23),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      title,
                      style: text.headlineSmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (description != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        description!,
                        style: text.bodyMedium?.copyWith(
                          color: const Color(0xFFD1EDE3),
                        ),
                      ),
                    ],
                    if (child != null) ...[const SizedBox(height: 16), child!],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
