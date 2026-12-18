import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';

import 'models/net_call.dart';

/// In-memory ring buffer store for captured network calls.
///
/// Keeps at most [maxCalls] calls, dropping the oldest when capacity is
/// reached. Notifies listeners and emits on [callsStream] whenever calls change.
class CallStore extends ChangeNotifier {
  /// Creates a store with the given maximum call capacity.
  CallStore({this.maxCalls = 500})
    : assert(maxCalls > 0, 'maxCalls must be greater than 0');

  /// Maximum number of calls to retain.
  final int maxCalls;

  final List<NetCall> _calls = [];
  final Map<String, NetCall> _index = {};
  final StreamController<List<NetCall>> _streamController =
      StreamController<List<NetCall>>.broadcast();

  /// An unmodifiable list snapshot of captured calls, newest first.
  List<NetCall> get calls => UnmodifiableListView(_calls);

  /// A broadcast stream emitting the updated snapshot list of calls whenever
  /// a call is added, updated, or cleared.
  Stream<List<NetCall>> get callsStream => _streamController.stream;

  /// Total number of stored calls.
  int get count => _calls.length;

  /// Looks up a call by its [id].
  NetCall? getById(String id) => _index[id];

  /// Adds a new call to the store.
  ///
  /// If capacity limit [maxCalls] is exceeded, the oldest call is removed.
  void add(NetCall call) {
    if (_index.containsKey(call.id)) {
      update(call);
      return;
    }

    _calls.insert(0, call);
    _index[call.id] = call;

    while (_calls.length > maxCalls) {
      final removed = _calls.removeLast();
      _index.remove(removed.id);
    }

    _notify();
  }

  /// Updates an existing call with matching `id`.
  ///
  /// If no matching call exists, it is added.
  void update(NetCall call) {
    final existingIndex = _calls.indexWhere((c) => c.id == call.id);
    if (existingIndex == -1) {
      add(call);
      return;
    }

    _calls[existingIndex] = call;
    _index[call.id] = call;

    _notify();
  }

  /// Clears all stored calls.
  void clear() {
    if (_calls.isEmpty) return;
    _calls.clear();
    _index.clear();
    _notify();
  }

  void _notify() {
    notifyListeners();
    if (!_streamController.isClosed) {
      _streamController.add(List<NetCall>.unmodifiable(_calls));
    }
  }

  @override
  void dispose() {
    unawaited(_streamController.close());
    super.dispose();
  }
}
