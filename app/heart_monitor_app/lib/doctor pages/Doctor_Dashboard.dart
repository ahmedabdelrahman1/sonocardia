import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class DoctorDashboardPage extends StatelessWidget {
  const DoctorDashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    final User? user = FirebaseAuth.instance.currentUser;
    final String doctorId = user?.uid ?? '';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Doctor Dashboard'),
        backgroundColor: Colors.blueAccent,
        elevation: 0,
        automaticallyImplyLeading: false,
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () {
              Navigator.pushNamedAndRemoveUntil(
                  context, '/login', (route) => false);
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Dashboard Header
              _buildDashboardHeader(context, doctorId),
              const SizedBox(height: 30),

              // Section Title
              const Text(
                "Patient Consultations",
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),

              // Patient Cards
              _buildPatientCard(
                context,
                name: "John Doe",
                description: "Experiencing irregular heartbeats.",
                status: "Pending",
              ),
              _buildPatientCard(
                context,
                name: "Jane Smith",
                description: "Mild chest pain after exercise.",
                status: "In Progress",
              ),
              _buildPatientCard(
                context,
                name: "Alice Johnson",
                description: "Reports dizziness and fatigue.",
                status: "Completed",
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Dashboard Header Widget
  Widget _buildDashboardHeader(BuildContext context, String doctorId) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('doctors')
          .doc(doctorId)
          .collection('pendingPatients')
          .snapshots(),
      builder: (context, snapshot) {
        final pendingCount = snapshot.hasData ? snapshot.data!.docs.length : 0;

        return StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('doctors')
              .doc(doctorId)
              .collection('acceptedPatients')
              .snapshots(),
          builder: (context, snapshot) {
            final acceptedCount = snapshot.hasData ? snapshot.data!.docs.length : 0;

            return Card(
              elevation: 3,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Row(
                  children: [
                    Expanded(
                      child: _buildMetric(
                        context,
                        title: "Total Patients",
                        value: (acceptedCount).toString(),
                        color: Colors.greenAccent,
                        route: '/doctorsPatients',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildMetric(
                        context,
                        title: "Pending Patients",
                        value: pendingCount.toString(),
                        color: Colors.redAccent,
                        route: '/managePatients',
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // Metric Card
  Widget _buildMetric(
    BuildContext context, {
    required String title,
    required String value,
    required Color color,
    String? route,
  }) {
    return GestureDetector(
      onTap: route != null
          ? () {
              Navigator.pushNamed(context, route);
            }
          : null,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            child: Text(
              value,
              style: TextStyle(
                  fontSize: 24, fontWeight: FontWeight.bold, color: color),
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            child: Text(
              title,
              style: const TextStyle(fontSize: 14, color: Colors.black54),
            ),
          ),
        ],
      ),
    );
  }

  // Patient Card Widget
  Widget _buildPatientCard(
    BuildContext context, {
    required String name,
    required String description,
    required String status,
  }) {
    return Card(
      elevation: 3,
      margin: const EdgeInsets.only(bottom: 16),
      child: ListTile(
        title: Text(name),
        subtitle: Text(description),
        trailing: Text(
          status,
          style: TextStyle(
            color: status == "Pending"
                ? Colors.red
                : (status == "In Progress" ? Colors.orange : Colors.green),
            fontWeight: FontWeight.bold,
          ),
        ),
        onTap: () {
          Navigator.pushNamed(context, '/detailedPatient');
        },
      ),
    );
  }
}