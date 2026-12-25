import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Simplified network availability exposed to UI and synchronization engine.
enum ConnectivityStatus { online, offline }

/// Wraps `connectivity_plus` into a clean testable Riverpod stream.
class ConnectivityService {
  ConnectivityService([Connectivity? connectivity])
    : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;

  ConnectivityStatus _map(List<ConnectivityResult> results) {
    final bool hasConnection = results.any((r) => r != ConnectivityResult.none);
    return hasConnection
        ? ConnectivityStatus.online
        : ConnectivityStatus.offline;
  }

  Stream<ConnectivityStatus> watchStatus() async* {
    final List<ConnectivityResult> initial =
        await _connectivity.checkConnectivity();
    yield _map(initial);
    yield* _connectivity.onConnectivityChanged.map(_map);
  }
}

final Provider<ConnectivityService> connectivityServiceProvider =
    Provider<ConnectivityService>((Ref ref) => ConnectivityService());

/// Live network connectivity status provider, overridable in tests.
final StreamProvider<ConnectivityStatus> connectivityStatusProvider =
    StreamProvider<ConnectivityStatus>((Ref ref) {
      return ref.watch(connectivityServiceProvider).watchStatus();
    });
