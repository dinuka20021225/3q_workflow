import 'package:material_ui/material_ui.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:percent_indicator/percent_indicator.dart';

import '../constants/app_colors.dart';
import '../constants/app_text_style.dart';
import '../models/project_model.dart';
import '../models/task_model.dart';

class ProjectCard extends StatelessWidget {
  // Properties
  final ProjectModel project;
  final List<TaskModel> tasks;
  final bool isAdmin;
  final VoidCallback? onDelete;
  final VoidCallback? onTap;
  final bool showCompletedDate;
  final DateTime? createdAt;

  const ProjectCard({
    super.key,
    required this.project,
    required this.tasks,
    required this.isAdmin,
    this.onDelete,
    this.onTap,
    this.showCompletedDate = false,
    this.createdAt,
  });

  @override
  Widget build(BuildContext context) {
    // Calculate completion statistics
    final completedCount = tasks
        .where((task) => task.status == 'Completed')
        .length;
    final totalTasks = tasks.length;
    final completionPercent = totalTasks == 0
        ? 0.0
        : completedCount / totalTasks;

    // Return appropriate card type based on user role
    return isAdmin
        ? _buildSlidableCard(context, completionPercent)
        : _buildStandardCard(completionPercent, context);
  }

  // ======================
  // MAIN CARD BUILDERS
  // ======================

  /// Builds a slidable card with delete functionality (for admin users)
  Widget _buildSlidableCard(BuildContext context, double completionPercent) {
    return Slidable(
      key: ValueKey(project.id),
      endActionPane: ActionPane(
        extentRatio: 0.35,
        motion: const ScrollMotion(),
        children: [
          SlidableAction(
            onPressed: (context) => onDelete?.call(),
            backgroundColor: Colors.red,
            foregroundColor: Colors.white,
            icon: Icons.delete,
            label: 'Delete',
            borderRadius: BorderRadius.circular(8),
          ),
        ],
      ),
      child: _buildCardContent(completionPercent, context),
    );
  }

  /// Builds a standard non-slidable card (for regular users)
  Widget _buildStandardCard(double completionPercent, BuildContext context) {
    return _buildCardContent(completionPercent, context);
  }

  /// Builds the core content of the card (shared between both card types)
  Widget _buildCardContent(double completionPercent, BuildContext context) {
    // Calculate completion status
    final derivedCompletionDate = _calculateCompletionDate();
    final displayCompletionDate =
        project.completedDate ?? derivedCompletionDate;
    final isCompleted =
        tasks.isNotEmpty && tasks.every((task) => task.status == 'Completed');

    return GestureDetector(
      // todo
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: AppColors.whiteColor,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.blackColor),
          boxShadow: [
            BoxShadow(
              color: AppColors.blackColor,
              blurRadius: 0,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Left section - Project information
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Project name
                  Text(
                    project.projectName.toUpperCase(),
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyle.headline3,
                  ),
                  const SizedBox(height: 8),

                  // Project description
                  Text(
                    project.projectDescription,
                    style: AppTextStyle.bodyText2,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 12),

                  // Project creator badge
                  _buildCreatorBadge(project.createdByName),
                  const SizedBox(height: 12),

                  // Assigned users
                  _assignedUsersAvatars(),
                ],
              ),
            ),

