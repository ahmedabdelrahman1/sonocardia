import 'package:flutter/material.dart';

class ManagePatientsPage extends StatelessWidget {
  const ManagePatientsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Manage Patients'),
        backgroundColor: Colors.greenAccent,
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          _buildPatientItem(context, name: "John Doe"),
          _buildPatientItem(context, name: "Jane Smith"),
          _buildPatientItem(context, name: "Alice Johnson"),
        ],
      ),
    );
  }

  // Patient Item Widget
  Widget _buildPatientItem(BuildContext context, {required String name}) {
    return Card(
      elevation: 3,
      margin: const EdgeInsets.only(bottom: 16),
      child: ListTile(
        title: Text(name),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.check_circle, color: Colors.green),
              onPressed: () {
                // Logic to accept patient
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('$name accepted.')),
                );
              },
            ),
            IconButton(
              icon: const Icon(Icons.delete, color: Colors.red),
              onPressed: () {
                // Logic to delete patient
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('$name deleted.')),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
