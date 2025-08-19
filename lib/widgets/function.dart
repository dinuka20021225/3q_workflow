import 'package:_3q_workflow/constants/app_colors.dart';
import 'package:flutter/material.dart';

class UtilsFunctions {
  // Dialog box
  void showDialogBox({
    required BuildContext context,
    required String title,
    required String content,
    required IconData icon,
  }) {
    showDialog(
      barrierDismissible: false,
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          // ignore: unnecessary_null_comparison
          icon: icon != null
              ? Icon(
                  icon,
                  size: 40.0,
                  color: AppColors.primaryColor,
                )
              : null,
          title: title.isNotEmpty ? Text(title) : null,
          content: content.isNotEmpty ? Text(content) : null,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10.0),
          ),
          backgroundColor: Colors.white,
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

  //user confirmation dialog
  Future<bool> showConfirmationDialog({
    required BuildContext context,
    required String title,
    required String content,
    required VoidCallback onPressed,
  }) async {
    return (await showDialog<bool>(
          context: context,
          builder: (BuildContext context) {
            return AlertDialog(
              backgroundColor: AppColors.whiteColor,
              title: Text(title),
              content: Text(content),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10.0),
              ),
              actions: <Widget>[
                TextButton(
                  child: Text(
                    'Cancel',
                    style: TextStyle(
                      color: AppColors.primaryColor,
                    ),
                  ),
                  onPressed: () => Navigator.of(context).pop(false),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryColor,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10.0),
                    ),
                  ),
                  child: Text(
                    'Confirm',
                    style: TextStyle(
                      color: Colors.white,
                    ),
                  ),
                  onPressed: () {
                    onPressed(); // Call the provided function
                    Navigator.of(context).pop(true); // Close the dialog
                  },
                ),
              ],
            );
          },
        )) ??
        false;
  }
}
