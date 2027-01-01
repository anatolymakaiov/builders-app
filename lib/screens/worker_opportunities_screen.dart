import '../l10n/mobile_strings.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:test_app/theme/app_cards.dart' show PaperCard;

import '../models/job.dart';
import '../services/vacancy_invitation_service.dart';
import 'job_details_screen.dart';

class WorkerOpportunitiesScreen extends StatefulWidget {
  const WorkerOpportunitiesScreen({super.key, required this.workerId});
  final String workerId;

  @override
  State<WorkerOpportunitiesScreen> createState() =>
      _WorkerOpportunitiesScreenState();
}

class _WorkerOpportunitiesScreenState extends State<WorkerOpportunitiesScreen> {
  final service = VacancyInvitationService();
  late Stream<List<VacancyInvitation>> invitations;
  late final Stream<User?> authStream;
  String? busyId;

  @override
  void initState() {
    super.initState();
    authStream = FirebaseAuth.instance.userChanges();
    invitations = service.watchMine(widget.workerId);
  }

  Future<void> _open(VacancyInvitation invitation,
      {bool applyImmediately = false}) async {
    if (busyId != null) return;
    setState(() => busyId = invitation.id);
    try {
      final status = await service.respond(invitation.id, 'viewed');
      if (!mounted ||
          FirebaseAuth.instance.currentUser?.uid != widget.workerId) {
        return;
      }
      if (status == 'vacancy_closed' || status == 'vacancy_filled') {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(mobileStrings(context).opportunityUnavailable),
        ));
        return;
      }
      final snapshot = await FirebaseFirestore.instance
          .collection('jobs')
          .doc(invitation.vacancyId)
          .get();
      if (!mounted ||
          FirebaseAuth.instance.currentUser?.uid != widget.workerId) {
        return;
      }
      if (!snapshot.exists) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(mobileStrings(context).vacancyDetailsUnavailable),
        ));
        return;
      }
      final job = Job.fromFirestore(snapshot.id, snapshot.data()!);
      await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) =>
                JobDetailScreen(job: job, autoApply: applyImmediately),
          ));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(mobileStrings(context).opportunityOpenError),
        ));
      }
    } finally {
      if (mounted) {
        setState(() => busyId = null);
      }
    }
  }

  Future<void> _decline(VacancyInvitation invitation) async {
    if (busyId != null) return;
    setState(() => busyId = invitation.id);
    try {
      await service.respond(invitation.id, 'not_interested');
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(mobileStrings(context).opportunityUpdateError),
        ));
      }
    } finally {
      if (mounted) {
        setState(() => busyId = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(mobileStrings(context).opportunities)),
        body: StreamBuilder<User?>(
          stream: authStream,
          initialData: FirebaseAuth.instance.currentUser,
          builder: (context, authSnapshot) {
            if (authSnapshot.data?.uid != widget.workerId) {
              return Center(
                  child:
                      Text(mobileStrings(context).accountChangedOpportunities));
            }
            return StreamBuilder<List<VacancyInvitation>>(
              stream: invitations,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                      child: Text(mobileStrings(context).opportunityLoadError));
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final items = snapshot.data!;
                if (items.isEmpty) {
                  return Center(child: Text(mobileStrings(context).noInvites));
                }
                return ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return PaperCard(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(item.title,
                                style: Theme.of(context).textTheme.titleMedium),
                            Text(item.company),
                            if (item.generalLocation.isNotEmpty)
                              Text(item.generalLocation),
                            const SizedBox(height: 4),
                            Text(switch (item.status) {
                              'pending' => mobileStrings(context).newLabel,
                              'viewed' => mobileStrings(context).viewed,
                              'applied' => mobileStrings(context).applied,
                              'not_interested' =>
                                mobileStrings(context).notInterested,
                              'vacancy_filled' =>
                                mobileStrings(context).vacancyFilled,
                              'vacancy_closed' =>
                                mobileStrings(context).vacancyClosed,
                              _ => mobileStrings(context).unavailable,
                            }),
                            if (item.actionable)
                              Wrap(spacing: 8, children: [
                                FilledButton(
                                    onPressed: busyId == null
                                        ? () => _open(item)
                                        : null,
                                    child: Text(
                                        mobileStrings(context).viewVacancy)),
                                OutlinedButton(
                                    onPressed: busyId == null
                                        ? () =>
                                            _open(item, applyImmediately: true)
                                        : null,
                                    child: Text(mobileStrings(context).apply)),
                                TextButton(
                                    onPressed: busyId == null
                                        ? () => _decline(item)
                                        : null,
                                    child: Text(
                                        mobileStrings(context).notInterested)),
                              ]),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            );
          },
        ),
      );
}
