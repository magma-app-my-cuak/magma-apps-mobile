import 'package:connectivity_plus/connectivity_plus.dart';
import 'connectivity_gateway.dart';

export 'connectivity_gateway.dart';

class ConnectivityPlusGateway implements ConnectivityGateway {
  ConnectivityPlusGateway([Connectivity? connectivity])
      : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;

  @override
  Stream<bool> get onConnectivityChanged => _connectivity.onConnectivityChanged
      .map((results) => results.any((r) => r != ConnectivityResult.none))
      .distinct();

  @override
  Future<bool> checkOnline() async {
    final results = await _connectivity.checkConnectivity();
    return results.any((r) => r != ConnectivityResult.none);
  }
}
