import 'package:heart_monitor_app/admin pages/core/constants/color_constants.dart';
import 'package:heart_monitor_app/admin pages/models/daily_info_model.dart';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

class MiniInformationWidget extends StatefulWidget {
  const MiniInformationWidget({
    Key? key,
    required this.dailyData,
  }) : super(key: key);
  final DailyInfoModel dailyData;

  @override
  _MiniInformationWidgetState createState() => _MiniInformationWidgetState();
}

int _value = 1;

class _MiniInformationWidgetState extends State<MiniInformationWidget> {
  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: Container(
        padding: EdgeInsets.all(defaultPadding),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: const BorderRadius.all(Radius.circular(10)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 10,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: EdgeInsets.all(defaultPadding * 0.75),
                  height: 45,  // Slightly larger for better visibility
                  width: 45,
                  decoration: BoxDecoration(
                    color: widget.dailyData.color!.withOpacity(0.12),  // Slightly more opaque
                    borderRadius: const BorderRadius.all(Radius.circular(10)),
                  ),
                  child: Icon(
                    widget.dailyData.icon,
                    color: widget.dailyData.color,
                    size: 20,  // Slightly larger icon
                  ),
                ),
                Material(
                  color: Colors.transparent,
                  child: DropdownButton(
                    icon: Icon(Icons.more_vert, size: 20),
                    underline: SizedBox(),
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w500,  // Medium weight for better readability
                    ),
                    value: _value,
                    items: [
                      DropdownMenuItem(
                        child: Text("Daily"),
                        value: 1,
                      ),
                      DropdownMenuItem(
                        child: Text("Weekly"),
                        value: 2,
                      ),
                      DropdownMenuItem(
                        child: Text("Monthly"),
                        value: 3,
                      ),
                    ],
                    onChanged: (int? value) {
                      setState(() {
                        _value = value!;
                      });
                    },
                  ),
                ),
              ],
            ),
            SizedBox(height: defaultPadding),  // Consistent spacing
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  flex: 2,
                  child: Text(
                    widget.dailyData.title!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                ),
                SizedBox(width: defaultPadding),
                SizedBox(
                  width: 90,  // Slightly wider for better visualization
                  height: 35,  // Fixed height for consistency
                  child: LineChartWidget(
                    colors: widget.dailyData.colors,
                    spotsData: widget.dailyData.spots,
                  ),
                ),
              ],
            ),
            SizedBox(height: defaultPadding),  // Consistent spacing
            ProgressLine(
              color: widget.dailyData.color!,
              percentage: widget.dailyData.percentage!,
            ),
            SizedBox(height: defaultPadding * 0.5),  // Smaller spacing for related content
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    "${widget.dailyData.volumeData}",
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Colors.white70,
                      height: 1.5,  // Better line height
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                SizedBox(width: defaultPadding),
                Text(
                  widget.dailyData.totalStorage!,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w500,  // Medium weight for emphasis
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class LineChartWidget extends StatelessWidget {
  const LineChartWidget({
    Key? key,
    required this.colors,
    required this.spotsData,
  }) : super(key: key);
  final List<Color>? colors;
  final List<FlSpot>? spotsData;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Container(
          width: 80,
          height: 30,
          child: LineChart(
            LineChartData(
              lineBarsData: [
                LineChartBarData(
                  spots: spotsData ?? [], // Fixed for null safety
                  belowBarData: BarAreaData(show: false),
                  aboveBarData: BarAreaData(show: false),
                  isCurved: true,
                  dotData: FlDotData(show: false),
                  color: colors?.first ?? primaryColor,// Fixed for null safety
                  barWidth: 3,
                ),
              ],
              lineTouchData: LineTouchData(enabled: false),
              titlesData: FlTitlesData(show: false),
              // Removed the deprecated axisTitleData:
              // axisTitleData: FlAxisTitleData(show: false),
              gridData: FlGridData(show: false),
              borderData: FlBorderData(show: false),
            ),
            ),
        ),
      ],
    );
  }
}

class ProgressLine extends StatelessWidget {
  const ProgressLine({
    Key? key,
    this.color = primaryColor,
    required this.percentage,
  }) : super(key: key);

  final Color color;
  final int percentage;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Container(
          width: double.infinity,
          height: 5,
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.all(Radius.circular(10)),
          ),
        ),
        LayoutBuilder(
          builder: (context, constraints) => Container(
            width: constraints.maxWidth * (percentage / 100),
            height: 5,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.all(Radius.circular(10)),
            ),
          ),
        ),
      ],
    );
  }
}
