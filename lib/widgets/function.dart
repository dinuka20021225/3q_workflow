import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:_3q_workflow/constants/app_colors.dart';
import 'package:material_ui/material_ui.dart';

class UtilsFunctions {
  // Dialog box
  void showDialogBox({
    required BuildContext context,
    required String title,
    required String content,
    required FaIconData icon,
  }) {
    showDialog(
      barrierDismissible: false,
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          icon: FaIcon(icon, size: 40.0, color: AppColors.primaryColor),
          title: title.isNotEmpty ? Text(title) : null,
          content: content.isNotEmpty ? Text(content) : null,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10.0),
          ),
          actions: <Widget>[
            TextButton(
              child: Text('OK'),
              onPressed: () {
                Navigator.of(context).pop();
              },
            ),
          ],
        );
      },
    );
  }

  // Show a snackbar
  void showSnackBar(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 2),
        backgroundColor: AppColors.primaryColor,
      ),
    );
  }
}