            // Right section - Progress indicator and dates
            Column(
              children: [
                // Progress indicator
                Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: _buildEnlargedCircularProgress(completionPercent),
                ),
                const SizedBox(height: 8),

                // Date information (creation or completion)
                if (createdAt != null ||
                    (isCompleted &&
                        displayCompletionDate != null &&
                        showCompletedDate))
                  _buildDateInfo(
                    createdAt,
                    isCompleted ? displayCompletionDate : null,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ======================
  // HELPER METHODS
  // ======================

  /// Calculates the completion date based on the latest completed task
  DateTime? _calculateCompletionDate() {
    if (tasks.isEmpty || tasks.any((task) => task.status != 'Completed'))
      return null;
    final completedTasks = tasks
        .where(
          (task) => task.status == 'Completed' && task.actualEndDate != null,
        )
        .toList();

    if (completedTasks.isEmpty) return null;

    // Find the latest completion date
    completedTasks.sort((a, b) => b.actualEndDate!.compareTo(a.actualEndDate!));
    return completedTasks.first.actualEndDate;
  }

  /// Formats a DateTime object into a readable string
  String _formatDate(DateTime date) {
    return '${_getDaySuffix(date.day)} ${_getMonthName(date.month)} ${date.year}';
  }

  /// Returns the abbreviated month name
  String _getMonthName(int month) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return months[month - 1];
  }

  /// Returns the appropriate suffix for a day number
  String _getDaySuffix(int day) {
    if (day >= 11 && day <= 13) {
      return '${day}th';
    }
    switch (day % 10) {
      case 1:
        return '${day}st';
      case 2:
        return '${day}nd';
      case 3:
        return '${day}rd';
      default:
        return '${day}th';
    }
  }

  // ======================
  // UI COMPONENTS
  // ======================

  /// Builds the circular progress indicator showing completion percentage
  Widget _buildEnlargedCircularProgress(double completionPercent) {
    return Column(
      children: [
        CircularPercentIndicator(
          radius: 45,
          lineWidth: 8,
          percent: completionPercent,
          progressColor: AppColors.primaryColor,
          backgroundColor: AppColors.greyColor.withValues(alpha: 0.2),
          circularStrokeCap: CircularStrokeCap.round,
          center: Text(
            "${(completionPercent * 100).toInt()}%",
            style: AppTextStyle.bodyText1.copyWith(
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
        ),
        const SizedBox(height: 10),

        // Task completion count
        if (tasks.isNotEmpty)
          Row(
            children: [
              Text("Task: ", style: AppTextStyle.headline3),
              Text(
                "${tasks.where((task) => task.status == 'Completed').length}/${tasks.length}",
                style: AppTextStyle.headline3,
              ),
            ],
          ),
      ],
    );
  }

  /// Builds the project creator badge
  Widget _buildCreatorBadge(String creatorName) {
    final displayName = creatorName.trim().isEmpty ? 'Unknown' : creatorName;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.primaryColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.primaryColor.withValues(alpha: 0.3),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FaIcon(
            FontAwesomeIcons.userPen,
            size: 14,
            color: AppColors.primaryColor,
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              displayName,
              style: AppTextStyle.bodyText2.copyWith(
                fontWeight: FontWeight.w600,
                color: AppColors.primaryColor,
                fontSize: 14,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  /// Builds the date information (creation or completion)
  Widget _buildDateInfo(DateTime? creationDate, DateTime? completionDate) {
    // Show completion date if available, otherwise show creation date
    final displayDate = completionDate ?? creationDate;
    final isCompletionDate = completionDate != null;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        FaIcon(
          isCompletionDate
              ? FontAwesomeIcons.calendarCheck
              : FontAwesomeIcons.calendar,
          size: 18,
          color: AppColors.primaryColor,
        ),
        const SizedBox(width: 8),
        Text(
          isCompletionDate
              ? "completed on:\n${_formatDate(displayDate!)}"
              : "created on:\n${_formatDate(displayDate!)}",
          style: AppTextStyle.bodyText2.copyWith(color: AppColors.primaryColor),
        ),
      ],
    );
  }

  /// Builds the assigned users avatars with their status
  Widget _assignedUsersAvatars() {
    if (tasks.isEmpty) {
      return Text("No users assigned", style: AppTextStyle.bodyText1);
    }

    // Group tasks by user and find their latest status
    final Map<String, Map<String, dynamic>> userStatusMap = {};

    for (var task in tasks) {
      if (task.assignedUserId != null && task.assignedUserName != null) {
        final userId = task.assignedUserId!;
        final userName = task.assignedUserName!;
        final currentStatus = task.status;
        final currentEndDate = task.actualEndDate ?? task.endDate;

        // Update user status if this task is more recent
        if (!userStatusMap.containsKey(userId) ||
            ((userStatusMap[userId]!['endDate'] == null ||
                currentEndDate.isAfter(userStatusMap[userId]!['endDate'])))) {
          userStatusMap[userId] = {
            'name': userName,
            'status': currentStatus,
            'endDate': currentEndDate,
          };
        }
      }
    }

    // Create chips for each user with their status
    return Wrap(
      spacing: 2.0,
      children: userStatusMap.entries.map((entry) {
        final name = entry.value['name'] ?? 'Unknown';
        final status = entry.value['status'] ?? 'Not Started';

        // Determine colors based on status
        Color chipColor;
        Color borderColor;

        switch (status) {
          case 'Completed':
            chipColor = Colors.green.withValues(alpha: 0.2);
            borderColor = Colors.green;
            break;
          case 'Ongoing':
            chipColor = Colors.orange.withValues(alpha: 0.2);
            borderColor = Colors.orange;
            break;
          default:
            chipColor = Colors.grey.withValues(alpha: 0.2);
            borderColor = Colors.grey;
        }

        return Chip(
          label: Text(
            "$name (${status.toUpperCase()})",
            style: AppTextStyle.bodyText2.copyWith(
              color: AppColors.blackColor,
              fontSize: 10,
            ),
          ),
          backgroundColor: chipColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: borderColor),
          ),
          padding: const EdgeInsets.all(4),
          visualDensity: VisualDensity.compact,
        );
      }).toList(),
    );
  }
}
