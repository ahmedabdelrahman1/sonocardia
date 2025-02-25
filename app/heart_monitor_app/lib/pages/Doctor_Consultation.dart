import 'package:flutter/material.dart';
import './Chat_Page.dart';  // Import the Chat Page
import './Appointment_Page.dart';  // Import the Appointment Page
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';

class DoctorConsultationPage extends StatefulWidget {
  const DoctorConsultationPage({super.key});

  @override
  _DoctorConsultationPageState createState() => _DoctorConsultationPageState();
}

class _DoctorConsultationPageState extends State<DoctorConsultationPage> {
  late final User? user;
  late final String patientId;
  Map<String, dynamic>? doctorInfo;
  bool _isLoading = true; // Track loading state

  @override
  void initState() {
    super.initState();
    user = FirebaseAuth.instance.currentUser;
    patientId = user?.uid ?? '';
    _fetchAssignedDoctorInfo();
  }

  // Fetch the assigned doctor's ID from Firestore
  Future<String?> _getAssignedDoctorId(String patientId) async {
    try {
      final patientSnapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(patientId)
          .get();

      if (patientSnapshot.exists) {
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

  // Fetch the assigned doctor's chat ID from Firestore
  Future<String?> _getAssignedDoctorChatId(String patientId) async {
    try {
      final patientSnapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(patientId)
          .get();

      if (patientSnapshot.exists) {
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

  // Fetch the assigned doctor's information
  Future<void> _fetchAssignedDoctorInfo() async {
    final doctorId = await _getAssignedDoctorId(patientId);
    if (doctorId != null) {
      final doctorSnapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(doctorId)
          .get();

      if (doctorSnapshot.exists) {
        setState(() {
          doctorInfo = doctorSnapshot.data() as Map<String, dynamic>?;
          _isLoading = false; // Data fetched, stop loading
        });
      }
    } else {
      setState(() {
        _isLoading = false; // No doctor found, stop loading
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: Text(
          'Doctor Consultation',
          style: GoogleFonts.orbitron(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.w600,
          ),
        ),
        backgroundColor: const Color(0xFF1A6A83),
        elevation: 0,
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator()) // Show loading indicator
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Doctor Card
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.grey.withOpacity(0.3),
                          spreadRadius: 2,
                          blurRadius: 5,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        children: [
                          const CircleAvatar(
                            radius: 50,
                            backgroundImage: AssetImage('assets/images/doctor1.jpg'), // Replace with actual doctor image
                          ),
                          const SizedBox(height: 16),
                          Text(
                            doctorInfo?['name'] != null
                                ? 'Dr. ${doctorInfo!['name']}' // Add "Dr." before the name
                                : 'No Doctor Assigned',
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w600,
                              fontFamily: 'Poppins',
                              color: Color(0xFF1A6A83),
                            ),
                          ),
                          Text(
                            doctorInfo?['specialty'] ?? 'Specialty Not Available',
                            style: TextStyle(
                              fontSize: 16,
                              fontFamily: 'Poppins',
                              color: Colors.grey[700],
                            ),
                          ),
                          const SizedBox(height: 16),
                          StreamBuilder<QuerySnapshot>(
                            stream: FirebaseFirestore.instance
                                .collection('users')
                                .where('role', isEqualTo: 'doctor')
                                .limit(1)
                                .snapshots(),
                            builder: (context, doctorSnapshot) {
                              if (doctorSnapshot.connectionState == ConnectionState.waiting) {
                                return const Center(child: CircularProgressIndicator());
                              }

                              final doctorId = doctorSnapshot.data?.docs.first.id;
                              final doctorData = doctorSnapshot.data?.docs.first.data() as Map<String, dynamic>?;
                              final experience = doctorData?['experience'] ?? 'N/A';

                              return StreamBuilder<QuerySnapshot>(
                                stream: FirebaseFirestore.instance
                                    .collection('users')
                                    .where('assignedDoctor', isEqualTo: doctorId)
                                    .snapshots(),
                                builder: (context, patientSnapshot) {
                                  if (patientSnapshot.connectionState == ConnectionState.waiting) {
                                    return const Center(child: CircularProgressIndicator());
                                  }

                                  final patientCount = patientSnapshot.data?.docs.length ?? 0;

                                  return Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                                    children: [
                                      _buildInfoColumn('Experience', '$experience'),
                                      _buildInfoColumn('Patients', '$patientCount'),
                                      _buildInfoColumn('Rating', '4.9'),
                                    ],
                                  );
                                },
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 30),

                  // Action Buttons
                  Column(
                    children: [
                      Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF1A6A83), Color(0xFF2E8BA1)],
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                          ),
                          borderRadius: BorderRadius.circular(15),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF1A6A83).withOpacity(0.3),
                              spreadRadius: 2,
                              blurRadius: 5,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => AppointmentPage(
                                  doctorName: doctorInfo?['name'] != null
                                      ? 'Dr. ${doctorInfo!['name']}' // Add "Dr." before the name
                                      : 'No Doctor Assigned',
                                  doctorSpecialty: doctorInfo?['specialty'] ?? 'Specialty Not Available',
                                  doctorImage: 'assets/images/doctor1.jpg',
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.calendar_today, size: 28, color: Colors.white),
                          label: const Text(
                            'Book Appointment',
                            style: TextStyle(
                              fontSize: 18,
                              fontFamily: 'Poppins',
                              fontWeight: FontWeight.w500,
                              color: Colors.white,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 20),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(15),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF1A6A83), Color(0xFF2E8BA1)],
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                          ),
                          borderRadius: BorderRadius.circular(15),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF1A6A83).withOpacity(0.3),
                              spreadRadius: 2,
                              blurRadius: 5,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: ElevatedButton.icon(
                          onPressed: () async {
                            final chatId = await _getAssignedDoctorChatId(patientId);
                            final recipientId = await _getAssignedDoctorId(patientId);
                            if (chatId != null && recipientId != null) {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => ChatPage(
                                    chatId: chatId,
                                    recipientName: 'Doctor',
                                    recipientId: recipientId,
                                  ),
                                ),
                              );
                            } else {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text("No assigned doctor found."),
                                ),
                              );
                            }
                          },
                          icon: const Icon(Icons.chat, size: 28, color: Colors.white),
                          label: const Text(
                            'Consult Now',
                            style: TextStyle(
                              fontSize: 18,
                              fontFamily: 'Poppins',
                              fontWeight: FontWeight.w500,
                              color: Colors.white,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 20),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(15),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
    );
  }

  // Helper method to build info columns
  Widget _buildInfoColumn(String title, String value) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            fontFamily: 'Poppins',
            color: Color(0xFF1A6A83),
          ),
        ),
        Text(
          title,
          style: TextStyle(
            fontSize: 14,
            fontFamily: 'Poppins',
            color: Colors.grey[700],
          ),
        ),
      ],
    );
  }
}