import 'dart:async';
import 'dart:io' show File, Platform;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:retroshare/main.dart' show navigatorKey;

const _channel = MethodChannel('cc.retroshare.retroshare/shared');

/// A file ([path], [name], [size]) or a [text] sent with the Share button of another app.
class SharedItem {
  const SharedItem({this.path, this.name = '', this.size = 0, this.text});

  final String? path;
  final String name;
  final int size;
  final String? text;
}

/// What another app shared (SharedFiles.kt) waits here for the user to open
/// the chat or the room that gets it, whose message field takes it: nothing
/// is sent before the user taps Send.
class SharedFiles {
  SharedFiles._();

  static bool _listening = false;
  static SharedItem? _waiting;

  /// From the home screen on: what is waiting, and the next ones.
  static void listen() {
    if (!Platform.isAndroid) return;
    if (!_listening) {
      _listening = true;
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'shareWaiting') await _receive();
      });
    }
    unawaited(_receive());
  }

  /// The item for the chat that opens; once.
  static SharedItem? take() {
    final item = _waiting;
    if (item == null) return null;
    _waiting = null;
    _messenger?.hideCurrentMaterialBanner();
    return item;
  }

  static void _cancel() {
    final item = take();
    if (item != null) _forget(item);
  }

  /// The copy of a file that no chat got is deleted, with the folder made for it.
  static void _forget(SharedItem item) {
    final path = item.path;
    if (path == null) return;
    unawaited(
      File(path).parent.delete(recursive: true).then(
            (_) {},
            onError: (Object e) => debugPrint('Shared file not deleted: $e'),
          ),
    );
  }

  static ScaffoldMessengerState? get _messenger {
    final context = navigatorKey.currentContext;
    return context == null ? null : ScaffoldMessenger.maybeOf(context);
  }

  static Future<void> _receive() async {
    final got = await _channel.invokeMapMethod<String, dynamic>('takePending');
    if (got == null) return;
    final messenger = _messenger;
    final error = got['error'] as String?;
    if (error != null) {
      messenger?.showSnackBar(
        SnackBar(content: Text('The shared file could not be read: $error')),
      );
      return;
    }
    final item = SharedItem(
      path: got['path'] as String?,
      name: got['name'] as String? ?? '',
      size: got['size'] as int? ?? 0,
      text: got['text'] as String?,
    );
    final previous = _waiting;
    if (previous != null) _forget(previous);
    _waiting = item;
    // A chat already open is not taken as the one meant.
    navigatorKey.currentState?.popUntil((route) => route.isFirst);
    messenger
      ?..hideCurrentMaterialBanner()
      ..showMaterialBanner(
        MaterialBanner(
          content: Text(
            item.path == null
                ? 'Open the chat or the room that gets the shared text.'
                : 'Open the chat or the room that gets "${item.name}".',
          ),
          actions: const [
            TextButton(onPressed: _cancel, child: Text('Cancel')),
          ],
        ),
      );
  }
}
