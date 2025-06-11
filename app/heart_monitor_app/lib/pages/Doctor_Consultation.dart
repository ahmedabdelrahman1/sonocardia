import 'package:flutter/material.dart';
import './Chat_Page.dart'; // Import the Chat Page
import './Appointment_Page.dart'; // Import the Appointment Page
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
  int _acceptedPatientsCount = 0; // Track the number of accepted patients
  double _averageRating = 0.0; // Track the average rating of the doctor
  double _userRating = 0.0; // Track the user's rating (if any)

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

  // Fetch the assigned doctor's information, acceptedPatientsCount, average rating, and user's rating
  Future<void> _fetchAssignedDoctorInfo() async {
    final doctorId = await _getAssignedDoctorId(patientId);
    if (doctorId != null) {
      final doctorSnapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(doctorId)
          .get();

      if (doctorSnapshot.exists) {
        // Fetch doctor info
        setState(() {
          // ignore: unnecessary_cast
          doctorInfo = doctorSnapshot.data() as Map<String, dynamic>?;
          _acceptedPatientsCount = doctorInfo?['acceptedPatientsCount'] ?? 0;
        });

        // Fetch and calculate the average rating
        final ratingsSnapshot = await FirebaseFirestore.instance
            .collection('users')
            .doc(doctorId)
            .collection('ratings')
            .get();

        double totalRating = 0.0;
        int ratingCount = 0;

        for (var doc in ratingsSnapshot.docs) {
          totalRating += doc['rating'];
          ratingCount++;
        }

        // Fetch the user's rating (if any)
        final userRatingQuery = await FirebaseFirestore.instance
            .collection('users')
            .doc(doctorId)
            .collection('ratings')
            .where('patientId', isEqualTo: patientId)
            .get();

        double userRating = 0.0;
        if (userRatingQuery.docs.isNotEmpty) {
          userRating = userRatingQuery.docs.first['rating'];
        }

        setState(() {
          _averageRating = ratingCount > 0 ? totalRating / ratingCount : 0.0;
          _userRating = userRating;
          _isLoading = false; // Data fetched, stop loading
        });
      }
    } else {
      setState(() {
        _isLoading = false; // No doctor found, stop loading
      });
    }
  }

  // Show a dialog to rate the doctor using stars
  Future<void> _showRatingDialog() async {
    int tempSelectedRating =
        _userRating.round(); // Pre-select the user's rating (if any)

    await showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: const Text('Rate Your Doctor'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Please rate your doctor:'),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(5, (index) {
                      return IconButton(
                        icon: Icon(
                          index < tempSelectedRating
                              ? Icons.star
                              : Icons.star_border,
                          color: Colors.amber,
                          size: 40,
                        ),
                        onPressed: () {
                          setState(() {
                            tempSelectedRating = index + 1;
                          });
                        },
                      );
                    }),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.pop(context);
                  },
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () async {
                    if (tempSelectedRating > 0) {
                      await _saveRating(tempSelectedRating.toDouble());
                      Navigator.pop(context);
                    }
                  },
                  child: const Text('Submit'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // Save the rating to Firestore
  Future<void> _saveRating(double rating) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('You must be logged in to rate your doctor.')),
      );
      return;
    }

    final doctorId = await _getAssignedDoctorId(patientId);
    if (doctorId != null) {
      // Check if the patient has already rated the doctor
      final existingRatingQuery = await FirebaseFirestore.instance
          .collection('users')
          .doc(doctorId)
          .collection('ratings')
          .where('patientId', isEqualTo: patientId)
          .get();

      if (existingRatingQuery.docs.isNotEmpty) {
        // Update the existing rating
        final existingRatingId = existingRatingQuery.docs.first.id;
        await FirebaseFirestore.instance
            .collection('users')
            .doc(doctorId)
            .collection('ratings')
            .doc(existingRatingId)
            .update({
          'rating': rating,
          'timestamp': FieldValue.serverTimestamp(),
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Your rating has been updated.')),
        );
      } else {
        // Create a new rating
        await FirebaseFirestore.instance
            .collection('users')
            .doc(doctorId)
            .collection('ratings')
            .add({
          'rating': rating,
          'patientId': patientId,
          'timestamp': FieldValue.serverTimestamp(),
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Thank you for rating your doctor!')),
        );
      }

      // Recalculate the average rating and fetch the user's rating
      await _fetchAssignedDoctorInfo();
    }
  }

  // Build a row of stars for the user's rating
  Widget _buildUserRatingStars(double rating) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(5, (index) {
        return Icon(
          index < rating.round() ? Icons.star : Icons.star_border,
          color: Colors.amber,
          size: 24,
        );
      }),
    );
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
          ? const Center(
              child: CircularProgressIndicator()) // Show loading indicator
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
                          CircleAvatar(
                            radius: 50,
                            backgroundColor: const Color(0xFF1A6A83),
                            child: Text(
                              doctorInfo?['name'] != null 
                                  ? doctorInfo!['name'][0].toUpperCase()
                                  : '?',
                              style: const TextStyle(
                                fontSize: 40,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                                fontFamily: 'Poppins',
                              ),
                            ),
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
                            doctorInfo?['specialty'] ??
                                'Specialty Not Available',
                            style: TextStyle(
                              fontSize: 16,
                              fontFamily: 'Poppins',
                              color: Colors.grey[700],
                            ),
                          ),
                          const SizedBox(height: 16),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              _buildInfoColumn('Experience',
                                  '${doctorInfo?['experience'] ?? 'N/A'}'),
                              _buildInfoColumn('Patients',
                                  '$_acceptedPatientsCount'), // Display acceptedPatientsCount
                              _buildInfoColumn('Rating',
                                  '${_averageRating.toStringAsFixed(1)}'), // Display average rating
                            ],
                          ),
                          const SizedBox(height: 16),
                          // Display the user's rating stars (zero stars if unrated)
                          _buildUserRatingStars(_userRating),
                          const SizedBox(height: 16),
                          ElevatedButton(
                            onPressed: _showRatingDialog,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF1A6A83),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: const Text(
                              'Rate Your Doctor',
                              style: TextStyle(
                                fontSize: 16,
                                color: Colors.white,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 30),

                  // Action Buttons
                  Column(
                    children: [
                      // Book Appointment Button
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
                                  doctorSpecialty: doctorInfo?['specialty'] ??
                                      'Specialty Not Available',
                                  doctorImage: 'assets/images/doctor1.jpg',
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.calendar_today,
                              size: 28, color: Colors.white),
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
                      // Consult Now Button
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
                            final chatId =
                                await _getAssignedDoctorChatId(patientId);
                            final recipientId =
                                await _getAssignedDoctorId(patientId);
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
                          icon: const Icon(Icons.chat,
                              size: 28, color: Colors.white),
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
