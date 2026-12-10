import '../l10n/mobile_strings.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/job.dart';
import '../theme/stroyka_background.dart';
import '../widgets/job_card.dart';

class SavedJobsScreen extends StatelessWidget {
  const SavedJobsScreen({super.key});

  String? get userId => FirebaseAuth.instance.currentUser?.uid;

  Future<List<Job>> loadSavedJobs(List<QueryDocumentSnapshot> savedDocs) async {
    final jobs = <Job>[];

    for (final savedDoc in savedDocs) {
      try {
        final doc = await FirebaseFirestore.instance
            .collection("jobs")
            .doc(savedDoc.id)
            .get();

        if (!doc.exists) continue;

        final data = doc.data();
        if (data == null) continue;

        final job = Job.fromFirestore(doc.id, data);
        if (!job.isOpenForHiring) continue;

        jobs.add(job);
      } on FirebaseException catch (error) {
        debugPrint(
          "SAVED JOB LOAD SKIPPED jobId=${savedDoc.id} error=${error.code}",
        );
      } catch (error) {
        debugPrint(
          "SAVED JOB LOAD SKIPPED jobId=${savedDoc.id} error=$error",
        );
      }
    }

    return jobs;
  }

  @override
  Widget build(BuildContext context) {
    if (userId == null) {
      return Scaffold(
        body: Center(child: Text(mobileStrings(context).notLoggedIn)),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(mobileStrings(context).savedJobs),
      ),
      body: StroykaScreenBody(
        child: StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection("saved_jobs")
              .doc(userId)
              .collection("jobs")
              .snapshots(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            if (snapshot.hasError) {
              debugPrint("SAVED JOBS STREAM ERROR=${snapshot.error}");
              return Center(
                child: Text(mobileStrings(context).couldNotLoadSavedJobs),
              );
            }

            final savedDocs = snapshot.data!.docs;

            if (savedDocs.isEmpty) {
              return Center(
                child: Text(mobileStrings(context).noSavedJobsVariant),
              );
            }

            return FutureBuilder<List<Job>>(
              future: loadSavedJobs(savedDocs),
              builder: (context, jobsSnapshot) {
                if (jobsSnapshot.connectionState == ConnectionState.waiting &&
                    !jobsSnapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (jobsSnapshot.hasError) {
                  debugPrint("SAVED JOBS LOAD ERROR=${jobsSnapshot.error}");
                  return Center(
                    child: Text(mobileStrings(context).couldNotLoadSavedJobs),
                  );
                }

                final jobs = jobsSnapshot.data ?? const <Job>[];

                if (jobs.isEmpty) {
                  return Center(
                    child: Text(mobileStrings(context).noSavedJobsYou),
                  );
                }

                return ListView.builder(
                  itemCount: jobs.length,
                  itemBuilder: (context, index) {
                    final job = jobs[index];

                    return JobCard(
                      job: job,
                      trailingAction: const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Icon(Icons.favorite, color: Colors.red),
                      ),
                    );
                  },
                );
              },
            );
          },
        ),
      ),
    );
  }
}
