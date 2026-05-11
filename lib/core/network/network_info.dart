import '../connectivity/connectivity_service.dart';

/// Network info abstraction to check internet connectivity.
abstract class NetworkInfo {
  Future<bool> get isConnected;
}

class NetworkInfoImpl implements NetworkInfo {
  final ConnectivityService _connectivityService;

  NetworkInfoImpl(this._connectivityService);

  @override
  Future<bool> get isConnected => _connectivityService.isConnected;
}