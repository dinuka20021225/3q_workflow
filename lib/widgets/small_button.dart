import 'package:_3q_workflow/constants/app_colors.dart';
import 'package:flutter/material.dart';

class SmallButton extends StatelessWidget {
  final String text;
  final VoidCallback onPressed;
  final IconData? icon;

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
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
      onPressed: onPressed,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          if (icon != null)
            Icon(
              icon,
              color: AppColors.whiteColor,
            ),
          if (icon != null) const SizedBox(width: 5),
          Text(
            text,
            style: const TextStyle(
              color: AppColors.whiteColor,
            ),
          ),
        ],
      ),
    );
  }
}
