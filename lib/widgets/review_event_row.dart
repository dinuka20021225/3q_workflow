import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/work_review.dart';
import '../provider/home_data_provider.dart';
import 'helper_function.dart';

class ReviewEventRow extends StatelessWidget {
  const ReviewEventRow({super.key, required this.event, this.label});

  final ReviewEvent event;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final session = context.watch<HomeDataProvider>();
    final actor = event.actorId == session.userId
        ? 'You'
        : session.userById(event.actorId)?.name ??
              (session.access?.ownerUid == event.actorId ? 'Owner' : null);
    final details = [
      if (actor != null) actor,
      if (event.at case final at?) formatProjectTimestamp(at),
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label ?? event.type.label,
            style: Theme.of(context).textTheme.labelLarge,
          ),
          if (details.isNotEmpty) Text(details),
          if (event.comment case final comment?) Text(comment),
        ],
      ),
    );
  }
}
