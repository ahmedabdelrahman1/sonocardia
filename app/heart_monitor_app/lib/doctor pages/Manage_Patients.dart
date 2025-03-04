import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:uuid/uuid.dart'; // For generating unique chat IDs
import 'package:google_fonts/google_fonts.dart';

class ManagePatientsPage extends StatelessWidget {
  const ManagePatientsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final User? user = FirebaseAuth.instance.currentUser;
    final String doctorId = user?.uid ?? '';

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Manage Patients',
          style: GoogleFonts.orbitron(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        backgroundColor: Color(0xFF4CAF50),
        elevation: 0,
        centerTitle: true,
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF4CAF50).withOpacity(0.1), Colors.white],
          ),
        ),
        child: StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('doctors')
              .doc(doctorId)
              .collection('pendingPatients')
              .snapshots(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(
                  color: Color(0xFF4CAF50),
                ),
              );
            }

            if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.person_search,
                      size: 64,
                      color: Colors.grey[400],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'No pending patients',
                      style: TextStyle(
                        fontSize: 18,
                        color: Colors.grey[600],
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              );
            }

            final pendingPatients = snapshot.data!.docs;

            return ListView.builder(
              padding: const EdgeInsets.all(16.0),
              itemCount: pendingPatients.length,
              itemBuilder: (context, index) {
                final patient = pendingPatients[index];
                final patientId = patient.id;
                final patientName = patient['name'];
                final patientEmail = patient['email'];

                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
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
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                    leading: CircleAvatar(
                      backgroundColor: Color(0xFF4CAF50).withOpacity(0.1),
                      child: Text(
                        patientName[0].toUpperCase(),
                        style: TextStyle(
                          color: Color(0xFF4CAF50),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    title: Text(
                      patientName,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 4),
                        Text(
                          patientEmail,
                          style: TextStyle(
                            color: Colors.grey[600],
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        MaterialButton(
                          onPressed: () async {
                            await _handlePatientStatus(
                              context,
                              doctorId,
                              patientId,
                              patientName,
                              'accepted',
                            );
                          },
                          color: Color(0xFF4CAF50),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'Accept',
                            style: TextStyle(color: Colors.white),
                          ),
                        ),
                        const SizedBox(width: 8),
                        MaterialButton(
                          onPressed: () async {
                            await _handlePatientStatus(
                              context,
                              doctorId,
                              patientId,
                              patientName,
                              'rejected',
                            );
                          },
                          color: Colors.red[400],
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'Reject',
                            style: TextStyle(color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  Future<void> _handlePatientStatus(
    BuildContext context,
    String doctorId,
    String patientId,
    String patientName,
    String status,
  ) async {
    try {
      if (status == 'accepted') {
        // Step 1: Fetch the patient data from pendingPatients
        final patientData = await FirebaseFirestore.instance
            .collection('doctors')
            .doc(doctorId)
            .collection('pendingPatients')
            .doc(patientId)
            .get();

        if (patientData.exists) {
          // Step 2: Generate a unique chat ID
          final String chatId = const Uuid().v4();

          // Step 3: Fetch doctor details (name)
          final doctorSnapshot = await FirebaseFirestore.instance
              .collection('users')
              .doc(doctorId)
              .get();
          final doctorName = doctorSnapshot.data()?['name'] ?? '';

          // Step 4: Update the patient's record in the `users` collection
          await FirebaseFirestore.instance.collection('users').doc(patientId).update({
            'status': 'accepted',
            'doctorId': doctorId,
            'chatId': chatId, // Add the chatId for patient access
          });

          // Step 5: Create a chat session in the `chats` collection
          await FirebaseFirestore.instance.collection('chats').doc(chatId).set({
            'doctorId': doctorId,
            'patientId': patientId,
            'doctorName': doctorName, // Add the doctor's name
            'patientName': patientName,
            'createdAt': FieldValue.serverTimestamp(),
          });

          // Step 6: Move the patient to the `acceptedPatients` subcollection
          await FirebaseFirestore.instance
              .collection('doctors')
              .doc(doctorId)
              .collection('acceptedPatients')
              .doc(patientId)
              .set({
            ...patientData.data()!,
            'chatId': chatId, // Add the chatId to the patient's record
          });

          // Step 7: Remove the patient from the `pendingPatients` subcollection
          await FirebaseFirestore.instance
              .collection('doctors')
              .doc(doctorId)
              .collection('pendingPatients')
              .doc(patientId)
              .delete();

          // Step 8: Update the number of accepted patients in the `users` collection
          final doctorRef = FirebaseFirestore.instance.collection('users').doc(doctorId);
          await FirebaseFirestore.instance.runTransaction((transaction) async {
            final doctorDoc = await transaction.get(doctorRef);
            if (doctorDoc.exists) {
              final currentCount = doctorDoc.data()?['acceptedPatientsCount'] ?? 0;
              transaction.update(doctorRef, {'acceptedPatientsCount': currentCount + 1});
            }
          });

          // Step 9: Provide feedback to the doctor
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('$patientName accepted.')),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Patient data not found!')),
          );
        }
      } else if (status == 'rejected') {
        // Step 10: Update patient status to 'rejected' in the `users` collection
        await FirebaseFirestore.instance.collection('users').doc(patientId).update({
          'status': 'rejected',
        });

        // Step 11: Remove the patient from the `pendingPatients` subcollection
        await FirebaseFirestore.instance
            .collection('doctors')
            .doc(doctorId)
            .collection('pendingPatients')
            .doc(patientId)
            .delete();

        // Step 12: Provide feedback to the doctor
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$patientName rejected.')),
        );
      }
    } catch (e) {
      print('Error handling patient status: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }
}