import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme_provider.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final isDark = themeProvider.isDarkMode;

    final Color backgroundColor = isDark ? const Color(0xFF23272A) : Colors.white;
    final Color cardColor = isDark ? const Color(0xFF2C2F33) : Colors.white;
    final Color sectionTitleColor = isDark
        ? const Color(0xFFB0B3B8) // darker grey for headings in dark mode
        : const Color(0xFFFF4C4C);
    final Color iconColor = isDark ? Colors.white : const Color(0xFFFF4C4C);
    final Color textColor = isDark ? Colors.white : Colors.black87;
    final Color dividerColor = isDark ? Colors.white12 : Colors.grey[200]!;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Settings',
          style: GoogleFonts.orbitron(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        backgroundColor: const Color(0xFFFF4C4C),
        elevation: 0,
        centerTitle: true,
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFF4C4C).withOpacity(0.1), Colors.white],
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
                  () => Navigator.pushNamed(context, '/profile'),
                  iconColor: iconColor,
                  textColor: textColor,
                  cardColor: cardColor,
                ),
              ],
              sectionTitleColor,
              cardColor,
              dividerColor,
            ),
            const SizedBox(height: 20),
            _buildSection(
              'Appearance',
              [
                _buildThemeTile(context, themeProvider),
                _buildSettingTile(
                  context,
                  'Language',
                  Icons.language,
                  () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Coming soon')),
                    );
                  },
                  iconColor: iconColor,
                  textColor: textColor,
                  cardColor: cardColor,
                ),
              ],
              sectionTitleColor,
              cardColor,
              dividerColor,
            ),
            const SizedBox(height: 20),
            _buildSection(
              'About',
              [
                _buildSettingTile(
                  context,
                  'Version',
                  Icons.info,
                  () {
                    showAboutDialog(
                      context: context,
                      applicationName: 'Heart Monitor',
                      applicationVersion: '1.0.0',
                      applicationIcon:
                          Icon(Icons.favorite, color: Color(0xFFFF4C4C)),
                      children: [
                        Text('A comprehensive heart monitoring system'),
                      ],
                    );
                  },
                  iconColor: iconColor,
                  textColor: textColor,
                  cardColor: cardColor,
                ),
              ],
              sectionTitleColor,
              cardColor,
              dividerColor,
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
                    // Clear saved credentials
                    final SharedPreferences prefs =
                        await SharedPreferences.getInstance();
                    await prefs.remove('email');
                    await prefs.remove('password');
                    await prefs.remove('rememberMe');

                    // Sign out from Firebase
                    await FirebaseAuth.instance.signOut();

                    // Navigate to the login page and remove all routes
                    Navigator.pushNamedAndRemoveUntil(
                      context,
                      '/login',
                      (route) => false,
                    );
                  },
                  iconColor: iconColor,
                  textColor: textColor,
                  cardColor: cardColor,
                  color: Colors.red,
                ),
              ],
              sectionTitleColor,
              cardColor,
              dividerColor,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSection(String title, List<Widget> children, Color sectionTitleColor, Color cardColor, Color dividerColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Text(
            title,
            style: GoogleFonts.poppins(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: sectionTitleColor,
              letterSpacing: 0.5,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: dividerColor,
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
    Color? iconColor,
    Color? textColor,
    Color? cardColor,
  }) {
    return ListTile(
      leading: Icon(icon, color: iconColor ?? color ?? Color(0xFFFF4C4C)),
      title: Text(
        title,
        style: GoogleFonts.poppins(
          color: textColor,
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

  Widget _buildThemeTile(BuildContext context, ThemeProvider themeProvider) {
    return ListTile(
      leading: Icon(
        themeProvider.isDarkMode ? Icons.dark_mode : Icons.light_mode,
        color: Color(0xFFFF4C4C),
      ),
      title: Text(
        'Dark Mode',
        style: GoogleFonts.poppins(
          fontWeight: FontWeight.w500,
        ),
      ),
      trailing: Switch(
        value: themeProvider.isDarkMode,
        onChanged: (value) {
          themeProvider.toggleTheme();
        },
        activeColor: Color(0xFFFF4C4C),
        activeTrackColor: Color(0xFFFF4C4C).withOpacity(0.3),
      ),
    );
  }
}
