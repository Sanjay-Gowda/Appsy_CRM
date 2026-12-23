import 'package:material_ui/material_ui.dart';
import '../models/lead.dart';
import '../utils/date_utils.dart';

class SiteVisitCalendar extends StatefulWidget {
  final List<Lead> leads;
  final DateTime? Function(Lead lead) nextFollowUpDate;

  const SiteVisitCalendar({
    super.key,
    required this.leads,
    required this.nextFollowUpDate,
  });

  @override
  State<SiteVisitCalendar> createState() => _SiteVisitCalendarState();
}

class _SiteVisitCalendarState extends State<SiteVisitCalendar> {
  late DateTime _focusedMonth;
  late int _selectedDay;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _focusedMonth = DateTime(now.year, now.month, 1);
    _selectedDay = now.day;
  }

  List<Lead> _leadsForDay(DateTime day) {
    return widget.leads.where((l) {
      final dt = widget.nextFollowUpDate(l);
      if (dt == null) return false;
      return isSameDay(dt, day);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final daysInMonth = DateTime(
      _focusedMonth.year,
      _focusedMonth.month + 1,
      0,
    ).day;
    final firstWeekday = DateTime(
      _focusedMonth.year,
      _focusedMonth.month,
      1,
    ).weekday; // 1..7
    final leading = firstWeekday - 1;
    final totalCells = leading + daysInMonth;
    final weeks = (totalCells / 7).ceil();

    final selectedDate = DateTime(
      _focusedMonth.year,
      _focusedMonth.month,
      _selectedDay,
    );
    final dayLeads = _leadsForDay(selectedDate);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            IconButton(
              icon: const Icon(Icons.chevron_left),
              onPressed: () {
                setState(() {
                  _focusedMonth = DateTime(
                    _focusedMonth.year,
                    _focusedMonth.month - 1,
                    1,
                  );
                  _selectedDay = 1;
                });
              },
            ),
            Expanded(
              child: Center(
                child: Text(
                  '${_monthName(_focusedMonth.month)} ${_focusedMonth.year}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.chevron_right),
              onPressed: () {
                setState(() {
                  _focusedMonth = DateTime(
                    _focusedMonth.year,
                    _focusedMonth.month + 1,
                    1,
                  );
                  _selectedDay = 1;
                });
              },
            ),
          ],
        ),
        const SizedBox(height: 6),
        _weekHeader(),
        const SizedBox(height: 6),
        Column(
          children: List.generate(weeks, (row) {
            return Row(
              children: List.generate(7, (col) {
                final index = row * 7 + col;
                final day = index - leading + 1;
                if (day < 1 || day > daysInMonth) {
                  return _emptyCell();
                }
                final date = DateTime(
                  _focusedMonth.year,
                  _focusedMonth.month,
                  day,
                );
                final hasVisit = _leadsForDay(date).isNotEmpty;
                final isSelected = day == _selectedDay;
                return Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _selectedDay = day),
                    child: Container(
                      height: 36,
                      margin: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? Colors.blueGrey.shade100
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                        border: hasVisit
                            ? Border.all(color: Colors.blueGrey.shade400)
                            : null,
                      ),
                      child: Center(
                        child: Text(
                          day.toString(),
                          style: TextStyle(
                            fontWeight: hasVisit
                                ? FontWeight.w600
                                : FontWeight.w400,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            );
          }),
        ),
        const SizedBox(height: 10),
        Text(
          'Visits on ${formatDateTime(selectedDate).split(" • ").first}',
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        ),
        const SizedBox(height: 6),
        if (dayLeads.isEmpty)
          const Text(
            'No visits scheduled',
            style: TextStyle(color: Colors.grey),
          )
        else
          ...dayLeads.map((lead) {
            final dt = widget.nextFollowUpDate(lead);
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  const Icon(Icons.location_on_outlined, size: 16),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      lead.name,
                      style: const TextStyle(fontWeight: FontWeight.w500),
                    ),
                  ),
                  if (dt != null)
                    Text(
                      formatDateTime(dt).split(' • ').last,
                      style: TextStyle(color: Colors.grey.shade700),
                    ),
                ],
              ),
            );
          }),
      ],
    );
  }

  Widget _weekHeader() {
    const labels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    return Row(
      children: labels.map((d) {
        return Expanded(
          child: Center(
            child: Text(
              d,
              style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _emptyCell() {
    return const Expanded(child: SizedBox(height: 36));
  }

  String _monthName(int month) {
    const names = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return names[month - 1];
  }
}
