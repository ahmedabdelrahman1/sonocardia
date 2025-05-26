import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter/services.dart';

class PatientsScreen extends StatefulWidget {
  const PatientsScreen({super.key});

  @override
  State<PatientsScreen> createState() => _PatientsScreenState();
}

class _PatientsScreenState extends State<PatientsScreen> with SingleTickerProviderStateMixin {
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

  Future<void> _deletePatient(BuildContext context, String patientId) async {
    try {
      // Delete patient from users collection
      await FirebaseFirestore.instance
          .collection('users')
          .doc(patientId)
          .delete();

      // Remove patient from all doctors' pendingPatients and acceptedPatients subcollections
      final doctorsSnapshot = await FirebaseFirestore.instance
          .collection('users')
          .where('role', isEqualTo: 'doctor')
          .get();
      for (var doctorDoc in doctorsSnapshot.docs) {
        final doctorId = doctorDoc.id;
        // Remove from pendingPatients
        await FirebaseFirestore.instance
            .collection('doctors')
            .doc(doctorId)
            .collection('pendingPatients')
            .doc(patientId)
            .delete()
            .catchError((_) {});
        // Remove from acceptedPatients
        await FirebaseFirestore.instance
            .collection('doctors')
            .doc(doctorId)
            .collection('acceptedPatients')
            .doc(patientId)
            .delete()
            .catchError((_) {});
      }

      // Delete all appointments related to this patient
      final appointmentsSnapshot = await FirebaseFirestore.instance
          .collection('appointments')
          .where('user_id', isEqualTo: patientId)
          .get();
      for (var appointmentDoc in appointmentsSnapshot.docs) {
        await appointmentDoc.reference.delete();
      }

      // Delete all orders related to this patient
      final ordersSnapshot = await FirebaseFirestore.instance
          .collection('orders')
          .where('user_id', isEqualTo: patientId)
          .get();
      for (var orderDoc in ordersSnapshot.docs) {
        await orderDoc.reference.delete();
      }

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Patient deleted successfully')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error deleting patient: $e')),
        );
      }
    }
  }

  Future<void> _editPatient(BuildContext context, String patientId, Map<String, dynamic> currentData) async {
    final nameController = TextEditingController(text: currentData['name']);
    final emailController = TextEditingController(text: currentData['email']);
    final ageController = TextEditingController(text: currentData['age']?.toString());
    final phoneController = TextEditingController(text: currentData['phone']);
    final addressController = TextEditingController(text: currentData['address']);
    
    String? selectedDoctor = currentData['assignedDoctorId'];

    // Fetch available doctors
    final doctorsSnapshot = await FirebaseFirestore.instance
        .collection('users')
        .where('role', isEqualTo: 'doctor')
        .get();

    final doctors = doctorsSnapshot.docs
        .map((doc) => {
          'id': doc.id.toString(),
          'name': (doc.data()['name'] as String?) ?? 'Unknown',
        })
        .where((doc) => doc['id'] != null && doc['id']!.isNotEmpty)
        .toList();

    // If the assigned doctor is not in the list, set selectedDoctor to null
    if (!doctors.any((doc) => doc['id'] == selectedDoctor)) {
      selectedDoctor = null;
    }

    return showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder( // Use StatefulBuilder to update dropdown state
          builder: (context, setState) {
            return AlertDialog(
              title: const Text('Edit Patient'),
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
                      controller: ageController,
                      label: 'Age',
                      icon: Icons.calendar_today,
                      keyboardType: TextInputType.number,
                      hintText: 'Enter age (e.g., 25)',
                    ),
                    const SizedBox(height: 16),
                    _buildTextField(
                      controller: phoneController,
                      label: 'Phone',
                      icon: Icons.phone,
                      keyboardType: TextInputType.phone,
                      hintText: 'Enter phone number (e.g., +1234567890)',
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(15),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _buildTextField(
                      controller: addressController,
                      label: 'Address',
                      icon: Icons.location_on,
                    ),
                    const SizedBox(height: 16),
                    // Dropdown for doctors
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.medical_services, color: Color(0xFFFF4C4C)),
                          const SizedBox(width: 12),
                          Expanded(
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                value: doctors.any((doc) => doc['id'] == selectedDoctor) ? selectedDoctor : null,
                                hint: const Text('Select Doctor'),
                                isExpanded: true,
                                items: doctors.map((doctor) {
                                  return DropdownMenuItem<String>(
                                    value: doctor['id']!,
                                    child: Text(doctor['name']!),
                                  );
                                }).toList(),
                                onChanged: (String? newValue) {
                                  setState(() {
                                    selectedDoctor = newValue;
                                  });
                                },
                              ),
                            ),
                          ),
                        ],
                      ),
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
                      // Get previous assigned doctor ID before update
                      final prevPatientDoc = await FirebaseFirestore.instance
                        .collection('users')
                        .doc(patientId)
                        .get();
                      final prevAssignedDoctorId = prevPatientDoc.data()?['assignedDoctorId'];

                      await FirebaseFirestore.instance
                          .collection('users')
                          .doc(patientId)
                          .update({
                        'name': nameController.text.trim(),
                        'age': int.tryParse(ageController.text.trim()),
                        'phone': phoneController.text.trim(),
                        'address': addressController.text.trim(),
                        'assignedDoctor': doctors.firstWhere((doc) => doc['id'] == selectedDoctor, orElse: () => {'name': ''})['name'],
                        'assignedDoctorId': selectedDoctor,
                      });

                      // If assigned doctor changed, update pendingPatients subcollections
                      if (selectedDoctor != null && selectedDoctor != prevAssignedDoctorId) {
                        // Remove from previous doctor's pendingPatients
                        if (prevAssignedDoctorId != null && prevAssignedDoctorId != '') {
                          await FirebaseFirestore.instance
                            .collection('doctors')
                            .doc(prevAssignedDoctorId)
                            .collection('pendingPatients')
                            .doc(patientId)
                            .delete()
                            .catchError((_) {});
                        }
                        // Add to new doctor's pendingPatients
                        await FirebaseFirestore.instance
                          .collection('doctors')
                          .doc(selectedDoctor)
                          .collection('pendingPatients')
                          .doc(patientId)
                          .set({
                            'name': nameController.text.trim(),
                            'email': emailController.text.trim(),
                            'phone': phoneController.text.trim(),
                            'gender': currentData['gender'] ?? '',
                            'status': 'pending',
                            'createdAt': Timestamp.now(),
                          });
                      }

                      if (context.mounted) {
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Patient updated successfully')),
                        );
                      }
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Error updating patient: $e')),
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
        );
      },
    ).then((_) {
      // Clean up controllers
      nameController.dispose();
      emailController.dispose();
      ageController.dispose();
      phoneController.dispose();
      addressController.dispose();
    });
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    bool enabled = true,
    TextInputType? keyboardType,
    String? hintText,
    List<TextInputFormatter>? inputFormatters,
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
      inputFormatters: inputFormatters,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .where('role', isEqualTo: 'patient')
            .snapshots(),
        builder: (BuildContext context, AsyncSnapshot<QuerySnapshot> snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final patients = snapshot.data?.docs ?? [];

          // Filter patients by search text
          final filteredPatients = _searchText.isEmpty
              ? patients
              : patients.where((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  final name = (data['name'] ?? '').toString().toLowerCase();
                  final email = (data['email'] ?? '').toString().toLowerCase();
                  final assignedDoctor = (data['assignedDoctor'] ?? '').toString().toLowerCase();
                  return name.contains(_searchText) || email.contains(_searchText) || assignedDoctor.contains(_searchText);
                }).toList();

          return Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Patients',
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
                          '${patients.length}',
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
                    itemCount: filteredPatients.length,
                    itemBuilder: (context, index) {
                      final patient = filteredPatients[index];
                      final patientData = patient.data() as Map<String, dynamic>;
                      
                      return Card(
                        margin: const EdgeInsets.only(bottom: 16),
                        elevation: 2,
                        child: ExpansionTile(
                          leading: const CircleAvatar(
                            backgroundColor: Color(0xFFFF4C4C),
                            child: Icon(Icons.person, color: Colors.white),
                          ),
                          title: Text(
                            patientData['name'] ?? 'No name',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(patientData['email'] ?? 'No email'),
                          children: [
                            Padding(
                              padding: const EdgeInsets.all(16.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _buildInfoRow('Age', patientData['age']?.toString() ?? 'N/A'),
                                  _buildInfoRow('Gender', patientData['gender'] ?? 'N/A'),
                                  _buildInfoRow('Phone', patientData['phone'] ?? 'N/A'),
                                  _buildInfoRow('Address', patientData['address'] ?? 'N/A'),
                                  _buildInfoRow('Assigned Doctor', patientData['assignedDoctor'] ?? 'None'),
                                  _buildInfoRow('Status', ''),
                                  _buildStatusChip(patientData['status'] ?? 'Pending'),
                                  const SizedBox(height: 16),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      ElevatedButton.icon(
                                        onPressed: () => _editPatient(context, patient.id, patientData),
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
                                                title: const Text('Delete Patient'),
                                                content: const Text(
                                                  'Are you sure you want to delete this patient? This action cannot be undone.'
                                                ),
                                                actions: [
                                                  TextButton(
                                                    onPressed: () => Navigator.pop(context),
                                                    child: const Text('Cancel'),
                                                  ),
                                                  TextButton(
                                                    onPressed: () {
                                                      Navigator.pop(context);
                                                      _deletePatient(context, patient.id);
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

  Widget _buildStatusChip(String status) {
    Color chipColor;
    switch (status.toLowerCase()) {
      case 'accepted':
        chipColor = Colors.green;
        break;
      case 'refused':

        chipColor = Colors.red;
        break;
      case 'pending':
        chipColor = Colors.orange;
        break;
      default:
        chipColor = Colors.grey;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: chipColor.withOpacity(0.1),
        border: Border.all(color: chipColor, width: 1.5),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status,
        style: TextStyle(
          color: chipColor,
          fontWeight: FontWeight.bold,
          fontSize: 14,
        ),
      ),
    );
  }
}