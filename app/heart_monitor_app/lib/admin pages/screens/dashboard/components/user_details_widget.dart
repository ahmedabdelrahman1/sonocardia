import 'package:heart_monitor_app/admin pages/core/constants/color_constants.dart';
import 'package:heart_monitor_app/admin pages/screens/dashboard/components/calendart_widget.dart';
import 'package:heart_monitor_app/admin pages/screens/dashboard/components/charts.dart';
import 'package:heart_monitor_app/admin pages/screens/dashboard/components/user_details_mini_card.dart';
import 'package:flutter/material.dart';

class UserDetailsWidget extends StatelessWidget {
  const UserDetailsWidget({
    Key? key,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(defaultPadding),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.all(Radius.circular(10)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CalendarWidget(),
          const SizedBox(height: defaultPadding),
          const Text(
            "Employment Details",
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w500,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: defaultPadding),
          const Chart(),
          const SizedBox(height: defaultPadding),
          _buildDetailCards(),
        ],
      ),
    );
  }

  Widget _buildDetailCards() {
    return Column(
      children: const [
        UserDetailsMiniCard(
          color: Color(0xff0293ee),
          title: "Technical Interview",
          amountOfFiles: "28.3%",
          numberOfIncrease: 1328,
        ),
        SizedBox(height: defaultPadding / 2),
        UserDetailsMiniCard(
          color: Color(0xfff8b250),
          title: "HR Interview",
          amountOfFiles: "16.7%",
          numberOfIncrease: 1328,
        ),
        SizedBox(height: defaultPadding / 2),
        UserDetailsMiniCard(
          color: Color(0xff845bef),
          title: "Final Interview",
          amountOfFiles: "22.4%",
          numberOfIncrease: 1328,
        ),
        SizedBox(height: defaultPadding / 2),
        UserDetailsMiniCard(
          color: Color(0xff13d38e),
          title: "Rejected",
          amountOfFiles: "2.3%",
          numberOfIncrease: 140,
        ),
      ],
    );
  }
}
