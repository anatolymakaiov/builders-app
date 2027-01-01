import '../l10n/mobile_strings.dart';
import 'package:flutter/material.dart';
import '../theme/mobile_control_sizes.dart';
import 'mobile_numeric_time_picker.dart';

import '../services/operational_calendar.dart';

const mobileCalendarAlerts = <int, String>{
  -1: 'None',
  5: '5 minutes before',
  10: '10 minutes before',
  15: '15 minutes before',
  30: '30 minutes before',
  60: '1 hour before',
  120: '2 hours before',
  1440: '1 day before',
  2880: '2 days before',
  10080: '1 week before',
};

String mobileCalendarEventTimeLabel(CalendarEvent event,
    {String allDay = 'All day'}) {
  if (event.allDay) return allDay;
  String time(DateTime value) =>
      '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
  final start = time(event.date);
  return event.end == null ? start : '$start–${time(event.end!)}';
}

class MobileCalendarDraft {
  const MobileCalendarDraft({
    required this.title,
    required this.start,
    required this.end,
    required this.reminder,
    required this.alertMinutes,
    required this.notes,
  });

  final String title;
  final DateTime start;
  final DateTime end;
  final bool reminder;
  final int alertMinutes;
  final String notes;
}

Future<MobileCalendarDraft?> showMobileCalendarEditor(
    BuildContext context, DateTime day,
    {MobileCalendarDraft? initial}) async {
  final choice = initial?.reminder ??
      await showModalBottomSheet<bool>(
        context: context,
        builder: (context) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(
              leading: const Icon(Icons.event_outlined),
              title: Text(mobileStrings(context).event),
              onTap: () => Navigator.pop(context, false),
            ),
            ListTile(
              leading: const Icon(Icons.notifications_outlined),
              title: Text(mobileStrings(context).reminder),
              onTap: () => Navigator.pop(context, true),
            ),
          ]),
        ),
      );
  if (choice == null || !context.mounted) return null;
  return showModalBottomSheet<MobileCalendarDraft>(
    context: context,
    isScrollControlled: true,
    builder: (_) =>
        _CalendarEditor(day: day, reminder: choice, initial: initial),
  );
}

class _CalendarEditor extends StatefulWidget {
  const _CalendarEditor(
      {required this.day, required this.reminder, this.initial});
  final DateTime day;
  final bool reminder;
  final MobileCalendarDraft? initial;

  @override
  State<_CalendarEditor> createState() => _CalendarEditorState();
}

class _CalendarEditorState extends State<_CalendarEditor> {
  final title = TextEditingController();
  final notes = TextEditingController();
  late DateTime start;
  late DateTime end;
  int alert = -1;
  String? error;

  @override
  void initState() {
    super.initState();
    title.text = widget.initial?.title ?? '';
    notes.text = widget.initial?.notes ?? '';
    alert = widget.initial?.alertMinutes ?? -1;
    start = widget.initial?.start ??
        DateTime(widget.day.year, widget.day.month, widget.day.day, 9);
    end = widget.initial?.end ??
        DateTime(widget.day.year, widget.day.month, widget.day.day,
            widget.reminder ? 9 : 10);
  }

  @override
  void dispose() {
    title.dispose();
    notes.dispose();
    super.dispose();
  }

