import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

class AppointmentsScreen extends StatefulWidget {
  const AppointmentsScreen({Key? key}) : super(key: key);

  @override
  State<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

class _AppointmentsScreenState extends State<AppointmentsScreen> with SingleTickerProviderStateMixin {
  String _selectedStatus = 'All';
  final List<String> _statusOptions = ['All', 'pending', 'accepted', 'rejected'];
  String _searchText = '';
  bool _showSearch = false;
  bool _showFilter = false;
  late AnimationController _searchController;
  late Animation<double> _searchWidthAnimation;
  final TextEditingController _searchControllerText = TextEditingController();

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

  void _openFilterDialog() async {
    String? selected = await showModalBottomSheet<String>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Filter by Status', style: GoogleFonts.orbitron(fontWeight: FontWeight.bold, fontSize: 18)),
              const SizedBox(height: 18),
              ..._statusOptions.map((status) => ListTile(
                    leading: Icon(
                      status == 'pending'
                          ? Icons.hourglass_empty
                          : status == 'accepted'
                              ? Icons.check_circle_outline
                              : status == 'rejected'
                                  ? Icons.cancel_outlined
                                  : Icons.list_alt,
                      color: status == 'pending'
                          ? Colors.orange
                          : status == 'accepted'
                              ? Colors.green
                              : status == 'rejected'
                                  ? Colors.red
                                  : Colors.blueGrey,
                    ),
                    title: Text(status[0].toUpperCase() + status.substring(1), style: GoogleFonts.poppins()),
                    trailing: _selectedStatus == status ? const Icon(Icons.check, color: Color(0xFFFF4C4C)) : null,
                    onTap: () => Navigator.pop(context, status),
                  )),
            ],
          ),
        );
      },
    );
    if (selected != null && selected != _selectedStatus) {
      setState(() {
        _selectedStatus = selected;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'All Appointments',
          style: GoogleFonts.orbitron(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: const Color(0xFFFF4C4C),
        centerTitle: true,
        elevation: 0,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                AnimatedBuilder(
                  animation: _searchWidthAnimation,
                  builder: (context, child) {
                    return Container(
                      width: _searchWidthAnimation.value,
                      height: 48,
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
                          IconButton(
                            icon: const Icon(Icons.search, color: Color(0xFFFF4C4C)),
                            onPressed: _toggleSearch,
                          ),
                          if (_showSearch)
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
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(width: 16),
                SizedBox(
                  height: 48,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFFFF4C4C),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                      elevation: 2,
                      shadowColor: Colors.black12,
                    ),
                    icon: const Icon(Icons.filter_list),
                    label: const Text('Filter'),
                    onPressed: _openFilterDialog,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance.collection('appointment').snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(child: Text('Error loading appointments'));
                }
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return Center(child: Text('No appointments found'));
                }
                var appointments = snapshot.data!.docs;
                if (_selectedStatus != 'All') {
                  appointments = appointments.where((doc) => (doc['status'] ?? 'pending') == _selectedStatus).toList();
                }
                if (_searchText.isNotEmpty) {
                  appointments = appointments.where((doc) {
                    final data = doc.data() as Map<String, dynamic>;
                    return (data['user_name'] ?? '').toString().toLowerCase().contains(_searchText) ||
                        (data['doctor_name'] ?? '').toString().toLowerCase().contains(_searchText);
                  }).toList();
                }
                if (appointments.isEmpty) {
                  return Center(
                    child: Text(
                      'No matching appointments found.',
                      style: GoogleFonts.poppins(fontSize: 18, color: Colors.grey[700]),
                    ),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: appointments.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 16),
                  itemBuilder: (context, index) {
                    final data = appointments[index].data() as Map<String, dynamic>;
                    final dateStr = data['date_booked'] ?? '';
                    String day = '';
                    if (dateStr.isNotEmpty) {
                      try {
                        final date = DateTime.parse(dateStr);
                        day = DateFormat('EEEE').format(date);
                      } catch (e) {
                        day = '';
                      }
                    }
                    return Card(
                      elevation: 6,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                      color: Colors.white,
                      child: Padding(
                        padding: const EdgeInsets.all(18.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.person, color: Colors.blueGrey, size: 22),
                                const SizedBox(width: 8),
                                Text(data['user_name'] ?? '', style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 17)),
                                const Spacer(),
                                Chip(
                                  label: Text((data['status'] ?? '').toString().toUpperCase(), style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: Colors.white)),
                                  backgroundColor: data['status'] == 'pending'
                                      ? Colors.orange
                                      : data['status'] == 'accepted'
                                          ? Colors.green
                                          : Colors.red,
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                const Icon(Icons.medical_services, color: Colors.deepPurple, size: 20),
                                const SizedBox(width: 8),
                                Text(data['doctor_name'] ?? '', style: GoogleFonts.poppins(fontSize: 15)),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                const Icon(Icons.calendar_today, size: 18, color: Colors.grey),
                                const SizedBox(width: 6),
                                Text(dateStr.isNotEmpty ? '$dateStr ($day)' : '', style: GoogleFonts.poppins(fontSize: 15)),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                const Icon(Icons.access_time, size: 18, color: Colors.grey),
                                const SizedBox(width: 6),
                                Text(data['time_booked'] ?? '', style: GoogleFonts.poppins(fontSize: 15)),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Align(
                              alignment: Alignment.centerRight,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.info_outline, size: 30, color: Color.fromARGB(255, 76, 100, 255)),
                                    tooltip: 'View Details',
                                    onPressed: () => _showDetailsDialog(context, data),
                                  ),
                                  const SizedBox(width: 8),
                                  IconButton(
                                    icon: const Icon(Icons.delete, color: Colors.red, size: 30),
                                    tooltip: 'Delete Appointment',
                                    onPressed: () async {
                                      final confirm = await showDialog<bool>(
                                        context: context,
                                        builder: (context) => AlertDialog(
                                          title: const Text('Delete Appointment'),
                                          content: const Text('Are you sure you want to delete this appointment?'),
                                          actions: [
                                            TextButton(
                                              onPressed: () => Navigator.pop(context, false),
                                              child: const Text('Cancel'),
                                            ),
                                            TextButton(
                                              onPressed: () => Navigator.pop(context, true),
                                              child: const Text('Delete', style: TextStyle(color: Colors.red)),
                                            ),
                                          ],
                                        ),
                                      );
                                      if (confirm == true) {
                                        await FirebaseFirestore.instance
                                            .collection('appointment')
                                            .doc(appointments[index].id)
                                            .delete();
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            const SnackBar(content: Text('Appointment deleted'), backgroundColor: Colors.red),
                                          );
                                        }
                                      }
                                    },
                                  ),
                                ],
                              ),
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

  void _showDetailsDialog(BuildContext context, Map<String, dynamic> data) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Appointment Details', style: GoogleFonts.orbitron(fontWeight: FontWeight.bold)),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildDetailRow('Patient', data['user_name'] ?? ''),
              _buildDetailRow('Doctor', data['doctor_name'] ?? ''),
              _buildDetailRow('Date', data['date_booked'] ?? ''),
              _buildDetailRow('Time', data['time_booked'] ?? ''),
              _buildDetailRow('Status', (data['status'] ?? '').toString().toUpperCase()),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$label: ', style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
          Expanded(child: Text(value, style: GoogleFonts.poppins())),
        ],
      ),
    );
  }
} 