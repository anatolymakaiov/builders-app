import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

Future<void> main() async {
  final output = Platform.environment['STROYKA_QA_REPORT_DIR']!;
  final platform = Platform.environment['STROYKA_QA_DEVICE_PLATFORM']!;
  await integrationDriver(
    writeResponseOnFailure: true,
    responseDataCallback: (data) async {
      await writeResponseData(
        data,
        destinationDirectory: output,
        testOutputFilename: '$platform-cases',
      );
      if (data?['scenario'] != 'QA02-N01' || data?['passed'] != true) {
        throw StateError('Native QA did not emit a completed scenario result.');
      }
      if ((platform.endsWith('-read') || platform.endsWith('-edit')) &&
          data?['calendarPassed'] != true) {
        throw StateError('Native calendar handoff did not complete.');
      }
      if ((platform.endsWith('-read') || platform.endsWith('-edit')) &&
          data?['chatPassed'] != true) {
        throw StateError('Native chat handoff did not complete.');
      }
    },
    onScreenshot: (name, bytes, [args]) async {
      final safeName = name.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '-');
      await File('$output/$platform-$safeName.png').writeAsBytes(bytes);
      return true;
    },
  );
}
