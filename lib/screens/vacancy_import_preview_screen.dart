import '../l10n/mobile_strings.dart';
import 'package:flutter/material.dart';

import '../services/vacancy_import_service.dart';
import '../theme/app_theme.dart';
import '../theme/stroyka_background.dart';

class VacancyImportPreviewScreen extends StatefulWidget {
  final ParsedVacancy parsedVacancy;

  const VacancyImportPreviewScreen({
    super.key,
    required this.parsedVacancy,
  });

  @override
  State<VacancyImportPreviewScreen> createState() =>
      _VacancyImportPreviewScreenState();
}

class _VacancyImportPreviewScreenState
    extends State<VacancyImportPreviewScreen> {
  late final TextEditingController descriptionController;
  late final TextEditingController responsibilitiesController;
  late final TextEditingController requirementsController;
  late final TextEditingController documentsController;
  late final TextEditingController additionalController;

  @override
  void initState() {
    super.initState();
    final parsed = widget.parsedVacancy;
    descriptionController = TextEditingController(text: parsed.jobDescription);
    responsibilitiesController =
        TextEditingController(text: parsed.responsibilities);
    requirementsController = TextEditingController(text: parsed.requirements);
    documentsController = TextEditingController(
      text: parsed.requiredDocumentsAndCertifications,
    );
    additionalController =
        TextEditingController(text: parsed.additionalInformation);
  }

  @override
  void dispose() {
    descriptionController.dispose();
    responsibilitiesController.dispose();
    requirementsController.dispose();
    documentsController.dispose();
    additionalController.dispose();
    super.dispose();
  }

  ParsedVacancy currentValue() {
    return widget.parsedVacancy.copyWith(
      jobDescription: descriptionController.text.trim(),
      responsibilities: responsibilitiesController.text.trim(),
      requirements: requirementsController.text.trim(),
      requiredDocumentsAndCertifications: documentsController.text.trim(),
      additionalInformation: additionalController.text.trim(),
    );
  }

  Widget parsedField({
    required String label,
    required TextEditingController controller,
    int minLines = 3,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        minLines: minLines,
        maxLines: 8,
        decoration: InputDecoration(
          label: Text(label, maxLines: 2),
          alignLabelWithHint: true,
        ),
      ),
    );
  }

  Widget missingFieldsNotice() {
    const fields = [
      "Profession / canonical role",
      "Salary / rate",
      "Work format",
      "Workers needed",
      "Hours per week",
      "Duration",
      "Site, address, postcode and coordinates",
      "Start / end dates",
    ];

    return StroykaSurface(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            mobileStrings(context).manualFields,
            style: const TextStyle(
              color: AppColors.ink,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          ...fields.map(
            (field) => Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.error_outline,
                    size: 16,
                    color: AppColors.warning,
                  ),
                  const SizedBox(width: 6),
                  Expanded(child: Text(field)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final suggestedRole = widget.parsedVacancy.suggestedRole;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 4,
        title: Text(
          mobileStrings(context).previewImportedJob,
          maxLines: 2,
          style: const TextStyle(fontSize: 18, height: 1.15),
        ),
      ),
      body: StroykaScreenBody(
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
          children: [
            StroykaSurface(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.parsedVacancy.sourceFileName,
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    mobileStrings(context).englishParser,
                  ),
                  if (suggestedRole != null &&
                      suggestedRole.trim().isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      "Suggested role: $suggestedRole",
                      style: AppTypography.body.copyWith(
                        color: AppColors.greenDark,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      mobileStrings(context).confirmImportedRole,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            missingFieldsNotice(),
            const SizedBox(height: 12),
            StroykaSurface(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  parsedField(
                    label: mobileStrings(context).jobDescriptionVariant,
                    controller: descriptionController,
                  ),
                  parsedField(
                    label: mobileStrings(context).responsibilities,
                    controller: responsibilitiesController,
                  ),
                  parsedField(
                    label: mobileStrings(context).requirements,
                    controller: requirementsController,
                  ),
                  parsedField(
                    label: mobileStrings(context).requiredDocuments,
                    controller: documentsController,
                  ),
                  parsedField(
                    label: mobileStrings(context).additionalInformationVariant,
                    controller: additionalController,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => Navigator.pop(context, currentValue()),
              child: Text(
                mobileStrings(context).applyParsed,
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
