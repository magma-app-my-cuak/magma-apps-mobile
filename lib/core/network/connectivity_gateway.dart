abstract class ConnectivityGateway {
  Stream<bool> get onConnectivityChanged;
  Future<bool> checkOnline();
}
