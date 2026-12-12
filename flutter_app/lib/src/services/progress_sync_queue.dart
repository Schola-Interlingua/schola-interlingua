import 'dart:async';

/// The remote row is a full snapshot. While one save is in flight, only the
/// most recent state needs a follow-up save. Never overlap requests.
class ProgressSyncQueue {
  ProgressSyncQueue(this._save, this._reportError);
  final Future<void> Function(String userId) _save;
  final void Function(Object error) _reportError;
  String? _pending;
  Future<void>? _draining;

  void schedule(String userId) {
    _pending = userId;
    _draining ??= Future<void>.microtask(_drain);
  }

  Future<void> flush() => _draining ?? Future<void>.value();

  void cancelPending() => _pending = null;

  Future<void> _drain() async {
    try {
      while (_pending != null) {
        final userId = _pending!;
        _pending = null;
        try {
          await _save(userId);
        } catch (error) {
          _reportError(error);
        }
      }
    } finally {
      _draining = null;
    }
  }
}
