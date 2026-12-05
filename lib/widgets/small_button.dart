import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:_3q_workflow/constants/app_colors.dart';
import 'package:material_ui/material_ui.dart';

class SmallButton extends StatelessWidget {
  final String text;
  final VoidCallback onPressed;
  final FaIconData? icon;

  const SmallButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        foregroundColor: AppColors.darkPrimaryColor,
        backgroundColor: AppColors.primaryColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      onPressed: onPressed,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          if (icon != null) FaIcon(icon, color: AppColors.whiteColor),
          if (icon != null) const SizedBox(width: 5),
          Flexible(
            child: Text(
              text,
              style: const TextStyle(color: AppColors.whiteColor),
            ),
          ),
        ],
      ),
    );
  }
}
