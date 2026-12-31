import 'package:flutter/foundation.dart';

/// Shared by every area of the store. Timers and requests can finish after the
/// store is gone, so notifying a disposed store is a no-op, not a crash.
abstract class StoreBase extends ChangeNotifier {
  bool _disposed = false;
  bool get disposed => _disposed;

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
