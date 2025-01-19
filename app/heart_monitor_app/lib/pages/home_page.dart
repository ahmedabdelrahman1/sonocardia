import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'chat_page.dart'; // Import the Chat Page

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Heart Monitor',
          style: GoogleFonts.poppins(
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: const Color(0xFFFF4C4C), // Heart Red
        elevation: 0,
        centerTitle: true,
        automaticallyImplyLeading: false, // Removes the back icon
      ),
      body: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: MediaQuery.of(context).size.height,
          ),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Welcome Header
                Text(
                  "Welcome Back!",
                  style: GoogleFonts.poppins(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFFFF4C4C), // Heart Red
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  "Monitor your heart health with confidence.",
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    color: Colors.grey[600],
                  ),
                ),
                const SizedBox(height: 30),

                // Quick Actions Grid
                GridView.count(
                  shrinkWrap: true, // Allow the grid to shrink-wrap its content
                  physics:
                      const NeverScrollableScrollPhysics(), // Disable grid scrolling
                  crossAxisCount: 2,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 16,
                  children: [
                    _buildQuickActionCard(
                      context: context,
                      title: "Record",
                      icon: Icons.mic,
                      color: const Color(0xFFFF4C4C), // Heart Red
                      route: '/record',
                    ),
                    _buildQuickActionCard(
                      context: context,
                      title: "History",
                      icon: Icons.history,
                      color: const Color(0xFF0078FF), // Vital Blue
                      route: '/history',
                    ),
                    _buildQuickActionCard(
                      context: context,
                      title: "Doctor",
                      icon: Icons.local_hospital,
                      color: const Color(0xFF3FA96F), // Healing Green
                      route: '/DoctorConsultation',
                    ),
                    _buildQuickActionCard(
                      context: context,
                      title: "Profile",
                      icon: Icons.person,
                      color: const Color(0xFFFFC107), // Energy Yellow
                      route: '/profile',
                    ),
                    _buildQuickActionCard(
                      context: context,
                      title: "Settings",
                      icon: Icons.settings,
                      color: const Color(0xFF00B3A6), // Tranquil Teal
                      route: '/settings',
                    ),
                    _buildQuickActionCard(
                      context: context,
                      title: "Chat",
                      icon: Icons.chat,
                      color: const Color(0xFF9C27B0), // Purple for Chat
                      route: '/chat',
                    ),
                  ],
                ),
                const SizedBox(height: 30),

                // Recent Activity Section
                Text(
                  "Recent Activity",
                  style: GoogleFonts.poppins(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFFFF4C4C), // Heart Red
                  ),
                ),
                const SizedBox(height: 16),
                _buildRecentActivityCard(
                  title: "Recording 1",
                  date: "Jan 15, 2024",
                  status: "Normal",
                  statusColor: Colors.green,
                ),
                _buildRecentActivityCard(
                  title: "Recording 2",
                  date: "Jan 14, 2024",
                  status: "Irregular",
                  statusColor: Colors.orange,
                ),
                _buildRecentActivityCard(
                  title: "Recording 3",
                  date: "Jan 13, 2024",
                  status: "Normal",
                  statusColor: Colors.green,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Quick Action Card Widget
  Widget _buildQuickActionCard({
    required BuildContext context,
    required String title,
    required IconData icon,
    required Color color,
    required String route,
  }) {
    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: InkWell(
        onTap: () {
          if (route == '/chat') {
            // Navigate to the Chat Page with a default recipient name
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => ChatPage(recipientName: 'Patient Name'),
              ),
            );
          } else {
            Navigator.pushNamed(context, route);
          }
        },
        borderRadius: BorderRadius.circular(16),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [color.withOpacity(0.8), color],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 40,
                  color: Colors.white,
                ),
                const SizedBox(height: 10),
                Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Recent Activity Card Widget
  Widget _buildRecentActivityCard({
    required String title,
    required String date,
    required String status,
    required Color statusColor,
  }) {
    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            // Status Indicator
            Container(
              height: 50,
              width: 50,
              decoration: BoxDecoration(
                color: statusColor.withOpacity(0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.favorite,
                color: statusColor,
                size: 28,
              ),
            ),
            const SizedBox(width: 16),

            // Details
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    date,
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
            ),

            // Status
            Text(
              status,
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: statusColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}