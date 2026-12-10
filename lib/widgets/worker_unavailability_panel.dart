import '../l10n/mobile_strings.dart';
import '../l10n/mobile_labels.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/worker_availability_service.dart';
import '../services/worker_unavailability_service.dart';

class WorkerUnavailabilityPanel extends StatelessWidget {
  const WorkerUnavailabilityPanel(
      {super.key, required this.workerId, required this.profile});

  final String workerId;
  final Map<String, dynamic> profile;

  String _date(BuildContext context, DateTime value) =>
      const DefaultMaterialLocalizations().formatMediumDate(value);

  String _effectiveLabel(Map<String, dynamic> data, BuildContext context) {
    final strings = mobileStrings(context);
    final status =
        (data['effectiveAvailabilityStatus'] ?? 'unknown').toString();
    final from = WorkerAvailabilityService.availableFrom({
      WorkerAvailabilityService.dateField: data['effectiveAvailableFrom'],
    });
    return switch (status) {
      'available_now' => strings.availableNow,
      'available_from' => from == null
          ? strings.availableLater
          : strings.availableFromDate(_date(context, from)),
      'busy' => from == null
          ? strings.busy
          : strings.busyUntil(
              _date(context, from.subtract(const Duration(days: 1)))),
      'unavailable' => from == null
          ? strings.unavailable
          : strings.unavailableUntil(
              _date(context, from.subtract(const Duration(days: 1)))),
      'not_looking' => strings.notLooking,
      _ => strings.availabilityUnconfirmed,
    };
  }

