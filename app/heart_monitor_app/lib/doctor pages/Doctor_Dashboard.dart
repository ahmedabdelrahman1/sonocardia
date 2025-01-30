import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../pages/chat_page.dart';

class DoctorDashboardPage extends StatefulWidget {
  const DoctorDashboardPage({super.key});

  @override
  State<DoctorDashboardPage> createState() => _DoctorDashboardPageState();
}

class _DoctorDashboardPageState extends State<DoctorDashboardPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final User? user = FirebaseAuth.instance.currentUser;
    final String doctorId = user?.uid ?? '';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Doctor Dashboard'),
        backgroundColor: Colors.blueAccent,
        centerTitle: true,
        elevation: 0,
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Dashboard'),
            Tab(text: 'Chats'),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () {
              FirebaseAuth.instance.signOut();
              Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
            },
          ),
        ],
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildDashboard(context, doctorId), // Dashboard Screen
          _buildChatList(context), // Chats Screen
        ],
      ),
    );
  }

  Widget _buildDashboard(BuildContext context, String doctorId) {
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildDashboardHeader(context, doctorId),
            const SizedBox(height: 30),
            const Text(
              "Patient Consultations",
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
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
    );
  }

  Widget _buildChatList(BuildContext context) {
    final User? user = FirebaseAuth.instance.currentUser;
    final String doctorId = user?.uid ?? '';

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('chats')
          .where('doctorId', isEqualTo: doctorId)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const Center(child: Text("No chats available."));
        }

        final chatDocs = snapshot.data!.docs;

        return ListView.builder(
          itemCount: chatDocs.length,
          itemBuilder: (context, index) {
            final chat = chatDocs[index];
            final patientName = chat['patientName'] ?? 'Unknown Patient';
            final chatId = chat.id;
            final patientId = chat['patientId'] ?? '';

            return ListTile(
              leading: const Icon(Icons.chat, color: Colors.blueAccent),
              title: Text(patientName),
              subtitle: const Text('Tap to view conversation'),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => ChatPage(
                      chatId: chatId,
                      recipientName: patientName,
                      recipientId: patientId, // Pass patientId
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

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
                        value: acceptedCount.toString(),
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

  Widget _buildMetric(
    BuildContext context, {
    required String title,
    required String value,
    required Color color,
    required String route,
  }) {
    return GestureDetector(
      onTap: () {
        Navigator.pushNamed(context, route);
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: color,
              ),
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