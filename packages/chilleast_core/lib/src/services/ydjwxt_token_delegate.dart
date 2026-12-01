import '../auth/campus_session_manager.dart';
import '../contracts/host_ports.dart';

/// Adapts [CampusSessionManager.getYdjwxtToken] to [YdjwxtTokenDelegate].
class CampusSessionYdjwxtTokenDelegate implements YdjwxtTokenDelegate {
  const CampusSessionYdjwxtTokenDelegate(this._sessionManager);

  final CampusSessionManager _sessionManager;

  @override
  Future<String> getToken({bool forceRefresh = false}) =>
      _sessionManager.getYdjwxtToken(forceRefresh: forceRefresh);
}