  Future<void> _edit(
      BuildContext context, WorkerUnavailablePeriod? period) async {
    var start = period?.start ?? DateTime.now();
    var end = period?.end ?? start;
    var type = period?.type ?? 'holiday';
    final note = TextEditingController(text: period?.note ?? '');
    final service = WorkerUnavailabilityService();
    try {
      await showDialog<void>(
          context: context,
          builder: (dialogContext) => StatefulBuilder(
              builder: (context, setDialogState) => AlertDialog(
                    title: Text(period == null
                        ? mobileStrings(context).addUnavailablePeriod
                        : mobileStrings(context).editUnavailablePeriod),
                    content: SizedBox(
                        width: 400,
                        child: SingleChildScrollView(
                            child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                              OutlinedButton.icon(
                                  onPressed: () async {
                                    final picked = await showDatePicker(
                                        context: dialogContext,
                                        initialDate: start,
                                        firstDate: DateTime.now()
                                            .subtract(const Duration(days: 1)),
                                        lastDate: DateTime.now()
                                            .add(const Duration(days: 730)));
                                    if (picked != null) {
                                      setDialogState(() {
                                        start = picked;
                                        if (end.isBefore(start)) end = start;
                                      });
                                    }
                                  },
                                  icon:
                                      const Icon(Icons.calendar_today_outlined),
                                  label:
                                      Text('From: ${_date(context, start)}')),
                              OutlinedButton.icon(
                                  onPressed: () async {
                                    final picked = await showDatePicker(
                                        context: dialogContext,
                                        initialDate:
                                            end.isBefore(start) ? start : end,
                                        firstDate: start,
                                        lastDate: start
                                            .add(const Duration(days: 730)));
                                    if (picked != null) {
                                      setDialogState(() => end = picked);
                                    }
                                  },
                                  icon: const Icon(Icons.event_outlined),
                                  label: Text('To: ${_date(context, end)}')),
                              DropdownButtonFormField<String>(
                                  initialValue: type,
                                  decoration: InputDecoration(
                                      labelText: mobileStrings(context).type),
                                  items: [
                                    DropdownMenuItem(
                                        value: 'holiday',
                                        child: Text(
                                            mobileStrings(context).holiday)),
                                    DropdownMenuItem(
                                        value: 'personal',
                                        child: Text(
                                            mobileStrings(context).personal)),
                                    DropdownMenuItem(
                                        value: 'external_work',
                                        child: Text(mobileStrings(context)
                                            .externalWork)),
                                    DropdownMenuItem(
                                        value: 'other',
                                        child:
                                            Text(mobileStrings(context).other)),
                                  ],
                                  onChanged: (value) {
                                    if (value != null) {
                                      setDialogState(() => type = value);
                                    }
                                  }),
                              TextField(
                                  controller: note,
                                  maxLength: 500,
                                  decoration: InputDecoration(
                                      labelText:
                                          mobileStrings(context).optionalNote)),
                            ]))),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          child: Text(mobileStrings(context).cancel)),
                      FilledButton(
                          onPressed: () async {
                            try {
                              await service.save(
                                  workerId: workerId,
                                  id: period?.id,
                                  start: start,
                                  end: end,
                                  type: type,
                                  note: note.text);
                              if (dialogContext.mounted) {
                                Navigator.pop(dialogContext);
                              }
                            } catch (_) {
                              if (dialogContext.mounted) {
                                ScaffoldMessenger.of(dialogContext)
                                    .showSnackBar(SnackBar(
                                        content: Text(mobileStrings(context)
                                            .unavailableSaveError)));
                              }
                            }
                          },
                          child: Text(mobileStrings(context).save)),
                    ],
                  )));
    } finally {
      note.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final service = WorkerUnavailabilityService();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(mobileStrings(context)
          .currentPreference(mobileProfileAvailability(context, profile))),
      StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection('worker_discovery')
              .doc(workerId)
              .snapshots(),
          builder: (context, snapshot) {
            final data = snapshot.data?.data();
            if (data == null) {
              return Text(mobileStrings(context).checkingAvailability);
            }
            final source = data['effectiveAvailabilityReason'];
            final strings = mobileStrings(context);
            return Text([
              strings.labelValue(
                  strings.currentStatus, _effectiveLabel(data, context)),
              if (source == 'assignment') strings.scheduledWork,
            ].join(' · '));
          }),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(
            child: Text(mobileStrings(context).unavailablePeriods,
                style: const TextStyle(fontWeight: FontWeight.w700))),
        IconButton(
            tooltip: mobileStrings(context).addUnavailablePeriod,
            onPressed: () => _edit(context, null),
            icon: const Icon(Icons.add)),
      ]),
      StreamBuilder<List<WorkerUnavailablePeriod>>(
          stream: service.watchOwn(workerId),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Text(mobileStrings(context).couldNotLoadPeriods);
            }
            final periods = snapshot.data ?? const <WorkerUnavailablePeriod>[];
            if (periods.isEmpty) {
              return Text(mobileStrings(context).noUnavailablePeriods);
            }
            return Column(children: [
              for (final period in periods)
                ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                        '${_date(context, period.start)} – ${_date(context, period.end)}'),
                    subtitle: Text([
                      period.type.replaceAll('_', ' '),
                      period.note
                    ].where((text) => text.isNotEmpty).join(' · ')),
                    trailing: Wrap(children: [
                      IconButton(
                          tooltip: mobileStrings(context).editPeriod,
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: () => _edit(context, period)),
                      IconButton(
                          tooltip: mobileStrings(context).deletePeriod,
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () async {
                            final yes = await showDialog<bool>(
                                context: context,
                                builder: (context) => AlertDialog(
                                        title: Text(mobileStrings(context)
                                            .deleteUnavailablePeriod),
                                        actions: [
                                          TextButton(
                                              onPressed: () =>
                                                  Navigator.pop(context, false),
                                              child: Text(mobileStrings(context)
                                                  .cancel)),
                                          FilledButton(
                                              onPressed: () =>
                                                  Navigator.pop(context, true),
                                              child: Text(mobileStrings(context)
                                                  .delete)),
                                        ]));
                            if (yes != true) return;
                            try {
                              await service.delete(workerId, period.id);
                            } catch (_) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                        content: Text(mobileStrings(context)
                                            .couldNotDeletePeriod)));
                              }
                            }
                          }),
                    ])),
            ]);
          }),
    ]);
  }
}
