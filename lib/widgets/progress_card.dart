import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:_3q_workflow/constants/app_colors.dart';
import 'package:_3q_workflow/constants/app_text_style.dart';
import 'package:material_ui/material_ui.dart';

class ProgressCard extends StatelessWidget {
  final String label;
  final int value;
  final FaIconData icon;
  const ProgressCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.whiteColor,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 6,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          children: [
            FaIcon(icon, color: AppColors.primaryColor, size: 22),
            const SizedBox(height: 8),
            Text(
              "$value",
              style: AppTextStyle.headline2.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: AppTextStyle.bodyText2.copyWith(
                color: AppColors.greyColor,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
