import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class UpdateAssignedDoctorPage extends StatefulWidget {
  final String userId;

  const UpdateAssignedDoctorPage({Key? key, required this.userId}) : super(key: key);

  @override
  _UpdateAssignedDoctorPageState createState() => _UpdateAssignedDoctorPageState();
}

class _UpdateAssignedDoctorPageState extends State<UpdateAssignedDoctorPage> {
  List<String> _doctors = [];
  String? _selectedDoctor;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _fetchDoctors();
  }

  Future<void> _fetchDoctors() async {
    try {
      final QuerySnapshot snapshot = await FirebaseFirestore.instance
          .collection('users')
          .where('role', isEqualTo: 'doctor')
          .get();

      setState(() {
        _doctors = snapshot.docs.map((doc) => doc['name'] as String).toList();
      });
    } catch (e) {
      print('Error fetching doctors: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error fetching doctors: $e')),
      );
    }
  }

  Future<void> _updateAssignedDoctor() async {
    if (_selectedDoctor == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a doctor.')),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      // Fetch the doctor's document ID based on their name
      final QuerySnapshot doctorSnapshot = await FirebaseFirestore.instance
          .collection('users')
          .where('name', isEqualTo: _selectedDoctor)
          .where('role', isEqualTo: 'doctor')
          .get();

      if (doctorSnapshot.docs.isNotEmpty) {
        final String doctorId = doctorSnapshot.docs.first.id;

        // Fetch the current user's data from Firestore
        final DocumentSnapshot userDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(widget.userId)
            .get();

        if (userDoc.exists) {
          final String name = userDoc['name'];
          final String email = userDoc['email'];
          final String phone = userDoc['phone'];
          final String gender = userDoc['gender'];

          // Update the user's assigned doctor and status in Firestore
          await FirebaseFirestore.instance.collection('users').doc(widget.userId).update({
            'assignedDoctor': _selectedDoctor,
            'status': 'pending',
          });

          // Add the user to the doctor's pending list with additional fields
          await FirebaseFirestore.instance
              .collection('doctors')
              .doc(doctorId)
              .collection('pendingPatients')
              .doc(widget.userId)
              .set({
            'name': name,
            'email': email,
            'phone': phone,
            'gender': gender,
            'status': 'pending',
            'createdAt': Timestamp.now(),
          });

          // Navigate to the home page after successful update
          Navigator.pushReplacementNamed(context, '/home');
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('User document not found.')),
          );
        }
      }
    } catch (e) {
      print('Error: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('An error occurred: $e')),
      );
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Update Assigned Doctor'),
        backgroundColor: Colors.redAccent,
        elevation: 0,
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            const Text(
              "Please select a new doctor",
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 20),
            DropdownButtonFormField<String>(
              value: _selectedDoctor,
              items: _doctors
                  .map((doctor) => DropdownMenuItem<String>(
                        value: doctor,
                        child: Text(doctor),
                      ))
                  .toList(),
              onChanged: (value) {
                setState(() {
                  _selectedDoctor = value;
                });
              },
              decoration: InputDecoration(
                filled: true,
                fillColor: Colors.grey[100],
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
              hint: const Text('Select a doctor'),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _isLoading ? null : _updateAssignedDoctor,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: _isLoading
                  ? const CircularProgressIndicator(color: Colors.white)
                  : const Text(
                      'Update Doctor',
                      style: TextStyle(fontSize: 18, color: Colors.white),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}