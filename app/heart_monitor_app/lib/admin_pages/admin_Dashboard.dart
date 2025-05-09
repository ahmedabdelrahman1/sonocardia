import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../admin_pages/doctors_screen.dart';
import '../admin_pages/patients_screen.dart';
import '../admin_pages/dashboard_screen.dart';
import '../admin_pages/orders_management.dart';
import 'package:google_fonts/google_fonts.dart';
import 'device_price_control.dart';
import 'appointments_screen.dart';

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  int _selectedIndex = 0;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  bool _isDashboardHovered = false;

  final List<Widget> _screens = [
    const DashboardScreen(),
    const DoctorsScreen(),
    const PatientsScreen(),
    const OrdersManagement(),
    const DevicePriceControl(readonly: false),
    const AppointmentsScreen(),
  ];

  bool _isDoctorsHovered = false;
  bool _isPatientsHovered = false;
  bool _isOrdersHovered = false;
  bool _isPriceControlHovered = false;
  bool _isLogoutHovered = false;
  bool _isAppointmentsHovered = false;

  // Function to build the navigation items
  Widget _buildNavItem({
    required IconData icon,
    required String title,
    required bool isSelected,
    required bool isHovered,
    required VoidCallback onTap,
    required ValueChanged<bool> onHover,
  }) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => onHover(true),
      onExit: (_) => onHover(false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: isHovered ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: ListTile(
          leading: Icon(
            icon,
            color: isHovered ? const Color(0xFFFF4C4C) : Colors.white,
          ),
          title: Text(
            title,
            style: TextStyle(
              color: isHovered ? const Color(0xFFFF4C4C) : Colors.white,
              fontWeight: isHovered ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          selected: isSelected,
          onTap: onTap,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      appBar: AppBar(
        backgroundColor: const Color(0xFFFF4C4C),
        leading: IconButton(
          icon: const Icon(
            Icons.menu,
            color: Colors.white,
          ),
          onPressed: () {
            _scaffoldKey.currentState?.openDrawer();
          },
        ),
        centerTitle: true,
        title: Text(
          'Admin Dashboard',
          style: GoogleFonts.orbitron(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 24,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings, color: Colors.white),
            onPressed: () {
              Navigator.pushNamed(context, '/settings');
            },
          ),
        ],
      ),
      drawer: Drawer(
        child: Container(
          color: const Color(0xFFFF4C4C),
          child: Column(
            children: [
              DrawerHeader(
                decoration: const BoxDecoration(
                  color: Color(0xFFFF4C4C),
                ),
                child: Column(
                  children: [
                    const CircleAvatar(
                      radius: 40,
                      backgroundColor: Colors.white,
                      child: Icon(
                        Icons.admin_panel_settings,
                        color: Color(0xFFFF4C4C),
                        size: 40,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Welcome Admin',
                      style: GoogleFonts.orbitron(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      child: _buildNavItem(
                        icon: Icons.dashboard,
                        title: 'Dashboard',
                        isSelected: _selectedIndex == 0,
                        isHovered: _isDashboardHovered,
                        onHover: (value) => setState(() => _isDashboardHovered = value),
                        onTap: () {
                          setState(() => _selectedIndex = 0);
                          Navigator.pop(context);
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      child: _buildNavItem(
                        icon: Icons.medical_services,
                        title: 'Doctors',
                        isSelected: _selectedIndex == 1,
                        isHovered: _isDoctorsHovered,
                        onHover: (value) => setState(() => _isDoctorsHovered = value),
                        onTap: () {
                          setState(() => _selectedIndex = 1);
                          Navigator.pop(context);
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      child: _buildNavItem(
                        icon: Icons.people,
                        title: 'Patients',
                        isSelected: _selectedIndex == 2,
                        isHovered: _isPatientsHovered,
                        onHover: (value) => setState(() => _isPatientsHovered = value),
                        onTap: () {
                          setState(() => _selectedIndex = 2);
                          Navigator.pop(context);
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      child: _buildNavItem(
                        icon: Icons.shopping_cart,
                        title: 'Orders',
                        isSelected: _selectedIndex == 3,
                        isHovered: _isOrdersHovered,
                        onHover: (value) => setState(() => _isOrdersHovered = value),
                        onTap: () {
                          setState(() => _selectedIndex = 3);
                          Navigator.pop(context);
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      child: _buildNavItem(
                        icon: Icons.attach_money,
                        title: 'Price Control',
                        isSelected: _selectedIndex == 4,
                        isHovered: _isPriceControlHovered,
                        onHover: (value) => setState(() => _isPriceControlHovered = value),
                        onTap: () {
                          setState(() => _selectedIndex = 4);
                          Navigator.pop(context);
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      child: _buildNavItem(
                        icon: Icons.calendar_today,
                        title: 'Appointments',
                        isSelected: _selectedIndex == 5,
                        isHovered: _isAppointmentsHovered,
                        onHover: (value) => setState(() => _isAppointmentsHovered = value),
                        onTap: () {
                          setState(() => _selectedIndex = 5);
                          Navigator.pop(context);
                        },
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: _buildNavItem(
                  icon: Icons.logout,
                  title: 'Logout',
                  isSelected: false,
                  isHovered: _isLogoutHovered,
                  onHover: (value) => setState(() => _isLogoutHovered = value),
                  onTap: () async {
                    await FirebaseAuth.instance.signOut();
                    if (mounted) {
                      Navigator.pushReplacementNamed(context, '/login');
                    }
                  },
                ),
              ),
            ],
          ),
        ),
      ),
      body: _screens[_selectedIndex],
    );
  }
}
