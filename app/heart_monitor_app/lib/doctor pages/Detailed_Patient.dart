import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'patient_analytics_page.dart';

class PatientDetailsPage extends StatelessWidget {
  final String userId;

  const PatientDetailsPage({super.key, required this.userId});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? const Color(0xFF2C2F33) : Colors.white;
    final textColor = isDark ? Colors.white : Colors.black87;
    final accentColor = Colors.blueAccent;
    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF23272A) : Colors.grey[100],
      appBar: AppBar(
        title: const Text(
          'Patient Details',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        centerTitle: true,
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Colors.blueAccent, Colors.purpleAccent],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(userId)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(
                color: Colors.blueAccent,
              ),
            );
          }

          if (!snapshot.hasData || !snapshot.data!.exists) {
            return const Center(
              child: Text(
                'Patient data not found',
                style: TextStyle(fontSize: 18, color: Colors.grey),
              ),
            );
          }

          final userData = snapshot.data!.data() as Map<String, dynamic>;
          final userName = userData['name'] ?? 'Unknown';
          final userEmail = userData['email'] ?? 'No email';
          final userAge = (userData['age'] ?? 'Unknown').toString();
          final userGender = userData['gender'] ?? 'Unknown';
          final userBloodType = userData['bloodType'] ?? 'N/A';
          final userPhone = userData['phone'] ?? 'No phone';
          final userNotes = userData['notes'] ?? 'No notes';
          final userPhoto = userData['profileImageUrl'] as String?;
          final userWeight = userData['weight']?.toString().isNotEmpty == true
              ? '${userData['weight']} kg'
              : 'N/A';
          final userHeight = userData['height']?.toString().isNotEmpty == true
              ? '${userData['height']} cm'
              : 'N/A';
          final userAllergies = userData['allergies']?.toString().isNotEmpty == true ? userData['allergies'].toString() : 'N/A';
          final userMedications = userData['medications']?.toString().isNotEmpty == true ? userData['medications'].toString() : 'N/A';
          final userMedicalHistory = userData['medicalHistory']?.toString().isNotEmpty == true ? userData['medicalHistory'].toString() : 'N/A';

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Patient Overview with Photo
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildSectionHeader("Patient Overview", accentColor),
                          Card(
                            color: cardColor,
                            elevation: 3,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(15),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(16.0),
                              child: Text(
                                userName,
                                style: TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.bold,
                                  color: accentColor,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (userPhoto != null && userPhoto.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(left: 12, top: 4),
                        child: CircleAvatar(
                          radius: 36,
                          backgroundImage: NetworkImage(userPhoto),
                          backgroundColor: Colors.grey[200],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                // Patient Information
                _buildSectionHeader("Patient Information", accentColor),
                Card(
                  color: cardColor,
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      children: [
                        _buildInfoRow("Age", userAge.isNotEmpty ? userAge : 'N/A', accentColor, textColor),
                        _buildInfoRow("Gender", userGender.isNotEmpty ? userGender : 'N/A', accentColor, textColor),
                        _buildInfoRow("Blood Type", userBloodType.isNotEmpty ? userBloodType : 'N/A', accentColor, textColor),
                        _buildInfoRow("Weight", userWeight, accentColor, textColor),
                        _buildInfoRow("Height", userHeight, accentColor, textColor),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                // Medical Card
                _buildSectionHeader("Medical Details", accentColor),
                Card(
                  color: cardColor,
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      children: [
                        _buildInfoRow("Allergies", userAllergies, accentColor, textColor),
                        _buildInfoRow("Medications", userMedications, accentColor, textColor),
                        _buildInfoRow("Medical History", userMedicalHistory, accentColor, textColor),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                // Contact Information
                _buildSectionHeader("Contact Information", accentColor),
                Card(
                  color: cardColor,
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      children: [
                        _buildInfoRow("Phone", userPhone, accentColor, textColor),
                        _buildInfoRow("Email", userEmail, accentColor, textColor),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                // Notes
                _buildSectionHeader("Notes", accentColor),
                Card(
                  color: cardColor,
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Text(
                      userNotes,
                      style: TextStyle(
                        fontSize: 16,
                        color: textColor,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                // View Report Analytics Button
                Center(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => PatientAnalyticsPage(userId: userId),
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accentColor,
                      padding: const EdgeInsets.symmetric(
                        vertical: 16,
                        horizontal: 32,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                      elevation: 5,
                      shadowColor: accentColor.withOpacity(0.3),
                    ),
                    icon: const Icon(Icons.analytics, color: Colors.white),
                    label: const Text(
                      "View Reports (Analytics)",
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // Helper method to build section headers
  Widget _buildSectionHeader(String title, Color accentColor) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12.0),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.bold,
          color: accentColor,
        ),
      ),
    );
  }

  // Helper method to build info rows
  Widget _buildInfoRow(String label, String value, Color accentColor, Color textColor) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        children: [
          Text(
            "$label: ",
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: accentColor,
            ),
          ),
          Text(
            value.isNotEmpty ? value : 'N/A',
            style: TextStyle(
              fontSize: 16,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }
}