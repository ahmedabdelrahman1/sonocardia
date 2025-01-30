import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:uuid/uuid.dart'; // For generating unique chat IDs

class ManagePatientsPage extends StatelessWidget {
  const ManagePatientsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final User? user = FirebaseAuth.instance.currentUser;
    final String doctorId = user?.uid ?? '';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Manage Patients'),
        backgroundColor: Colors.greenAccent,
        centerTitle: true,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('doctors')
            .doc(doctorId)
            .collection('pendingPatients')
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text('No pending patients.'));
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

              return Card(
                elevation: 3,
                margin: const EdgeInsets.only(bottom: 16),
                child: ListTile(
                  title: Text(patientName),
                  subtitle: Text(patientEmail),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon:
                            const Icon(Icons.check_circle, color: Colors.green),
                        onPressed: () async {
                          await _handlePatientStatus(
                            context,
                            doctorId,
                            patientId,
                            patientName,
                            'accepted',
                          );
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('$patientName accepted.')),
                          );
                        },
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        onPressed: () async {
                          await _handlePatientStatus(
                            context,
                            doctorId,
                            patientId,
                            patientName,
                            'rejected',
                          );
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('$patientName rejected.')),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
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

        // Step 8: Provide feedback to the doctor
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$patientName accepted.')),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Patient data not found!')),
        );
      }
    } else if (status == 'rejected') {
      // Step 9: Update patient status to 'rejected' in the `users` collection
      await FirebaseFirestore.instance.collection('users').doc(patientId).update({
        'status': 'rejected',
      });

      // Step 10: Remove the patient from the `pendingPatients` subcollection
      await FirebaseFirestore.instance
          .collection('doctors')
          .doc(doctorId)
          .collection('pendingPatients')
          .doc(patientId)
          .delete();

      // Step 11: Provide feedback to the doctor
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
