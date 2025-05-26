import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';

class DoctorsScreen extends StatefulWidget {
  const DoctorsScreen({super.key});

  @override
  State<DoctorsScreen> createState() => _DoctorsScreenState();
}

class _DoctorsScreenState extends State<DoctorsScreen> with SingleTickerProviderStateMixin {
  late AnimationController _searchController;
  late Animation<double> _searchWidthAnimation;
  final TextEditingController _searchControllerText = TextEditingController();
  String _searchText = '';
  bool _showSearch = false;

  @override
  void initState() {
    super.initState();
    _searchController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _searchWidthAnimation = Tween<double>(begin: 48, end: 220).animate(CurvedAnimation(
      parent: _searchController,
      curve: Curves.easeInOut,
    ));
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchControllerText.dispose();
    super.dispose();
  }

  void _toggleSearch() {
    setState(() {
      if (_showSearch) {
        _searchController.reverse();
      } else {
        _searchController.forward();
      }
      _showSearch = !_showSearch;
    });
  }

  Future<void> _deleteDoctor(BuildContext context, String doctorId) async {
    try {
      // Delete doctor from users collection
      await FirebaseFirestore.instance
        .collection('users')
        .doc(doctorId)
        .delete();

      // Delete doctor from doctors collection
      await FirebaseFirestore.instance
        .collection('doctors')
        .doc(doctorId)
        .delete();

      // Remove doctor from all patients' assignedDoctor and assignedDoctorId fields
      final patientsSnapshot = await FirebaseFirestore.instance
        .collection('users')
        .where('role', isEqualTo: 'patient')
        .where('assignedDoctorId', isEqualTo: doctorId)
        .get();
      for (var patientDoc in patientsSnapshot.docs) {
        await patientDoc.reference.update({
          'assignedDoctor': null,
          'assignedDoctorId': null,
        });
      }

      // Delete all subcollections under the doctor (pendingPatients, acceptedPatients, etc.)
      final subcollections = ['pendingPatients', 'acceptedPatients'];
      for (var sub in subcollections) {
        final subSnap = await FirebaseFirestore.instance
          .collection('doctors')
          .doc(doctorId)
          .collection(sub)
          .get();
        for (var doc in subSnap.docs) {
          await doc.reference.delete();
        }
      }

      // Delete all appointments related to this doctor
      final appointmentsSnapshot = await FirebaseFirestore.instance
        .collection('appointments')
        .where('doctor_id', isEqualTo: doctorId)
        .get();
      for (var appointmentDoc in appointmentsSnapshot.docs) {
        await appointmentDoc.reference.delete();
      }

      // Delete all orders related to this doctor
      final ordersSnapshot = await FirebaseFirestore.instance
        .collection('orders')
        .where('doctor_id', isEqualTo: doctorId)
        .get();
      for (var orderDoc in ordersSnapshot.docs) {
        await orderDoc.reference.delete();
      }

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Doctor deleted successfully')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error deleting doctor: $e')),
        );
      }
    }
  }

  Future<void> _editDoctor(BuildContext context, String doctorId, Map<String, dynamic> currentData) async {
    final nameController = TextEditingController(text: currentData['name']);
    final emailController = TextEditingController(text: currentData['email']);
    final phoneController = TextEditingController(text: currentData['phone']);
    final specializationController = TextEditingController(text: currentData['specialization']);
    final experienceController = TextEditingController(text: currentData['experience']?.toString());
    
    return showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Edit Doctor'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildTextField(
                  controller: nameController,
                  label: 'Name',
                  icon: Icons.person,
                ),
                const SizedBox(height: 16),
                _buildTextField(
                  controller: emailController,
                  label: 'Email',
                  icon: Icons.email,
                  enabled: false,
                ),
                const SizedBox(height: 16),
                _buildTextField(
                  controller: phoneController,
                  label: 'Phone',
                  icon: Icons.phone,
                  keyboardType: TextInputType.phone,
                ),
                const SizedBox(height: 16),
                _buildTextField(
                  controller: specializationController,
                  label: 'Specialization',
                  icon: Icons.medical_services,
                ),
                const SizedBox(height: 16),
                _buildTextField(
                  controller: experienceController,
                  label: 'Years of Experience',
                  icon: Icons.work,
                  keyboardType: TextInputType.number,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                try {
                  await FirebaseFirestore.instance
                      .collection('users')
                      .doc(doctorId)
                      .update({
                    'name': nameController.text.trim(),
                    'phone': phoneController.text.trim(),
                    'specialization': specializationController.text.trim(),
                    'experience': int.tryParse(experienceController.text.trim()),
                  });

                  if (context.mounted) {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Doctor updated successfully')),
                    );
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Error updating doctor: $e')),
                    );
                  }
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFF4C4C),
                foregroundColor: Colors.white,
              ),
              child: const Text('Save'),
            ),
          ],
        );
      },
    ).then((_) {
      // Clean up controllers
      nameController.dispose();
      emailController.dispose();
      phoneController.dispose();
      specializationController.dispose();
      experienceController.dispose();
    });
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    bool enabled = true,
    TextInputType? keyboardType,
    String? hintText,
  }) {
    return TextField(
      controller: controller,
      decoration: InputDecoration(
        labelText: label,
        hintText: hintText,
        hintStyle: const TextStyle(
          color: Colors.grey,
          fontSize: 14,
          fontStyle: FontStyle.italic,
        ),
        prefixIcon: Icon(icon, color: const Color(0xFFFF4C4C)),
        border: const OutlineInputBorder(),
        enabled: enabled,
      ),
      keyboardType: keyboardType,
      enabled: enabled,
    );
    }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              '$label:',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: Color(0xFFFF4C4C),
              ),
            ),
          ),
          Expanded(
            child: Text(value),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .where('role', isEqualTo: 'doctor')
            .snapshots(),
        builder: (BuildContext context, AsyncSnapshot<QuerySnapshot> snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text('Error: ${snapshot.error}'));
        }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final doctors = snapshot.data?.docs ?? [];

          // Filter doctors by search text
          final filteredDoctors = _searchText.isEmpty
              ? doctors
              : doctors.where((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  final name = (data['name'] ?? '').toString().toLowerCase();
                  final email = (data['email'] ?? '').toString().toLowerCase();
                  final specialization = (data['specialization'] ?? '').toString().toLowerCase();
                  return name.contains(_searchText) || email.contains(_searchText) || specialization.contains(_searchText);
                }).toList();

          return Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Doctors',
                      style: GoogleFonts.orbitron(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF4C4C),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text(
                          '${doctors.length}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Center(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 350),
                    transitionBuilder: (child, animation) => FadeTransition(opacity: animation, child: child),
                    child: !_showSearch
                        ? Container(
                            key: const ValueKey('search_icon'),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: Color(0xFFFF4C4C), width: 2),
                            ),
                            child: IconButton(
                              icon: const Icon(Icons.search, color: Color(0xFFFF4C4C), size: 32),
                              onPressed: _toggleSearch,
                              splashRadius: 28,
                            ),
                          )
                        : Container(
                            key: const ValueKey('search_bar'),
                            width: 350,
                            height: 44,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(24),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black12,
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Row(
                              children: [
                                const SizedBox(width: 8),
                                const Icon(Icons.search, color: Color(0xFFFF4C4C)),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: TextField(
                                    controller: _searchControllerText,
                                    autofocus: true,
                                    decoration: const InputDecoration(
                                      hintText: 'Search...',
                                      border: InputBorder.none,
                                      contentPadding: EdgeInsets.symmetric(horizontal: 8),
                                    ),
                                    onChanged: (value) {
                                      setState(() {
                                        _searchText = value.trim().toLowerCase();
                                      });
                                    },
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.close, color: Color(0xFFFF4C4C)),
                                  onPressed: _toggleSearch,
                                ),
                              ],
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: ListView.builder(
                    itemCount: filteredDoctors.length,
                    itemBuilder: (context, index) {
                      final doctor = filteredDoctors[index];
                      final doctorData = doctor.data() as Map<String, dynamic>;
                      return Card(
                        margin: const EdgeInsets.only(bottom: 16),
                        elevation: 2,
                        child: ExpansionTile(
                          leading: const CircleAvatar(
                            backgroundColor: Color(0xFFFF4C4C),
                            child: Icon(Icons.medical_services, color: Colors.white),
                          ),
                          title: Text(
                            doctorData['name'] ?? 'No name',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(doctorData['email'] ?? 'No email'),
                          children: [
                            Padding(
                              padding: const EdgeInsets.all(16.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _buildInfoRow('Email', doctorData['email'] ?? 'N/A'),
                                  _buildInfoRow('Phone', doctorData['phone'] ?? 'N/A'),
                                  _buildInfoRow('Specialization', doctorData['specialization'] ?? 'N/A'),
                                  _buildInfoRow('Experience', '${doctorData['experience'] ?? 'N/A'} years'),
                                  const SizedBox(height: 16),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      ElevatedButton.icon(
                                        onPressed: () => _editDoctor(context, doctor.id, doctorData),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: Colors.blue,
                                          foregroundColor: Colors.white,
                                          padding: const EdgeInsets.symmetric(horizontal: 16),
                                        ),
                                        icon: const Icon(Icons.edit, color: Colors.white),
                                        label: const Text('Edit'),
                                      ),
                                      const SizedBox(width: 12),
                                      ElevatedButton.icon(
                                        onPressed: () {
                                          showDialog(
                                            context: context,
                                            builder: (BuildContext context) {
                                              return AlertDialog(
                                                title: const Text('Delete Doctor'),
                                                content: const Text(
                                                  'Are you sure you want to delete this doctor? This action cannot be undone.'
                                                ),
                                                actions: [
                                                  TextButton(
                                                    onPressed: () => Navigator.pop(context),
                                                    child: const Text('Cancel'),
                                                  ),
                                                  TextButton(
                                                    onPressed: () {
                                                      Navigator.pop(context);
                                                      _deleteDoctor(context, doctor.id);
                                                    },
                                                    style: TextButton.styleFrom(
                                                      foregroundColor: Colors.red,
                                                    ),
                                                    child: const Text('Delete'),
                                                  ),
                                                ],
                                              );
                                            },
                                          );
                                        },
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: Colors.red,
                                          foregroundColor: Colors.white,
                                          padding: const EdgeInsets.symmetric(horizontal: 16),
                                        ),
                                        icon: const Icon(Icons.delete, color: Colors.white),
                                        label: const Text('Delete'),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
