import 'package:flutter/foundation.dart';

import '../../data/repositories/account_repository.dart';

/// Shared by every area of the store. Timers and requests can finish after the
/// store is gone, so notifying a disposed store is a no-op, not a crash.
abstract class StoreBase extends ChangeNotifier {
  bool _disposed = false;
  bool get disposed => _disposed;

  /// Changes whenever a different person starts using the app, so nothing
  /// started for the last one can land on the next.
  int person = 0;

  /// True while the app shows invented music instead of the live catalogue.
  bool demo = true;

  /// Said once at the bottom of the screen, then cleared.
  String? notice;
  bool goodNotice = false;
  void say(String words, {bool good = false}) {
    notice = words;
    goodNotice = good;
    notifyListeners();
  }

  /// Saves a change to the signed-in person's account, in order. [undo] runs
  /// if it could not be saved. Does nothing for a guest.
  void sync(Future<void> Function(AccountRepository account) save, void Function() undo);

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
