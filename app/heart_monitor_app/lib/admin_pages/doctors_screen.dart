import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';

class DoctorsScreen extends StatelessWidget {
  const DoctorsScreen({super.key});

  // Fetch doctors info
  Future<List<Map<String, String>>> fetchDoctors() async {
    final doctorsSnapshot = await FirebaseFirestore.instance
        .collection('users')
        .where('role', isEqualTo: 'doctor') // Filter by doctors
        .get();

    List<Map<String, String>> doctorsInfo = [];
    for (var doc in doctorsSnapshot.docs) {
      doctorsInfo.add({
        'name': doc['name'] ?? 'N/A',
        'email': doc['email'] ?? 'N/A',
        'role': doc['role'] ?? 'N/A',
      });
    }
    return doctorsInfo;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, String>>>(
      future: fetchDoctors(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(child: Text('Error: ${snapshot.error}'));
        }

        if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return const Center(child: Text('No doctors found.'));
        }

        final doctors = snapshot.data!;
        return ListView.builder(
          itemCount: doctors.length,
          itemBuilder: (context, index) {
            final doctor = doctors[index];
            return ListTile(
              title: Text(doctor['name'] ?? 'N/A'),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Email: ${doctor['email']}'),
                  Text('Role: ${doctor['role']}'),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
