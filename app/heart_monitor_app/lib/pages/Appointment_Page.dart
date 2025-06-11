import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/firebase_service.dart';

class AppointmentPage extends StatefulWidget {
  final String doctorName;
  final String doctorSpecialty;
  final String doctorImage;

  const AppointmentPage({
    Key? key,
    required this.doctorName,
    required this.doctorSpecialty,
    required this.doctorImage,
  }) : super(key: key);

  @override
  State<AppointmentPage> createState() => _AppointmentPageState();
}

class _AppointmentPageState extends State<AppointmentPage> {
  DateTime selectedDate = DateTime.now();
  String? selectedTime;
  final TextEditingController _reasonController = TextEditingController();
  Map<String, bool> availableTimeSlots = {};

  CalendarFormat _calendarFormat = CalendarFormat.month;
  DateTime _focusedDay = DateTime.now();

  String? assignedDoctorId;
  String? assignedDoctorName;
  String? userId;
  String? userName;
  bool _loadingDoctor = true;

  @override
  void initState() {
    super.initState();
    _fetchAssignedDoctorAndNames();
    _checkAvailableTimeSlots();
  }

  Future<void> _fetchAssignedDoctorAndNames() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      userId = user.uid;
      final userDoc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
      if (userDoc.exists && userDoc.data() != null) {
        final data = userDoc.data()!;
        userName = data['name'] ?? '';
        assignedDoctorId = data['doctorId'];

        if (assignedDoctorId != null) {
          final doctorDoc = await FirebaseFirestore.instance.collection('users').doc(assignedDoctorId).get();
          if (doctorDoc.exists && doctorDoc.data() != null) {
            assignedDoctorName = doctorDoc.data()?['name'] ?? 'Unknown Doctor';
          }
        }
      }
      setState(() {
        _loadingDoctor = false;
      });
    } else {
      setState(() {
        assignedDoctorId = null;
        assignedDoctorName = null;
        userName = null;
        _loadingDoctor = false;
      });
    }
  }

  Future<void> _checkAvailableTimeSlots() async {
    if (assignedDoctorId == null) return;

    final timeSlots = [
      '09:00 AM',
      '10:00 AM',
      '11:00 AM',
      '02:00 PM',
      '03:00 PM',
      '04:00 PM',
    ];

    // Initialize all slots as available
    for (var slot in timeSlots) {
      availableTimeSlots[slot] = true;
    }

    // Query appointments for the selected date
    final appointmentsSnapshot = await FirebaseFirestore.instance
        .collection('appointment')
        .where('doctor_id', isEqualTo: assignedDoctorId)
        .where('date_booked', isEqualTo: selectedDate.toIso8601String().split('T')[0])
        .get();

    // Check each appointment
    for (var doc in appointmentsSnapshot.docs) {
      final appointmentData = doc.data();
      final time = appointmentData['time_booked'] as String;
      final status = appointmentData['status'] as String;

      // If appointment is accepted, mark the time slot as unavailable
      if (status == 'accepted') {
        availableTimeSlots[time] = false;
      }
    }

    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: Text(
          'Book Appointment',
          style: GoogleFonts.orbitron(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.w600,
          ),
        ),
        backgroundColor: Color(0xFF1A6A83),
        elevation: 0,
        centerTitle: true,
      ),
      body: _loadingDoctor
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Doctor Info Card
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.grey.withOpacity(0.3),
                          spreadRadius: 2,
                          blurRadius: 5,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.all(16.0),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 30,
                          backgroundImage: NetworkImage(widget.doctorImage),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.doctorName,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                  fontFamily: 'Poppins',
                                  color: Color(0xFF1A6A83),
                                ),
                              ),
                              Text(
                                widget.doctorSpecialty,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontFamily: 'Poppins',
                                  color: Colors.grey[700],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Date Selection
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.grey.withOpacity(0.3),
                          spreadRadius: 2,
                          blurRadius: 5,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Select Date',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            fontFamily: 'Poppins',
                            color: Color(0xFF1A6A83),
                          ),
                        ),
                        const SizedBox(height: 16),
                        TableCalendar(
                          firstDay: DateTime.now(),
                          lastDay: DateTime.now().add(const Duration(days: 90)),
                          focusedDay: _focusedDay,
                          selectedDayPredicate: (day) => isSameDay(selectedDate, day),
                          calendarFormat: _calendarFormat,
                          startingDayOfWeek: StartingDayOfWeek.monday,
                          calendarStyle: CalendarStyle(
                            selectedDecoration: const BoxDecoration(
                              color: Color(0xFF1A6A83),
                              shape: BoxShape.circle,
                            ),
                            todayDecoration: BoxDecoration(
                              color: const Color(0xFF1A6A83).withOpacity(0.5),
                              shape: BoxShape.circle,
                            ),
                          ),
                          onDaySelected: _onDateSelected,
                          onFormatChanged: (format) {
                            setState(() {
                              _calendarFormat = format;
                            });
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Time Slots
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.grey.withOpacity(0.3),
                          spreadRadius: 2,
                          blurRadius: 5,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Select Time',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            fontFamily: 'Poppins',
                            color: Color(0xFF1A6A83),
                          ),
                        ),
                        const SizedBox(height: 16),
                        _buildTimeSlots(),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Reason for Visit
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.grey.withOpacity(0.3),
                          spreadRadius: 2,
                          blurRadius: 5,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Reason for Visit',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            fontFamily: 'Poppins',
                            color: Color(0xFF1A6A83),
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _reasonController,
                          maxLines: 3,
                          decoration: InputDecoration(
                            hintText: 'Enter your reason for visit',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(15),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Confirm Button
                  Container(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF1A6A83), Color(0xFF2E8BA1)],
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                      ),
                      borderRadius: BorderRadius.circular(15),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF1A6A83).withOpacity(0.3),
                          spreadRadius: 2,
                          blurRadius: 5,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: ElevatedButton(
                     onPressed: () async {
                        if (selectedTime != null &&
                            _reasonController.text.isNotEmpty &&
                            assignedDoctorId != null &&
                            assignedDoctorId!.isNotEmpty &&
                            userId != null &&
                            userName != null &&
                            assignedDoctorName != null &&
                            assignedDoctorName!.isNotEmpty) {
                          
                          final appointmentRef = FirebaseFirestore.instance.collection('appointment').doc();
                          
                          await appointmentRef.set({
                            'appointment_id': appointmentRef.id,
                            'doctor_id': assignedDoctorId,
                            'doctor_name': assignedDoctorName,
                            'user_id': userId,
                            'user_name': userName,
                            'reason_of_appointment': _reasonController.text,
                            'date_booked': selectedDate.toIso8601String().split('T')[0],
                            'time_booked': selectedTime,
                            'status': 'pending',
                          });
                          
                          // Send notification to doctor - INSIDE the if block
                          await FirebaseService().sendNotificationToDoctor(
                            assignedDoctorId!,
                            userName!,
                            selectedDate.toIso8601String().split('T')[0],
                            selectedTime!,
                            appointmentRef.id,
                          );
                          
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Appointment booked successfully!'),
                            ),
                          );
                          
                          Navigator.pop(context);
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Please fill in all fields'),
                            ),
                          );
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 20),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.check_circle_outline,
                            color: Colors.white,
                            size: 24,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Confirm Appointment',
                            style: GoogleFonts.poppins(
                              fontSize: 18,
                              fontWeight: FontWeight.w500,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildTimeSlots() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        '09:00 AM',
        '10:00 AM',
        '11:00 AM',
        '02:00 PM',
        '03:00 PM',
        '04:00 PM',
      ].map((time) => _buildTimeSlot(time)).toList(),
    );
  }

  Widget _buildTimeSlot(String time) {
    final isSelected = selectedTime == time;
    final isAvailable = availableTimeSlots[time] ?? true;

    return InkWell(
      onTap: isAvailable ? () {
        setState(() {
          selectedTime = time;
        });
      } : null,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        decoration: BoxDecoration(
          color: !isAvailable 
              ? Colors.grey[300] 
              : isSelected 
                  ? Color(0xFF1A6A83) 
                  : Colors.white,
          border: Border.all(
            color: !isAvailable 
                ? Colors.grey[400]! 
                : Color(0xFF1A6A83)
          ),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          time,
          style: TextStyle(
            color: !isAvailable 
                ? Colors.grey[600] 
                : isSelected 
                    ? Colors.white 
                    : Color(0xFF1A6A83),
            fontWeight: FontWeight.w600,
            fontFamily: 'Poppins',
            fontSize: 14,
          ),
        ),
      ),
    );
  }

  // Add this method to check availability when date changes
  Future<void> _onDateSelected(DateTime selectedDay, DateTime focusedDay) async {
    setState(() {
      selectedDate = selectedDay;
      _focusedDay = focusedDay;
      selectedTime = null; // Reset selected time when date changes
    });
    await _checkAvailableTimeSlots();
  }
} 