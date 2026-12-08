import 'package:material_ui/material_ui.dart';

Future<DateTime?> showActivityDatePicker(
  BuildContext context, {
  required DateTime day,
  required DateTime today,
}) => showDatePicker(
  context: context,
  initialDate: day,
  firstDate: DateTime(2020),
  lastDate: today,
  currentDate: today,
  helpText: 'Filter by date',
);
