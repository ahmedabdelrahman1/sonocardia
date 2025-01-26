import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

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
                        icon: const Icon(Icons.check_circle, color: Colors.green),
                        onPressed: () async {
                          await _handlePatientStatus(context, patientId, 'accepted');
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('$patientName accepted.')),
                          );
                        },
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        onPressed: () async {
                          await _handlePatientStatus(context, patientId, 'rejected');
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

  Future<void> _handlePatientStatus(BuildContext context, String patientId, String status) async {
    final User? user = FirebaseAuth.instance.currentUser;
    final String doctorId = user?.uid ?? '';

    try {
      // Step 1: Update the patient's status in the users collection
      print('Updating patient status in users collection...');
      await FirebaseFirestore.instance
          .collection('users')
          .doc(patientId)
          .update({'status': status});
      print('Patient status updated in users collection.');

      if (status == 'accepted') {
        // Step 2: Fetch the patient data from pendingPatients
        print('Fetching patient data from pendingPatients...');
        final patientData = await FirebaseFirestore.instance
            .collection('doctors')
            .doc(doctorId)
            .collection('pendingPatients')
            .doc(patientId)
            .get();

        if (patientData.exists) {
          // Step 3: Move the patient to the acceptedPatients subcollection
          print('Moving patient to acceptedPatients...');
          await FirebaseFirestore.instance
              .collection('doctors')
              .doc(doctorId)
              .collection('acceptedPatients')
              .doc(patientId)
              .set(patientData.data()!);
          print('Patient moved to acceptedPatients.');
        } else {
          print('Patient data not found in pendingPatients.');
        }
      }

      // Step 4: Remove the patient from the pendingPatients subcollection
      print('Removing patient from pendingPatients...');
      await FirebaseFirestore.instance
          .collection('doctors')
          .doc(doctorId)
          .collection('pendingPatients')
          .doc(patientId)
          .delete();
      print('Patient removed from pendingPatients.');
    } catch (e) {
      print('Error handling patient status: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }
}