import 'package:heart_monitor_app/admin pages/core/constants/color_constants.dart';
import 'package:heart_monitor_app/admin pages/core/models/data.dart';
import 'package:heart_monitor_app/admin pages/screens/dashboard/components/calendar_list_widget.dart';

import 'package:flutter/material.dart';

import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';

class CalendarWidget extends StatefulWidget {
  @override
  _CalendarWidgetState createState() => _CalendarWidgetState();
}

class _CalendarWidgetState extends State<CalendarWidget> {
  List<CalendarData> _selectedDate = [];

  DateTime _focusedDay = DateTime.now();
  DateTime _selectedDay = DateTime.now();

  List<CalendarData> _eventLoader(DateTime date) {
    return calendarData
        .where((element) => isSameDay(date, element.date))
        .toList();
  }

  void _onDaySelected(DateTime selectedDay, DateTime focusedDay) {
    if (!isSameDay(_selectedDay, selectedDay)) {
      setState(() {
        if (selectedDay.isAfter(DateTime.utc(2018)) && 
            selectedDay.isBefore(DateTime.utc(2025))) {
          _selectedDay = selectedDay;
          _focusedDay = focusedDay;
          _selectedDate = calendarData
              .where((element) => isSameDay(selectedDay, element.date))
              .toList();
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_focusedDay.isAfter(DateTime.utc(2025))) {
      _focusedDay = DateTime.utc(2025);
    } else if (_focusedDay.isBefore(DateTime.utc(2018))) {
      _focusedDay = DateTime.utc(2018);
    }
    
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      padding: EdgeInsets.all(10),
      child: Material(
        color: Colors.transparent,
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "${DateFormat("MMM, yyyy").format(_focusedDay)}",
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: Colors.black87,
                  ),
                ),
                Row(
                  children: [
                    InkWell(
                      onTap: () {
                        setState(() {
                          final newDate = DateTime(_focusedDay.year, _focusedDay.month - 1);
                          if (newDate.isAfter(DateTime.utc(2018)) || isSameDay(newDate, DateTime.utc(2018))) {
                            _focusedDay = newDate;
                          }
                        });
                      },
                      child: Icon(
                        Icons.chevron_left,
                        color: greenColor,
                      ),
                    ),
                    InkWell(
                      onTap: () {
                        setState(() {
                          final newDate = DateTime(_focusedDay.year, _focusedDay.month + 1);
                          if (newDate.isBefore(DateTime.utc(2025)) || isSameDay(newDate, DateTime.utc(2025))) {
                            _focusedDay = newDate;
                          }
                        });
                      },
                      child: Icon(
                        Icons.chevron_right,
                        color: greenColor,
                      ),
                    ),
                  ],
                )
              ],
            ),
            SizedBox(
              height: 10,
            ),
            TableCalendar<CalendarData>(
                selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
                focusedDay: _focusedDay,
                firstDay: DateTime.utc(2018),
                lastDay: DateTime.utc(2025),
                headerVisible: false,
                onDaySelected: _onDaySelected,
                onFormatChanged: (result) {},
                daysOfWeekStyle: DaysOfWeekStyle(
                  dowTextFormatter: (date, locale) {
                    return DateFormat("EEE").format(date).toUpperCase();
                  },
                  weekendStyle: TextStyle(fontWeight: FontWeight.bold),
                  weekdayStyle: TextStyle(fontWeight: FontWeight.bold),
                ),
                onPageChanged: (day) {
                  _focusedDay = day;
                  setState(() {});
                },
                calendarStyle: CalendarStyle(
                  todayDecoration: BoxDecoration(
                    color: greenColor,
                    shape: BoxShape.circle,
                  ),
                  markerDecoration: BoxDecoration(
                    color: greenColor,
                    shape: BoxShape.circle,
                  ),
                ),
                eventLoader: _eventLoader),
            SizedBox(
              height: 8,
            ),
            CalendartList(datas: _selectedDate),
          ],
        ),
      ),
    );
  }
}
