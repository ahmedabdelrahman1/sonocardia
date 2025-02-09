import 'package:heart_monitor_app/admin pages/core/constants/color_constants.dart';

import 'package:heart_monitor_app/admin pages/core/utils/colorful_tag.dart';
import 'package:heart_monitor_app/admin pages/models/recent_user_model.dart';
import 'package:colorize_text_avatar/colorize_text_avatar.dart';
import 'package:flutter/material.dart';

class RecentUsers extends StatelessWidget {
  const RecentUsers({
    Key? key,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(defaultPadding),
      decoration: BoxDecoration(
        color: secondaryColor,
        borderRadius: const BorderRadius.all(Radius.circular(10)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "Recent Users",
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: defaultPadding),
          Scrollbar(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: double.infinity,
                child: DataTable(
                  horizontalMargin: 0,
                  columnSpacing: defaultPadding,
                  columns: [
                    DataColumn(
                      label: Text("Name Surname"),
                    ),
                    DataColumn(
                      label: Text("Role"),
                    ),
                    DataColumn(
                      label: Text("E-mail"),
                    ),
                    DataColumn(
                      label: Text("Registration Date"),
                    ),
                    DataColumn(
                      label: Text("Likes"),
                    ),
                    DataColumn(
                      label: Text("Operation"),
                    ),
                  ],
                  rows: List.generate(
                    recentUsers.length,
                    (index) => recentUserDataRow(recentUsers[index], context),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

DataRow recentUserDataRow(RecentUser userInfo, BuildContext context) {
  return DataRow(
    cells: [
      DataCell(
        Row(
          children: [
            TextAvatar(
              size: 35,
              backgroundColor: Colors.white,
              textColor: Colors.white,
              fontSize: 14,
              upperCase: true,
              numberLetters: 1,
              shape: Shape.Rectangle,
              text: userInfo.name!,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: defaultPadding),
              child: Text(
                userInfo.name!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
      DataCell(Container(
          padding: EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: getRoleColor(userInfo.role).withOpacity(.2),
            border: Border.all(color: getRoleColor(userInfo.role)),
            borderRadius: BorderRadius.all(Radius.circular(5.0) //
                ),
          ),
          child: Text(userInfo.role!))),
      DataCell(Text(userInfo.email!)),
      DataCell(Text(userInfo.date!)),
      DataCell(Text(userInfo.posts!)),
      DataCell(
        Row(
          children: [
            _buildActionButton(
              icon: Icons.edit,
              label: "Edit",
              color: Colors.blue,
              onPressed: () {},
            ),
            const SizedBox(width: 8),
            _buildActionButton(
              icon: Icons.visibility,
              label: "View",
              color: Colors.green,
              onPressed: () {},
            ),
            const SizedBox(width: 8),
            _buildActionButton(
              icon: Icons.delete,
              label: "Delete",
              color: Colors.red,
              onPressed: () => _showDeleteDialog(context, userInfo),
            ),
          ],
        ),
      ),
    ],
  );
}

Widget _buildActionButton({
  required IconData icon,
  required String label,
  required Color color,
  required VoidCallback onPressed,
}) {
  return ElevatedButton.icon(
    style: ElevatedButton.styleFrom(
      backgroundColor: color.withOpacity(0.5),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    ),
    icon: Icon(icon, size: 14),
    onPressed: onPressed,
    label: Text(label),
  );
}

void _showDeleteDialog(BuildContext context, RecentUser userInfo) {
  showDialog(
    context: context,
    builder: (_) => AlertDialog(
      title: const Text(
        "Confirm Deletion",
        textAlign: TextAlign.center,
      ),
      content: Container(
        width: 300,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text("Are you sure want to delete '${userInfo.name}'?"),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildDialogButton(
                  icon: Icons.close,
                  label: "Cancel",
                  color: Colors.grey,
                  onPressed: () => Navigator.of(context).pop(),
                ),
                const SizedBox(width: 16),
                _buildDialogButton(
                  icon: Icons.delete,
                  label: "Delete",
                  color: Colors.red,
                  onPressed: () {
                    Navigator.of(context).pop();
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _buildDialogButton({
  required IconData icon,
  required String label,
  required Color color,
  required VoidCallback onPressed,
}) {
  return ElevatedButton.icon(
    icon: Icon(icon, size: 14),
    style: ElevatedButton.styleFrom(
      backgroundColor: color,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    ),
    onPressed: onPressed,
    label: Text(label),
  );
}
