import 'package:flutter/material.dart';

enum PwaInstallOutcome {
  accepted,
  dismissed,
  unavailable,
  alreadyInstalled,
}

Future<PwaInstallOutcome> promptPwaInstall() async =>
    PwaInstallOutcome.unavailable;

Future<void> triggerPwaInstallWithFeedback(BuildContext context) async {}
