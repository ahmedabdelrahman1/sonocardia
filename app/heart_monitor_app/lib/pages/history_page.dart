import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../models/ai_report.dart';
import '../services/report_service.dart';
import 'report_detail_page.dart';

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final ReportService _reportService = ReportService();
  
  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }
  
  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<List<Map<String, dynamic>>> fetchHistoryData() async {
    String userUID = FirebaseAuth.instance.currentUser?.uid ?? "";

    if (userUID.isEmpty) {
      return [];
    }

    QuerySnapshot snapshot = await FirebaseFirestore.instance
        .collection('reco')
        .doc(userUID) // Fetch data for the logged-in user
        .collection('recordings')
        .orderBy('startTime', descending: true) // Sort by latest readings
        .get();

    return snapshot.docs.map((doc) {
      Map<String, dynamic> data = doc.data() as Map<String, dynamic>;

      return {
        'date': data['startTime'] != null
            ? DateTime.parse(data['startTime'].toDate().toString()).toLocal()
            : null,
        'heartRate': data['heartRate'] ?? 'N/A', // Replace with correct key if needed
        'status': data['status'] ?? 'Unknown', // Replace with correct key
      };
    }).toList();
  }
  
  Future<List<AiReport>> fetchReports() async {
    String userUID = FirebaseAuth.instance.currentUser?.uid ?? "";
    
    if (userUID.isEmpty) {
      return [];
    }
    
    return await _reportService.getUserReports(userUID);
  }
  
 Future<List<AiReport>> fetchPendingReports() async {
  String userUID = FirebaseAuth.instance.currentUser?.uid ?? "";
  if (userUID.isEmpty) return [];
  
  List<AiReport> allReports = await _reportService.getUserReports(userUID);
  return allReports.where((report) => 
    report.sourceData?['doctor_approved'] == null
  ).toList();
}

Future<List<AiReport>> fetchAcceptedReports() async {
  String userUID = FirebaseAuth.instance.currentUser?.uid ?? "";
  if (userUID.isEmpty) return [];
  
  List<AiReport> allReports = await _reportService.getUserReports(userUID);
  return allReports.where((report) => 
    report.sourceData?['doctor_approved'] == true
  ).toList();
}

