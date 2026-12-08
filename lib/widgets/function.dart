import 'package:font_awesome_flutter/font_awesome_flutter.dart';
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
          icon: FaIcon(
            icon,
            size: 40.0,
            color: Theme.of(context).colorScheme.primary,
          ),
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
    final colors = Theme.of(context).colorScheme;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: TextStyle(color: colors.onPrimary)),
        duration: const Duration(seconds: 2),
        backgroundColor: colors.primary,
      ),
    );
  }
}
