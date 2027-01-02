import '../l10n/mobile_strings.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/job.dart';
import '../theme/app_theme.dart';
import '../theme/stroyka_background.dart';

class ReviewWorkerScreen extends StatefulWidget {
  final Job job;

  const ReviewWorkerScreen({
    super.key,
    required this.job,
  });

  @override
  State<ReviewWorkerScreen> createState() => _ReviewWorkerScreenState();
}

class _ReviewWorkerScreenState extends State<ReviewWorkerScreen> {
  int rating = 5;

  final reviewController = TextEditingController();

  Future<void> submitReview() async {
    final text = reviewController.text.trim();

    await FirebaseFirestore.instance.collection("reviews").add({
      "jobId": widget.job.id,
      "rating": rating,
      "review": text,
      "createdAt": FieldValue.serverTimestamp(),
    });

    if (mounted) {
      Navigator.pop(context);
    }
  }

  Widget buildStars() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(5, (index) {
        return Flexible(
          child: IconButton(
            tooltip: '${index + 1}/5',
            icon: Icon(
              index < rating ? Icons.star : Icons.star_border,
              color: index < rating ? AppColors.action : AppColors.muted,
            ),
            onPressed: () {
              setState(() {
                rating = index + 1;
              });
            },
          ),
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(mobileStrings(context).reviewWorker)),
      body: StroykaScreenBody(
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            StroykaSurface(
              child: Column(
                children: [
                  Text(
                    mobileStrings(context).rateWorker,
                    textAlign: TextAlign.center,
                    style: AppTypography.sectionTitle,
                  ),
                  const SizedBox(height: 20),
                  buildStars(),
                  const SizedBox(height: 20),
                  TextField(
                    controller: reviewController,
                    maxLines: 4,
                    decoration: InputDecoration(
                      labelText: mobileStrings(context).leaveReview,
                      border: const StroykaInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 30),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: submitReview,
                      child: Text(mobileStrings(context).submitReview),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