Future<List<AiReport>> fetchRejectedReports() async {
  String userUID = FirebaseAuth.instance.currentUser?.uid ?? "";
  if (userUID.isEmpty) return [];
  
  List<AiReport> allReports = await _reportService.getUserReports(userUID);
  return allReports.where((report) => 
    report.sourceData?['doctor_approved'] == false
  ).toList();
}

    @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'History',
          style: GoogleFonts.orbitron(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        backgroundColor: const Color(0xFFFF4C4C),
        elevation: 0,
        centerTitle: true,
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          labelStyle: GoogleFonts.poppins(
            fontSize: 14,
            fontWeight: FontWeight.bold,
          ),
          unselectedLabelStyle: GoogleFonts.poppins(
            fontSize: 14,
            fontWeight: FontWeight.bold,
          ),
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white.withOpacity(0.7),
          tabs: const [
            Tab(text: 'My Recordings'),
            Tab(text: 'Pending Reports'),
            Tab(text: 'Accepted Reports'),
            Tab(text: 'Rejected Reports'),
          ],
        ),
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              const Color(0xFFFF4C4C).withOpacity(0.1),
              Colors.white,
            ],
          ),
        ),
        child: TabBarView(
          controller: _tabController,
         children: [
  // Recordings Tab
  FutureBuilder<List<Map<String, dynamic>>>(
    future: fetchHistoryData(),
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Center(child: CircularProgressIndicator());
      } else if (snapshot.hasError) {
        return Center(child: Text("Error loading data: ${snapshot.error}"));
      } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
        return const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.history_toggle_off, size: 64, color: Colors.grey),
              SizedBox(height: 16),
              Text(
                "No recordings available",
                style: TextStyle(fontSize: 18, color: Colors.grey),
              ),
              SizedBox(height: 8),
              Text(
                "Your heart recordings will appear here",
                style: TextStyle(fontSize: 14, color: Colors.grey),
              ),
            ],
          ),
        );
      }

      return ListView.builder(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: snapshot.data!.length,
        itemBuilder: (context, index) {
          final record = snapshot.data![index];

          return _buildHistoryCard(
            date: record['date'] != null
                ? "${record['date']!.day}-${record['date']!.month}-${record['date']!.year}"
                : "Unknown Date",
            time: record['date'] != null
                ? "${record['date']!.hour}:${record['date']!.minute}"
                : "Unknown Time",
            heartRate: record['heartRate'].toString(),
            status: record['status'],
            statusColor: record['status'] == "Normal"
                ? const Color(0xFF4CAF50)
                : const Color(0xFFFF4C4C),
          );
        },
      );
    },
  ),

  // Pending Reports Tab
  FutureBuilder<List<AiReport>>(
    future: fetchPendingReports(),
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Center(child: CircularProgressIndicator());
      } else if (snapshot.hasError) {
        return Center(child: Text("Error loading pending reports: ${snapshot.error}"));
      } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
        return const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.pending_actions, size: 64, color: Colors.orange),
              SizedBox(height: 16),
              Text(
                "No pending reports",
                style: TextStyle(fontSize: 18, color: Colors.grey),
              ),
              SizedBox(height: 8),
              Text(
                "Reports awaiting doctor approval will appear here",
                style: TextStyle(fontSize: 14, color: Colors.grey),
              ),
            ],
          ),
        );
      }

      return ListView.builder(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: snapshot.data!.length,
        itemBuilder: (context, index) {
          final report = snapshot.data![index];
          return _buildReportCard(context, report);
        },
      );
    },
  ),

  // Accepted Reports Tab
  FutureBuilder<List<AiReport>>(
    future: fetchAcceptedReports(),
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Center(child: CircularProgressIndicator());
      } else if (snapshot.hasError) {
        return Center(child: Text("Error loading accepted reports: ${snapshot.error}"));
      } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
        return const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.check_circle_outline, size: 64, color: Colors.green),
              SizedBox(height: 16),
              Text(
                "No accepted reports",
                style: TextStyle(fontSize: 18, color: Colors.grey),
              ),
              SizedBox(height: 8),
              Text(
                "Doctor approved reports will appear here",
                style: TextStyle(fontSize: 14, color: Colors.grey),
              ),
            ],
          ),
        );
      }

      return ListView.builder(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: snapshot.data!.length,
        itemBuilder: (context, index) {
          final report = snapshot.data![index];
          return _buildReportCard(context, report);
        },
      );
    },
  ),

  // Rejected Reports Tab
  FutureBuilder<List<AiReport>>(
    future: fetchRejectedReports(),
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Center(child: CircularProgressIndicator());
      } else if (snapshot.hasError) {
        return Center(child: Text("Error loading rejected reports: ${snapshot.error}"));
      } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
        return const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.cancel_outlined, size: 64, color: Colors.red),
              SizedBox(height: 16),
              Text(
                "No rejected reports",
                style: TextStyle(fontSize: 18, color: Colors.grey),
              ),
              SizedBox(height: 8),
              Text(
                "Doctor rejected reports will appear here",
                style: TextStyle(fontSize: 14, color: Colors.grey),
              ),
            ],
          ),
        );
      }

      return ListView.builder(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: snapshot.data!.length,
        itemBuilder: (context, index) {
          final report = snapshot.data![index];
          return _buildReportCard(context, report);
        },
      );
    },
  ),
],
        ),
      ),
    );
  }

  Widget _buildHistoryCard({
    required String date,
    required String time,
    required String heartRate,
    required String status,
    required Color statusColor,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.08),
            spreadRadius: 2,
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: statusColor.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            Icons.favorite,
            color: statusColor,
            size: 24,
          ),
        ),
        title: Row(
          children: [
            Text(
              "$heartRate BPM",
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
                        const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: statusColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                status,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: statusColor,
                ),
              ),
            ),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 8.0),
          child: Row(
            children: [
              Icon(Icons.calendar_today, size: 14, color: Colors.grey[600]),
              const SizedBox(width: 4),
              Text(
                date,
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  color: Colors.grey[600],
                ),
              ),
              const SizedBox(width: 16),
              Icon(Icons.access_time, size: 14, color: Colors.grey[600]),
              const SizedBox(width: 4),
              Text(
                time,
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  color: Colors.grey[600],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
  
  // New method to build report cards
  Widget _buildReportCard(BuildContext context, AiReport report) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: _getReportColor(report.reportType).withOpacity(0.3),
          width: 1,
        ),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),
        leading: CircleAvatar(
          backgroundColor: _getReportColor(report.reportType).withOpacity(0.2),
          foregroundColor: _getReportColor(report.reportType),
          child: Icon(_getReportIcon(report.reportType)),
        ),
        title: Text(
          _getReportTitle(report.reportType),
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text(
              'Generated on ${DateFormat('MMM d, yyyy').format(report.createdAt)}',
              style: TextStyle(
                color: Colors.grey[600],
                fontSize: 12,
              ),
            ),
          ],
        ),
        trailing: ElevatedButton(
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => ReportDetailPage(reportId: report.reportId),
              ),
            );
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: _getReportColor(report.reportType),
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          child: const Text('See Report'),
        ),
      ),
    );
  }
  
  String _getReportTitle(String reportType) {
    switch (reportType) {
      case 'classification':
        return 'Heart Sound Classification';
      case 'ecg':
        return 'ECG Analysis';
      case 'murmur':
        return 'Murmur Characteristics';
      default:
        return 'Medical Report';
    }
  }
  
  Color _getReportColor(String reportType) {
    switch (reportType) {
      case 'classification':
        return Colors.purple;
      case 'ecg':
        return Colors.red;
      case 'murmur':
        return Colors.green;
      default:
        return Colors.blue;
    }
  }
  
  IconData _getReportIcon(String reportType) {
    switch (reportType) {
      case 'classification':
        return Icons.multitrack_audio;
      case 'ecg':
        return Icons.monitor_heart;
      case 'murmur':
        return Icons.hearing;
      default:
        return Icons.description;
    }
  }
}