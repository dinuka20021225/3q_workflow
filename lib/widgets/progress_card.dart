import 'package:_3q_workflow/constants/app_colors.dart';
import 'package:_3q_workflow/constants/app_text_style.dart';
import 'package:flutter/material.dart';

class ProgressCard extends StatelessWidget {
  final Color mainColor;
  final Color secondaryColor;
  final IconData icon;
  final String title;
  final String subtitle;
  const ProgressCard({
    super.key,
    required this.mainColor,
    required this.secondaryColor,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: MediaQuery.of(context).size.width * 0.45,
      decoration: BoxDecoration(
        color: mainColor,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Padding(
        padding: EdgeInsets.all(MediaQuery.of(context).size.width * 0.037),
        child: Row(
          children: [
            CircleAvatar(
              radius: MediaQuery.of(context).size.width * 0.062,
              backgroundColor: secondaryColor,
              child: Icon(
                icon,
                color: AppColors.whiteColor,
                size: MediaQuery.of(context).size.width * 0.07,
              ),
            ),
            SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyle.headline3.copyWith(
                    fontSize: MediaQuery.of(context).size.width * 0.047,
                  ),
                ),
                Text(
                  subtitle,
                  style: AppTextStyle.bodyText2.copyWith(
                    fontSize: MediaQuery.of(context).size.width * 0.04,
                  ),
                ),
              ],
            )
          ],
        ),
      ),
    );
  }
}
