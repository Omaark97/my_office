import 'dart:async';

import 'package:flutter/material.dart';

const connectionNoticeDelay = Duration(seconds: 3);

const waitingToSaveMessage =
    "Waiting for connection… The change will be sent when you're back online.";

Future<T> withConnectionNotice<T>(
  ScaffoldMessengerState messenger,
  Future<T> Function() save,
) async {
  ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? notice;
  final timer = Timer(connectionNoticeDelay, () {
    messenger.removeCurrentSnackBar();
    notice = messenger.showSnackBar(
      const SnackBar(
        content: Text(waitingToSaveMessage),
        duration: Duration(days: 1),
      ),
    );
  });
  try {
    return await save();
  } finally {
    timer.cancel();
    notice?.close();
  }
}
