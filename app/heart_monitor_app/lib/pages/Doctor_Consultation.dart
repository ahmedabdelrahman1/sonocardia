import 'package:flutter/material.dart';
import './Chat_Page.dart';  // Add this import
import './Appointment_Page.dart';  // Add this import
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
// Import the Chat Page

class DoctorConsultationPage extends StatefulWidget {
  const DoctorConsultationPage({super.key});

  @override
  _DoctorConsultationPageState createState() => _DoctorConsultationPageState();
}

class _DoctorConsultationPageState extends State<DoctorConsultationPage> {
    late final User? user;
    late final String patientId;

    @override
    void initState() {
      super.initState();
      user = FirebaseAuth.instance.currentUser;
      patientId = user?.uid ?? '';
    }

   // Fetch the assigned doctor's chat ID from Firestore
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
        backgroundColor: Color(0xFF1A6A83),
        elevation: 0,
        centerTitle: true,
      ),
      body: SingleChildScrollView(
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
                    const Text(
                      'Dr. Sarah Johnson',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w600,
                        fontFamily: 'Poppins',
                        color: Color(0xFF1A6A83),
                      ),
                    ),
                    Text(
                      'Cardiologist',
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
                            doctorName: 'Dr. Sarah Johnson',
                            doctorSpecialty: 'Cardiologist',
                            doctorImage: 'assets/images/doctor1.jpg',
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.calendar_today, size: 28, color: Colors.white,),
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
                    icon: const Icon(Icons.chat, size: 28, color: Colors.white,),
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

  Widget _buildTimeSlots() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        '09:00 AM',
        '10:00 AM',
        '11:00 AM',
        '02:00 PM',
        '03:00 PM',
        '04:00 PM',
      ].map((time) => _buildTimeSlot(time)).toList(),
    );
  }

  Widget _buildTimeSlot(String time) {
    return InkWell(
      onTap: () {
        // Add time slot selection logic
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        decoration: BoxDecoration(
          border: Border.all(color: Color(0xFF1A6A83)),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          time,
          style: const TextStyle(
            color: Color(0xFF1A6A83),
            fontWeight: FontWeight.w600,
            fontFamily: 'Poppins',
            fontSize: 14,
          ),
        ),
      ),
    );
  }
}