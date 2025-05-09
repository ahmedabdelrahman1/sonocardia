import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:fl_chart/fl_chart.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  String _selectedRange = '6_months';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: LayoutBuilder(
          builder: (context, constraints) {
            bool isMobile = constraints.maxWidth < 600;
            return SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Dashboard Overview',
                    style: GoogleFonts.orbitron(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 24),
                  // Sales Card with Chart and Filter
                  _buildSalesChartCard(context, 'Sales', Icons.attach_money, Colors.red, 'orders'),
                  const SizedBox(height: 24),
                  isMobile
                      ? Column(
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: _buildStatCard(
                                    context,
                                    'Total Doctors',
                                    Icons.medical_services,
                                    Colors.blue,
                                    'users',
                                    'doctor',
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: _buildStatCard(
                                    context,
                                    'Total Patients',
                                    Icons.people,
                                    Colors.green,
                                    'users',
                                    'patient',
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Expanded(
                                  child: _buildOrdersStatCard(
                                    context,
                                    'Total Orders',
                                    Icons.shopping_cart,
                                    Colors.orange,
                                    'orders',
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: _buildAppointmentsStatCard(
                                    context,
                                    'Total Appointments',
                                    Icons.calendar_today,
                                    Colors.purple,
                                    'appointment',
                                  ),
                                ),
                              ],
                            ),
                          ],
                        )
                      : Row(
                          children: [
                            Expanded(
                              child: _buildStatCard(
                                context,
                                'Total Doctors',
                                Icons.medical_services,
                                Colors.blue,
                                'users',
                                'doctor',
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: _buildStatCard(
                                context,
                                'Total Patients',
                                Icons.people,
                                Colors.green,
                                'users',
                                'patient',
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: _buildOrdersStatCard(
                                context,
                                'Total Orders',
                                Icons.shopping_cart,
                                Colors.orange,
                                'orders',
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: _buildAppointmentsStatCard(
                                context,
                                'Total Appointments',
                                Icons.calendar_today,
                                Colors.purple,
                                'appointment',
                              ),
                            ),
                          ],
                        ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildStatCard(BuildContext context, String title, IconData icon,
      Color color, String collection, String roleFilter) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection(collection)
          .where('role', isEqualTo: roleFilter)
          .snapshots(),
      builder: (context, snapshot) {
        int count = 0;
        if (snapshot.hasData) {
          count = snapshot.data!.docs.length;
        }

        return Card(
          elevation: 8,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          color: Colors.white,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.12),
                    shape: BoxShape.circle,
                  ),
                  padding: const EdgeInsets.all(16),
                  child: Icon(icon, size: 32, color: color),
                ),
                const SizedBox(height: 18),
                Text(
                  title,
                  style: GoogleFonts.orbitron(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 10),
                Divider(color: Colors.grey.shade200, thickness: 1),
                const SizedBox(height: 10),
                Text(
                  count.toString(),
                  style: GoogleFonts.orbitron(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildOrdersStatCard(BuildContext context, String title, IconData icon, Color color, String collection) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection(collection).snapshots(),
      builder: (context, snapshot) {
        int count = 0;
        if (snapshot.hasData) {
          count = snapshot.data!.docs.length;
        }
        return Card(
          elevation: 8,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          color: Colors.white,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.12),
                    shape: BoxShape.circle,
                  ),
                  padding: const EdgeInsets.all(16),
                  child: Icon(icon, size: 32, color: color),
                ),
                const SizedBox(height: 18),
                Text(
                  title,
                  style: GoogleFonts.orbitron(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 10),
                Divider(color: Colors.grey.shade200, thickness: 1),
                const SizedBox(height: 10),
                Text(
                  count.toString(),
                  style: GoogleFonts.orbitron(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildAppointmentsStatCard(BuildContext context, String title, IconData icon, Color color, String collection) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection(collection).snapshots(),
      builder: (context, snapshot) {
        int count = 0;
        if (snapshot.hasData) {
          count = snapshot.data!.docs.length;
        }
        return Card(
          elevation: 8,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          color: Colors.white,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.12),
                    shape: BoxShape.circle,
                  ),
                  padding: const EdgeInsets.all(16),
                  child: Icon(icon, size: 32, color: color),
                ),
                const SizedBox(height: 18),
                Text(
                  title,
                  style: GoogleFonts.orbitron(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 10),
                Divider(color: Colors.grey.shade200, thickness: 1),
                const SizedBox(height: 10),
                Text(
                  count.toString(),
                  style: GoogleFonts.orbitron(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSalesChartCard(BuildContext context, String title, IconData icon, Color color, String collection) {
    final now = DateTime.now();
    List<DateTime> months = [];
    List<String> labels = [];
    int groupCount = 6;
    DateTime startDate = DateTime(now.year, now.month - 5, 1);
    DateTime endDate = now;

    if (_selectedRange == 'today') {
      startDate = DateTime(now.year, now.month, now.day);
      endDate = now;
      groupCount = 1;
      labels = ["Today"];
    } else if (_selectedRange == 'week') {
      startDate = now.subtract(const Duration(days: 6));
      endDate = now;
      groupCount = 7;
      months = List.generate(7, (i) => DateTime(now.year, now.month, now.day - (6 - i)));
      labels = months.map((d) => "${d.day}/${d.month}").toList();
    } else if (_selectedRange == 'month') {
      startDate = DateTime(now.year, now.month, 1);
      endDate = now;
      groupCount = now.day;
      months = List.generate(groupCount, (i) => DateTime(now.year, now.month, i + 1));
      labels = months.map((d) => d.day.toString()).toList();
    } else if (_selectedRange == 'year') {
      startDate = DateTime(now.year, 1, 1);
      endDate = now;
      groupCount = 12;
      months = List.generate(12, (i) => DateTime(now.year, i + 1, 1));
      labels = months.map((d) => "${d.month}/${d.year}").toList();
    } else {
      // 6 months
      startDate = DateTime(now.year, now.month - 5, 1);
      endDate = now;
      groupCount = 6;
      months = List.generate(6, (i) => DateTime(now.year, now.month - (5 - i), 1));
      labels = months.map((d) => "${d.month}/${d.year}").toList();
    }

    return Card(
      elevation: 8,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.all(12),
                  child: Icon(icon, size: 36, color: color),
                ),
                const SizedBox(width: 18),
                Expanded(
                  child: Text(
                    '$title (${_getRangeLabel(_selectedRange)})',
                    style: GoogleFonts.orbitron(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey.shade300),
                    borderRadius: BorderRadius.circular(8),
                    color: Colors.grey.shade100,
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _selectedRange,
                      icon: const Icon(Icons.keyboard_arrow_down_rounded),
                      style: const TextStyle(fontSize: 14, color: Colors.black87),
                      items: const [
                        DropdownMenuItem(value: 'today', child: Text('Today')),
                        DropdownMenuItem(value: 'week', child: Text('Last Week')),
                        DropdownMenuItem(value: 'month', child: Text('Last Month')),
                        DropdownMenuItem(value: '6_months', child: Text('Last 6 Months')),
                        DropdownMenuItem(value: 'year', child: Text('Last Year')),
                      ],
                      onChanged: (value) {
                        setState(() {
                          _selectedRange = value!;
                        });
                      },
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance.collection(collection).snapshots(),
              builder: (context, snapshot) {
                List<double> sales = List.filled(groupCount, 0.0);
                double totalSales = 0;
                if (snapshot.hasData) {
                  for (var doc in snapshot.data!.docs) {
                    final data = doc.data() as Map<String, dynamic>;
                    if (data['total_price'] != null && data['createdAt'] != null) {
                      final ts = data['createdAt'];
                      DateTime date;
                      if (ts is Timestamp) {
                        date = ts.toDate();
                      } else if (ts is DateTime) {
                        date = ts;
                      } else {
                        continue;
                      }
                      if (date.isBefore(startDate) || date.isAfter(endDate)) continue;
                      int idx = 0;
                      if (_selectedRange == 'today') {
                        idx = 0;
                      } else if (_selectedRange == 'week') {
                        idx = date.difference(startDate).inDays;
                        if (idx < 0 || idx >= groupCount) continue;
                      } else if (_selectedRange == 'month') {
                        idx = date.day - 1;
                        if (idx < 0 || idx >= groupCount) continue;
                      } else if (_selectedRange == 'year') {
                        idx = date.month - 1;
                        if (idx < 0 || idx >= groupCount) continue;
                      } else {
                        // 6 months
                        idx = (date.year - months[0].year) * 12 + (date.month - months[0].month);
                        if (idx < 0 || idx >= groupCount) continue;
                      }
                      sales[idx] += (data['total_price'] as num).toDouble();
                    }
                  }
                  totalSales = sales.fold(0, (sum, item) => sum + item);
                }
                final chartData = sales.map((s) => BarChartRodData(
                  toY: s,
                  color: color,
                  width: 18,
                  borderRadius: BorderRadius.circular(6),
                  gradient: LinearGradient(
                    colors: [color.withOpacity(0.8), color.withOpacity(0.4)],
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                  ),
                )).toList();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      height: 180,
                      child: BarChart(
                        BarChartData(
                          alignment: BarChartAlignment.spaceAround,
                          barTouchData: BarTouchData(
                            enabled: true,
                            touchTooltipData: BarTouchTooltipData(
                              getTooltipColor: (group) => Colors.white,
                              getTooltipItem: (group, groupIndex, rod, rodIndex) {
                                return BarTooltipItem(
                                  '${labels[group.x]}\n',
                                  const TextStyle(fontWeight: FontWeight.bold, color: Colors.black87),
                                  children: [
                                    TextSpan(
                                      text: '${rod.toY.toStringAsFixed(2)} L.E',
                                      style: TextStyle(color: color, fontWeight: FontWeight.w600),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ),
                          titlesData: FlTitlesData(
                            leftTitles: AxisTitles(
                              sideTitles: SideTitles(
                                showTitles: true,
                                reservedSize: 36,
                                getTitlesWidget: (value, meta) {
                                  return Text(
                                    value == 0 ? '' : value.toInt().toString(),
                                    style: const TextStyle(fontSize: 11, color: Colors.black54),
                                  );
                                },
                              ),
                            ),
                            bottomTitles: AxisTitles(
                              sideTitles: SideTitles(
                                showTitles: true,
                                getTitlesWidget: (double value, TitleMeta meta) {
                                  int idx = value.toInt();
                                  if (idx < 0 || idx >= labels.length) return const SizedBox.shrink();
                                  return Padding(
                                    padding: const EdgeInsets.only(top: 8.0),
                                    child: Text(labels[idx], style: const TextStyle(fontSize: 11, color: Colors.black87)),
                                  );
                                },
                              ),
                            ),
                            rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                            topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                          ),
                          gridData: FlGridData(
                            show: true,
                            drawVerticalLine: false,
                            getDrawingHorizontalLine: (value) => FlLine(
                              color: Colors.grey.shade200,
                              strokeWidth: 1,
                            ),
                          ),
                          borderData: FlBorderData(show: false),
                          barGroups: List.generate(groupCount, (i) => BarChartGroupData(x: i, barRods: [chartData[i]], showingTooltipIndicators: [])),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Divider(color: Colors.grey.shade200, thickness: 1),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Text(
                          'Total:',
                          style: GoogleFonts.orbitron(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${totalSales.toStringAsFixed(2)} L.E',
                          style: GoogleFonts.orbitron(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: color,
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  String _getRangeLabel(String range) {
    switch (range) {
      case 'today':
        return 'Today';
      case 'week':
        return 'Last Week';
      case 'month':
        return 'Last Month';
      case 'year':
        return 'Last Year';
      default:
        return 'Last 6 Months';
    }
  }
}