  Future<void> _pickDateTime(bool forStart) async {
    final original = forStart ? start : end;
    final date = await showDatePicker(
      context: context,
      initialDate: original,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (date == null || !mounted) return;
    final time = await showMobileNumericTimePicker(
        context: context, initialTime: TimeOfDay.fromDateTime(original));
    if (time == null || !mounted) return;
    final value =
        DateTime(date.year, date.month, date.day, time.hour, time.minute);
    setState(() {
      if (forStart) {
        start = value;
      } else {
        end = value;
      }
      error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    const dates = DefaultMaterialLocalizations();
    final s = mobileStrings(context);
    String alertLabel(int minutes) => switch (minutes) {
          _
              when s.localeName == 'en' &&
                  mobileCalendarAlerts.containsKey(minutes) =>
            mobileCalendarAlerts[minutes]!,
          -1 => s.noAlert,
          0 => s.atTime,
          60 => s.oneHourBefore,
          120 => s.twoHoursBefore,
          1440 => s.oneDayBefore,
          2880 => s.twoDaysBefore,
          10080 => s.oneWeekBefore,
          _ => s.minutesBefore(minutes),
        };
    String label(DateTime value) =>
        '${dates.formatMediumDate(value)}  ${dates.formatTimeOfDay(TimeOfDay.fromDateTime(value), alwaysUse24HourFormat: true)}';
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
            16, 16, 16, MediaQuery.viewInsetsOf(context).bottom + 16),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(
                widget.reminder
                    ? mobileStrings(context).newReminder
                    : mobileStrings(context).newEvent,
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            TextField(
              key: const Key('calendar-title'),
              controller: title,
              maxLength: 120,
              decoration:
                  InputDecoration(labelText: mobileStrings(context).title),
            ),
            ListTile(
              title: Text(mobileStrings(context).start),
              subtitle: Text(label(start)),
              trailing: const Icon(Icons.edit_calendar_outlined),
              onTap: () => _pickDateTime(true),
            ),
            if (!widget.reminder)
              ListTile(
                title: Text(mobileStrings(context).end),
                subtitle: Text(label(end)),
                trailing: const Icon(Icons.edit_calendar_outlined),
                onTap: () => _pickDateTime(false),
              ),
            DropdownButtonFormField<int>(
              initialValue: alert,
              decoration:
                  InputDecoration(labelText: mobileStrings(context).alert),
              items: [
                if (!mobileCalendarAlerts.containsKey(alert))
                  DropdownMenuItem(
                      value: alert, child: Text(alertLabel(alert))),
                for (final choice in mobileCalendarAlerts.entries)
                  DropdownMenuItem(
                      value: choice.key, child: Text(alertLabel(choice.key))),
              ],
              onChanged: (value) => setState(() => alert = value ?? -1),
            ),
            if (!widget.reminder)
              TextField(
                controller: notes,
                maxLines: 2,
                maxLength: 1000,
                decoration: InputDecoration(
                    labelText: mobileStrings(context).notesOptional),
              ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(s.calendarTitleDatesError,
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () {
                  final last = widget.reminder ? start : end;
                  if (title.text.trim().isEmpty || last.isBefore(start)) {
                    setState(
                        () => error = 'Enter a title and check the dates.');
                    return;
                  }
                  Navigator.pop(
                      context,
                      MobileCalendarDraft(
                        title: title.text.trim(),
                        start: start,
                        end: last,
                        reminder: widget.reminder,
                        alertMinutes: alert,
                        notes: notes.text.trim(),
                      ));
                },
                child: Text(mobileStrings(context).save),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class MobileCalendarView extends StatefulWidget {
  const MobileCalendarView({
    super.key,
    required this.selected,
    required this.events,
    required this.onSelect,
    required this.onMove,
    required this.onRefresh,
    required this.onCreate,
    this.leading,
    this.onExportAssignment,
    this.onEditManual,
    this.canEditManual,
    this.compactSearch = false,
  });

  final DateTime selected;
  final Future<List<CalendarEvent>> events;
  final ValueChanged<DateTime> onSelect;
  final ValueChanged<int> onMove;
  final Future<void> Function() onRefresh;
  final Future<void> Function(MobileCalendarDraft) onCreate;
  final Widget? leading;
  final ValueChanged<CalendarEvent>? onExportAssignment;
  final Future<void> Function(CalendarEvent, MobileCalendarDraft)? onEditManual;
  final bool Function(CalendarEvent)? canEditManual;
  final bool compactSearch;

  @override
  State<MobileCalendarView> createState() => _MobileCalendarViewState();
}

class _MobileCalendarViewState extends State<MobileCalendarView> {
  String query = '';
  bool searching = false;

  @override
  Widget build(BuildContext context) {
    final range = CalendarRange.month(widget.selected);
    final dayCount = range.end.difference(range.start).inDays;
    final theme = Theme.of(context);
    const light = Colors.white;
    return FutureBuilder<List<CalendarEvent>>(
      future: widget.events,
      builder: (context, snapshot) {
        final all = snapshot.data ?? const <CalendarEvent>[];
        if (snapshot.hasError) {
          return Center(
              child: TextButton(
                  onPressed: widget.onRefresh,
                  child: Text(mobileStrings(context).calendarLoadError)));
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final searchingTitles = query.trim().isNotEmpty;
        final dayEvents = all
            .where((event) =>
                (searchingTitles ||
                    CalendarRange.day(widget.selected).contains(event.date)) &&
                event.title.toLowerCase().contains(query.trim().toLowerCase()))
            .toList()
          ..sort((a, b) => a.date.compareTo(b.date));
        return RefreshIndicator(
          onRefresh: widget.onRefresh,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 18),
            children: [
              if (widget.leading != null) widget.leading!,
              Row(children: [
                IconButton(
                  tooltip: mobileStrings(context).previousMonth,
                  onPressed: () => widget.onMove(-1),
                  icon: const Icon(Icons.chevron_left, color: light),
                ),
                Expanded(
                    child: Text(
                        MaterialLocalizations.of(context)
                            .formatMonthYear(widget.selected),
                        style: theme.textTheme.titleLarge
                            ?.copyWith(color: light))),
                IconButton(
                  tooltip: mobileStrings(context).nextMonth,
                  onPressed: () => widget.onMove(1),
                  icon: const Icon(Icons.chevron_right, color: light),
                ),
                IconButton(
                  tooltip: mobileStrings(context).searchCalendar,
                  onPressed: () => setState(() => searching = !searching),
                  icon: const Icon(Icons.search, color: light),
                ),
                IconButton(
                  key: const Key('calendar-create'),
                  tooltip: mobileStrings(context).createCalendarEntry,
                  onPressed: () async {
                    final draft = await showMobileCalendarEditor(
                        context, widget.selected);
                    if (draft != null && context.mounted) {
                      await widget.onCreate(draft);
                    }
                  },
                  icon: const Icon(Icons.add, color: light),
                ),
              ]),
              if (searching)
                TextField(
                  autofocus: true,
                  decoration: widget.compactSearch
                      ? InputDecoration(
                          hintText: mobileStrings(context).searchEventTitles,
                          prefixIcon: const Icon(Icons.search),
                          isDense: true,
                          constraints: const BoxConstraints(
                              minHeight: mobileCompactControlHeight),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: mobileCompactControlHorizontalPadding,
                              vertical: mobileCompactControlVerticalPadding),
                        )
                      : InputDecoration(
                          hintText: mobileStrings(context).searchEventTitles,
                          prefixIcon: const Icon(Icons.search)),
                  onChanged: (value) => setState(() => query = value),
                ),
              Row(children: [
                for (final label in ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
                  Expanded(
                      child: Center(
                          child: Text(label,
                              style: const TextStyle(
                                  color: light, fontWeight: FontWeight.w700)))),
              ]),
              const SizedBox(height: 6),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: dayCount,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 7, mainAxisExtent: 74),
                itemBuilder: (context, index) {
                  final day = range.start.add(Duration(days: index));
                  final entries = all
                      .where((event) =>
                          CalendarRange.day(day).contains(event.date))
                      .toList();
                  final selected =
                      CalendarRange.day(day).contains(widget.selected);
                  final inMonth = day.month == widget.selected.month;
                  return InkWell(
                    key:
                        Key('calendar-day-${day.year}-${day.month}-${day.day}'),
                    onTap: () => widget.onSelect(day),
                    child: Container(
                      margin: const EdgeInsets.all(2),
                      padding: const EdgeInsets.fromLTRB(4, 3, 4, 2),
                      decoration: BoxDecoration(
                        color: selected
                            ? const Color(0xFFE4F2FF)
                            : const Color(0xAA092537),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                            color: selected
                                ? light
                                : light.withValues(alpha: .4)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${day.day}',
                              style: TextStyle(
                                  color: selected
                                      ? Colors.black
                                      : (inMonth
                                          ? light
                                          : light.withValues(alpha: .5)),
                                  fontWeight: FontWeight.w700)),
                          for (final event in entries.take(2))
                            Text(event.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 9,
                                    color: selected ? Colors.black87 : light)),
                          if (entries.length > 2)
                            Text('+${entries.length - 2}',
                                style: TextStyle(
                                    fontSize: 9,
                                    color: selected ? Colors.black87 : light)),
                          const Spacer(),
                          if (entries.isNotEmpty)
                            Align(
                                alignment: Alignment.bottomRight,
                                child: Icon(Icons.notifications_none,
                                    size: 12,
                                    color: selected ? Colors.black87 : light)),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
              Text(
                  searchingTitles
                      ? mobileStrings(context).searchResults
                      : MaterialLocalizations.of(context)
                          .formatMediumDate(widget.selected),
                  style: theme.textTheme.titleMedium?.copyWith(color: light)),
              if (dayEvents.isEmpty)
                ListTile(
                    title: Text(mobileStrings(context).noEventsToday,
                        style: const TextStyle(color: light))),
              for (final event in dayEvents)
                ListTile(
                  title: Text(event.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: light)),
                  subtitle: Text(
                      [
                        mobileCalendarEventTimeLabel(event,
                            allDay: mobileStrings(context).allDay),
                        event.type == CalendarEventType.manual
                            ? event.eventType
                            : event.typeLabel,
                        event.siteName,
                        event.trade,
                        if (searchingTitles)
                          MaterialLocalizations.of(context)
                              .formatMediumDate(event.date),
                      ].where((part) => part.isNotEmpty).toSet().join(' · '),
                      style: TextStyle(color: light.withValues(alpha: .75))),
                  trailing: widget.onExportAssignment != null &&
                          {
                            CalendarEventType.assignmentStart,
                            CalendarEventType.assignmentOngoing,
                            CalendarEventType.assignmentFinish,
                          }.contains(event.type)
                      ? IconButton(
                          tooltip: mobileStrings(context).addToCalendar,
                          icon: const Icon(Icons.event_available_outlined,
                              color: light),
                          onPressed: () => widget.onExportAssignment!(event),
                        )
                      : null,
                  onTap: () => showDialog<void>(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: Text(event.title),
                      content: Text([
                        event.description,
                        event.siteName,
                        event.trade
                      ].where((part) => part.isNotEmpty).join('\n')),
                      actions: [
                        if (widget.onEditManual != null &&
                            event.type == CalendarEventType.manual &&
                            (widget.canEditManual?.call(event) ?? true))
                          TextButton(
                            onPressed: () async {
                              Navigator.pop(context);
                              final draft = await showMobileCalendarEditor(
                                this.context,
                                event.date,
                                initial: MobileCalendarDraft(
                                  title: event.title,
                                  start: event.date,
                                  end: event.end ?? event.date,
                                  reminder: event.eventType == 'reminder',
                                  alertMinutes: event.alertMinutes,
                                  notes: event.description,
                                ),
                              );
                              if (draft != null && mounted) {
                                await widget.onEditManual!(event, draft);
                              }
                            },
                            child: Text(mobileStrings(context).edit),
                          ),
                        TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: Text(mobileStrings(context).close))
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
