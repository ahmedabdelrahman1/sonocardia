import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';

class PatientAnalyticsPage extends StatelessWidget {
  // Example data for heart activity over time
  final List<FlSpot> heartRateData = [
    FlSpot(0, 80),
    FlSpot(1, 85),
    FlSpot(2, 82),
    FlSpot(3, 88),
    FlSpot(4, 90),
    FlSpot(5, 87),
    FlSpot(6, 85),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Patient Analytics'),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Heart Rate Over Time',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: 300,
              child: LineChart(
                LineChartData(
                  gridData: FlGridData(show: true),
                  titlesData: FlTitlesData(show: true),
                  borderData: FlBorderData(show: true),
                  lineBarsData: [
                    LineChartBarData(
                      spots: heartRateData,
                      isCurved: true,
                      color: Colors.red,
                      dotData: FlDotData(show: true),
                      belowBarData: BarAreaData(show: true),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Recent Activity',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: ListView.builder(
                itemCount: heartRateData.length,
                itemBuilder: (context, index) {
                  return ListTile(
                    title: Text('Day ${heartRateData[index].x.toInt()}'),
                    subtitle: Text('Heart Rate: ${heartRateData[index].y.toInt()} bpm'),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}