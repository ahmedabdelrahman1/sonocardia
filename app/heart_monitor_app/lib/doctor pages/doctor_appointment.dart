import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../services/firebase_service.dart';

class DoctorAppointmentPage extends StatefulWidget {
  const DoctorAppointmentPage({Key? key}) : super(key: key);

  @override
  State<DoctorAppointmentPage> createState() => _DoctorAppointmentPageState();
}

class _DoctorAppointmentPageState extends State<DoctorAppointmentPage> {
  String _selectedStatus = 'All';
  final List<String> _statusOptions = ['All', 'pending', 'accepted', 'rejected'];

  @override
  Widget build(BuildContext context) {
    final User? user = FirebaseAuth.instance.currentUser;
    final String doctorId = user?.uid ?? '';

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'My Appointments',
          style: GoogleFonts.orbitron(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: const Color(0xFF2196F3),
        centerTitle: true,
        elevation: 0,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Card(
              elevation: 2,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              color: const Color(0xFFF5F7FA),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(
                  children: [
                    const Icon(Icons.filter_list, color: Color(0xFF2196F3)),
                    const SizedBox(width: 10),
                    Text('Filter by status:', style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 16)),
                    const SizedBox(width: 16),
                    Expanded(
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _selectedStatus,
                          borderRadius: BorderRadius.circular(12),
                          icon: const Icon(Icons.arrow_drop_down, color: Color(0xFF2196F3)),
                          style: GoogleFonts.poppins(fontSize: 15, color: Colors.black),
                          items: _statusOptions.map((status) {
                            IconData icon;
                            Color color;
                            switch (status) {
                              case 'pending':
                                icon = Icons.hourglass_empty;
                                color = Colors.orange;
                                break;
                              case 'accepted':
                                icon = Icons.check_circle_outline;
                                color = Colors.green;
                                break;
                              case 'rejected':
                                icon = Icons.cancel_outlined;
                                color = Colors.red;
                                break;
                              default:
                                icon = Icons.list_alt;
                                color = Colors.blueGrey;
                            }
                            return DropdownMenuItem<String>(
                              value: status,
                              child: Row(
                                children: [
                                  Icon(icon, color: color, size: 20),
                                  const SizedBox(width: 8),
                                  Text(
                                    status[0].toUpperCase() + status.substring(1),
                                    style: GoogleFonts.poppins(),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                          onChanged: (value) {
                            setState(() {
                              _selectedStatus = value!;
                            });
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('appointment')
                  .where('doctor_id', isEqualTo: doctorId)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(child: Text('Error loading appointments'));
                }
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return Center(child: Text('No appointment requests found'));
                }
                var appointments = snapshot.data!.docs;
                if (_selectedStatus != 'All') {
                  appointments = appointments.where((doc) => (doc['status'] ?? 'pending') == _selectedStatus).toList();
                }
                if (appointments.isEmpty)
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(height: 60),
                        Icon(
                          _selectedStatus == 'pending'
                              ? Icons.hourglass_empty
                              : _selectedStatus == 'accepted'
                                  ? Icons.check_circle_outline
                                  : _selectedStatus == 'rejected'
                                      ? Icons.cancel_outlined
                                      : Icons.list_alt,
                          color: _selectedStatus == 'pending'
                              ? Colors.orange
                              : _selectedStatus == 'accepted'
                                  ? Colors.green
                                  : _selectedStatus == 'rejected'
                                      ? Colors.red
                                      : Colors.blueGrey,
                          size: 60,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          _selectedStatus == 'All'
                              ? 'No appointments found.'
                              : 'No ${_selectedStatus[0].toUpperCase() + _selectedStatus.substring(1)} appointments found.',
                          style: GoogleFonts.poppins(fontSize: 18, color: Colors.grey[700]),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  );
                else
                  return ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: appointments.length,
                    separatorBuilder: (context, index) => const SizedBox(height: 16),
                    itemBuilder: (context, index) {
                      final data = appointments[index].data() as Map<String, dynamic>;
                      final status = data['status'] ?? 'pending';
                      return Card(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 2,
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.person, color: Colors.blue[700]),
                                  const SizedBox(width: 8),
                                  Text(
                                    data['user_name'] ?? 'Unknown',
                                    style: GoogleFonts.poppins(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 18,
                                    ),
                                  ),
                                  const Spacer(),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: status == 'pending'
                                          ? Colors.orange[100]
                                          : status == 'accepted'
                                              ? Colors.green[100]
                                              : Colors.red[100],
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      status[0].toUpperCase() + status.substring(1),
                                      style: GoogleFonts.poppins(
                                        color: status == 'pending'
                                            ? Colors.orange[800]
                                            : status == 'accepted'
                                                ? Colors.green[800]
                                                : Colors.red[800],
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Icon(Icons.calendar_today, size: 18, color: Colors.grey[700]),
                                          const SizedBox(width: 6),
                                          Text(
                                            () {
                                              final dateStr = data['date_booked'] ?? '';
                                              if (dateStr.isEmpty) return '';
                                              try {
                                                final date = DateTime.parse(dateStr);
                                                final day = DateFormat('EEEE').format(date); // e.g., Monday
                                                return '$dateStr ($day)';
                                              } catch (e) {
                                                return dateStr;
                                              }
                                            }(),
                                            style: GoogleFonts.poppins(fontSize: 15),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Row(
                                        children: [
                                          Icon(Icons.access_time, size: 18, color: Colors.grey[700]),
                                          const SizedBox(width: 6),
                                          Text(
                                            data['time_booked'] ?? '',
                                            style: GoogleFonts.poppins(fontSize: 15),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      ElevatedButton.icon(
                                        icon: const Icon(Icons.info_outline, size: 18),
                                        label: const Text('Reason Details'),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: Colors.blue[50],
                                          foregroundColor: Colors.blue[900],
                                          elevation: 0,
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                          minimumSize: const Size(0, 32),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          textStyle: GoogleFonts.poppins(fontSize: 14),
                                        ),
                                        onPressed: () {
                                          showDialog(
                                            context: context,
                                            builder: (context) => AlertDialog(
                                              title: const Text('Reason for Appointment'),
                                              content: Text(data['reason_of_appointment'] ?? 'No reason provided.'),
                                              actions: [
                                                TextButton(
                                                  onPressed: () => Navigator.of(context).pop(),
                                                  child: const Text('Close'),
                                                ),
                                              ],
                                            ),
                                          );
                                        },
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              if (status == 'pending')
                                Row(
                                  children: [
                                    Expanded(
                                      child: ElevatedButton(
                                        onPressed: () async {
                                          await FirebaseFirestore.instance
                                              .collection('appointment')
                                              .doc(data['appointment_id'])
                                              .update({'status': 'accepted'});
                                               await FirebaseService().sendNotificationToPatient(
                                                data['user_id'],
                                                data['doctor_name'],
                                                'accepted',
                                                data['date_booked'],
                                                data['time_booked'],
                                                data['appointment_id'],
                                              );
                                        },
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: Colors.green,
                                          foregroundColor: Colors.white,
                                          minimumSize: const Size(0, 44),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                        ),
                                        child: const Text('Accept'),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: ElevatedButton(
                                        onPressed: () async {
                                          await FirebaseFirestore.instance
                                              .collection('appointment')
                                              .doc(data['appointment_id'])
                                              .update({'status': 'rejected'});
                                              await FirebaseService().sendNotificationToPatient(
                                              data['user_id'],
                                              data['doctor_name'],
                                              'rejected',
                                              data['date_booked'],
                                              data['time_booked'],
                                              data['appointment_id'],
                                            );
                                        },
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: Colors.red,
                                          foregroundColor: Colors.white,
                                          minimumSize: const Size(0, 44),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                        ),
                                        child: const Text('Reject'),
                                      ),
                                    ),
                                  ],
                                ),
                              Row(
                                children: [
                                  const Spacer(),
                                  IconButton(
                                    icon: Icon(Icons.delete, color: Colors.grey[700]),
                                    tooltip: 'Delete Appointment',
                                    onPressed: () async {
                                      final confirm = await showDialog<bool>(
                                        context: context,
                                        builder: (context) => AlertDialog(
                                          title: const Text('Delete Appointment'),
                                          content: const Text('Are you sure you want to delete this appointment?'),
                                          actions: [
                                            TextButton(
                                              onPressed: () => Navigator.of(context).pop(false),
                                              child: const Text('Cancel'),
                                            ),
                                            TextButton(
                                              onPressed: () => Navigator.of(context).pop(true),
                                              child: const Text('Delete', style: TextStyle(color: Colors.red)),
                                            ),
                                          ],
                                        ),
                                      );
                                      if (confirm == true) {
                                        await FirebaseFirestore.instance
                                            .collection('appointment')
                                            .doc(data['appointment_id'])
                                            .delete();
                                      }
                                    },
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
              },
            ),
          ),
        ],
      ),
    );
  }
} 