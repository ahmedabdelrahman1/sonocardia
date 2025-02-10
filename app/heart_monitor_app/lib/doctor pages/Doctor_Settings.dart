import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';

class DoctorSettingsPage extends StatelessWidget {
  const DoctorSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Settings',
          style: GoogleFonts.orbitron(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        backgroundColor: const Color(0xFF2196F3),
        elevation: 0,
        centerTitle: true,
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF2196F3).withOpacity(0.1), Colors.white],
          ),
        ),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _buildSection(
              'Account',
              [
                _buildSettingTile(
                  context,
                  'Profile',
                  Icons.person,
                  () => Navigator.pushNamed(context, '/doctorProfile'),
                ),
                _buildSettingTile(
                  context,
                  'Change Password',
                  Icons.lock,
                  () {
                    // Implement password change functionality
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Coming soon')),
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: 20),
            _buildSection(
              'Notifications',
              [
                _buildSettingTile(
                  context,
                  'Push Notifications',
                  Icons.notifications,
                  () {
                    // Implement notification settings
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Coming soon')),
                    );
                  },
                ),
                _buildSettingTile(
                  context,
                  'Email Notifications',
                  Icons.email,
                  () {
                    // Implement email notification settings
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Coming soon')),
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: 20),
            _buildSection(
              'General',
              [
                _buildSettingTile(
                  context,
                  'Language',
                  Icons.language,
                  () {
                    // Implement language settings
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Coming soon')),
                    );
                  },
                ),
                _buildSettingTile(
                  context,
                  'Theme',
                  Icons.palette,
                  () {
                    // Implement theme settings
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Coming soon')),
                    );
                  },
                ),
                _buildSettingTile(
                  context,
                  'About',
                  Icons.info,
                  () {
                    // Show about dialog
                    showAboutDialog(
                      context: context,
                      applicationName: 'Doctor Dashboard',
                      applicationVersion: '1.0.0',
                      applicationIcon: Icon(Icons.local_hospital),
                      children: [
                        Text('A comprehensive healthcare management system'),
                      ],
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: 20),
            _buildSection(
              'Session',
              [
                _buildSettingTile(
                  context,
                  'Logout',
                  Icons.logout,
                  () async {
                    await FirebaseAuth.instance.signOut();
                    Navigator.pushNamedAndRemoveUntil(
                        context, '/login', (route) => false);
                  },
                  color: Colors.red,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSection(String title, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Text(
            title,
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF2196F3),
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.grey.withOpacity(0.1),
                spreadRadius: 1,
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(children: children),
        ),
      ],
    );
  }

  Widget _buildSettingTile(
    BuildContext context,
    String title,
    IconData icon,
    VoidCallback onTap, {
    Color? color,
  }) {
    return ListTile(
      leading: Icon(icon, color: color ?? Color(0xFF2196F3)),
      title: Text(
        title,
        style: GoogleFonts.poppins(
          color: color,
          fontWeight: FontWeight.w500,
        ),
      ),
      trailing: Icon(
        Icons.chevron_right,
        color: Colors.grey[400],
      ),
      onTap: onTap,
    );
  }
} 