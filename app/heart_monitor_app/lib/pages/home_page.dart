import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'dart:async';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Store the authenticated user's UID in Firestore
  Future<void> storeUserUID() async {
    final user = _auth.currentUser;
    if (user != null) {
      final uid = user.uid;
      await _firestore.collection('config').doc('userUID').set({
        'uid': uid,
      });
      print("Stored UID in Firestore: $uid");
    }
  }
}


class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _currentIndex = 0;
  final PageController _pageController = PageController();
  Timer? _timer;

  final List<SlideItem> _slides = [
    SlideItem(
      image: '../assets/images/heart_monitor1.jpg',
      text: 'Monitor your heart health anytime, anywhere',
      color: Colors.redAccent,
    ),
    SlideItem(
      image: 'assets/images/heart_monitor22.jpg',
      text: 'Track your heart rhythm patterns',
      color: Colors.blueAccent,
    ),
    SlideItem(
      image: 'assets/images/heart_monitor3.jpg',
      text: 'Connect with healthcare professionals',
      color: Colors.greenAccent,
    ),

  ];

  @override
  void initState() {
    super.initState();
    _startAutoPlay();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  void _startAutoPlay() {
    _timer = Timer.periodic(const Duration(seconds: 5), (timer) {
      if (_currentIndex < _slides.length - 1) {
        _currentIndex++;
      } else {
        _currentIndex = 0;
      }
      _pageController.animateToPage(
        _currentIndex,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeIn,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final User? user = FirebaseAuth.instance.currentUser;
    // ignore: unused_local_variable
    final String patientId = user?.uid ?? '';

    // Create an instance of AuthService
    final AuthService _authService = AuthService();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'SONOCARDIA',
          style: GoogleFonts.orbitron(
            fontSize: 28,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 16),
            child: ElevatedButton.icon(
              onPressed: () => _showEmergencyDialog(context),
              icon: const Icon(
                Icons.emergency,
                color: Colors.white,
                size: 24,
              ),
              label: Text(
                'Emergency',
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red[700],
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              ),
            ),
          ),
        ],
        backgroundColor: const Color(0xFFFF4C4C),
        elevation: 0,
        centerTitle: true,
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              const Color(0xFFFF4C4C).withOpacity(0.1),
              Colors.white,
            ],
          ),
        ),
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Welcome Card
                Card(
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      gradient: LinearGradient(
                        colors: [
                          const Color(0xFFFF4C4C),
                          const Color(0xFFFF4C4C).withOpacity(0.8),
                        ],
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Welcome to SONOCARDIA!",
                          style: GoogleFonts.orbitron(
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),

                        ),
                        const SizedBox(height: 20),
                        SizedBox(
                          height: 200,
                          child: PageView.builder(
                            controller: _pageController,
                            onPageChanged: (index) {
                              setState(() {
                                _currentIndex = index;
                              });
                            },
                            itemCount: _slides.length,
                            itemBuilder: (context, index) {
                              return _buildSlide(_slides[index]);
                            },
                          ),
                        ),
                        const SizedBox(height: 20),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(
                            _slides.length,
                            (index) => Container(
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: _currentIndex == index
                                    ? Colors.white
                                    : Colors.white.withOpacity(0.4),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // Quick Actions Title
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8.0),
                  child: Text(
                    "Quick Actions",
                    style: GoogleFonts.poppins(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Quick Actions Grid
                GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: 2,
                  crossAxisSpacing: 20,
                  mainAxisSpacing: 20,
                  children: [
                    _buildQuickActionCard(
                      context: context,
                      title: "Record",
                      subtitle: "Start recording",
                      icon: Icons.mic,
                      color: const Color(0xFFFF4C4C),
                      route: '/record',
                      onTap: () async {
                        // Store the UID in Firestore before navigating
                        await _authService.storeUserUID();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text("UID stored in Firestore!")),
                        );
                        Navigator.pushNamed(context, '/record');
                      },
                    ),
                    _buildQuickActionCard(
                      context: context,
                      title: "History",
                      subtitle: "View recordings",
                      icon: Icons.history,
                      color: const Color(0xFF4CAF50),
                      route: '/history',
                    ),
                    _buildQuickActionCard(
                      context: context,
                      title: "Doctor",
                      subtitle: "Consultation",
                      icon: Icons.local_hospital,
                      color: const Color(0xFF2196F3),
                      route: '/DoctorConsultation',
                    ),
                    _buildQuickActionCard(
                      context: context,
                      title: "Get Device",
                      subtitle: "Purchase device",
                      icon: Icons.devices,
                      color: const Color(0xFF9C27B0),
                      route: '/device',
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // Recent Activity Section
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.grey.withOpacity(0.1),
                        spreadRadius: 5,
                        blurRadius: 10,
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            "Recent Activity",
                            style: GoogleFonts.poppins(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: Colors.black87,
                            ),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pushNamed(context, '/history'),
                            child: Text(
                              "See All",
                              style: GoogleFonts.poppins(
                                color: const Color(0xFFFF4C4C),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      _buildRecentActivityCard(
                        title: "Recording 1",
                        date: "Today",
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
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSlide(SlideItem slide) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        image: DecorationImage(
          image: AssetImage(slide.image),
          fit: BoxFit.cover,
        ),
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(15),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.transparent,
              Colors.black.withOpacity(0.7),
            ],
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                slide.text,
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: Colors.white,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Fetch the assigned doctor's chat ID from Firestore
  // ignore: unused_element
  Future<String?> _getAssignedDoctorChatId(String patientId) async {
    try {
      // Fetch the patient's document from the `users` collection
      final patientSnapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(patientId)
          .get();

      if (patientSnapshot.exists) {
        // Get the chatId from the patient's document
        final chatId = patientSnapshot.data()?['chatId'];
        return chatId;
      } else {
        return null;
      }
    } catch (e) {
      print('Error fetching chatId: $e');
      return null;
    }
  }

  // Fetch the assigned doctor's ID from Firestore
  // ignore: unused_element
  Future<String?> _getAssignedDoctorId(String patientId) async {
    try {
      // Fetch the patient's document from the `users` collection
      final patientSnapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(patientId)
          .get();

      if (patientSnapshot.exists) {
        // Get the assigned doctor's ID from the patient's document
        final doctorId = patientSnapshot.data()?['doctorId'];
        return doctorId;
      } else {
        return null;
      }
    } catch (e) {
      print('Error fetching doctorId: $e');
      return null;
    }
  }

  // Updated Quick Action Card Widget
  Widget _buildQuickActionCard({
    required BuildContext context,
    required String title,
    String? subtitle,
    required IconData icon,
    required Color color,
    required String route,
    VoidCallback? onTap,
  }) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      child: InkWell(
        onTap: onTap ?? () => Navigator.pushNamed(context, route),
        borderRadius: BorderRadius.circular(20),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [color.withOpacity(0.9), color],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: color.withOpacity(0.3),
                blurRadius: 8,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 44,
                  color: Colors.white,
                ),
                const SizedBox(height: 12),
                Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                  textAlign: TextAlign.center,
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: Colors.white.withOpacity(0.9),
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Enhanced Recent Activity Card
  Widget _buildRecentActivityCard({
    required String title,
    required String date,
    required String status,
    required Color statusColor,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            spreadRadius: 2,
            blurRadius: 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Container(
          height: 50,
          width: 50,
          decoration: BoxDecoration(
            color: statusColor.withOpacity(0.2),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            Icons.favorite_border,
            color: statusColor,
            size: 28,
          ),
        ),
        title: Text(
          title,
          style: GoogleFonts.poppins(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          date,
          style: GoogleFonts.poppins(
            fontSize: 14,
            color: Colors.grey[600],
          ),
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: statusColor.withOpacity(0.1),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            status,
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: statusColor,
            ),
          ),
        ),
      ),
    );
  }

  // Add this method to handle phone calls
  Future<void> _makePhoneCall(String phoneNumber) async {
    final Uri launchUri = Uri(
      scheme: 'tel',
      path: phoneNumber,
    );
    await launchUrl(launchUri);
  }

  // Add this method to show the emergency dialog
  void _showEmergencyDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Emergency Numbers',
                  style: GoogleFonts.poppins(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFFFF4C4C),
                  ),
                ),
                const SizedBox(height: 20),
                _buildEmergencyButton(
                  context,
                  'Ambulance',
                  '123',
                  Icons.local_hospital,
                ),
                const SizedBox(height: 12),
                _buildEmergencyButton(
                  context,
                  'Emergency Hotline',
                  '911',
                  Icons.emergency,
                ),
                const SizedBox(height: 12),
                _buildEmergencyButton(
                  context,
                  'Hospital',
                  '0123456789',
                  Icons.medical_services,
                ),
                const SizedBox(height: 20),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(
                    'Close',
                    style: GoogleFonts.poppins(
                      color: const Color.fromARGB(255, 41, 40, 40),
                      fontSize: 16,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildEmergencyButton(
    BuildContext context,
    String title,
    String number,
    IconData icon,
  ) {
    return Container(
      width: double.infinity,
      height: 60,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFFFF4C4C),
            const Color(0xFFFF4C4C).withOpacity(0.8),
          ],
        ),
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFF4C4C).withOpacity(0.3),
            spreadRadius: 1,
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ElevatedButton(
        onPressed: () => _makePhoneCall(number),
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Icon(icon, color: Colors.white),
                const SizedBox(width: 12),
                Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
            Text(
              number,
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SlideItem {
  final String image;
  final String text;
  final Color color;

  SlideItem({
    required this.image,
    required this.text,
    required this.color,
  });
}