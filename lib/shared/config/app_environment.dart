import 'package:flutter/foundation.dart';

class AppEnvironment {
  const AppEnvironment({required this.apiBaseUrl});
  final String apiBaseUrl;
  static const useApiGateway = bool.fromEnvironment('USE_API_GATEWAY');

  /// Without API_BASE_URL the app uses the services deployed on Render. For local
  /// services pass it, e.g. --dart-define=API_BASE_URL=http://10.0.2.2:8080
  static const hosted = String.fromEnvironment('API_BASE_URL') == '';
  static const gatewayUrl = 'https://mirage-api-gateway.onrender.com';
  // The gateway does not reach Social nor route /body-photo: those go direct.
  static const socialUrl = hosted
      ? 'https://mirage-social.onrender.com/api/v1'
      : '';
  // shortcut: Try-On runs on a teammate's PC behind ngrok; update this link when it changes.
  static const tryOnUrl = hosted
      ? 'https://5670-181-66-137-136.ngrok-free.app/api/v1/try-on'
      : '';
  static const bodyPhotoUrl = hosted
      ? 'https://mirage-iam.onrender.com/api/v1'
      : '';

  factory AppEnvironment.local() {
    const configured = String.fromEnvironment('API_BASE_URL');
    final value = configured.isEmpty ? gatewayUrl : configured;
    final uri = Uri.tryParse(value);
    if (uri == null ||
        !uri.hasAuthority ||
        uri.userInfo.isNotEmpty ||
        !['http', 'https'].contains(uri.scheme) ||
        uri.hasQuery ||
        uri.hasFragment ||
        (uri.path.isNotEmpty && uri.path != '/') ||
        (kReleaseMode && uri.scheme != 'https')) {
      throw StateError(
        'API_BASE_URL must be an origin; release builds require HTTPS.',
      );
    }
    return AppEnvironment(apiBaseUrl: value.replaceFirst(RegExp(r'/$'), ''));
  }
}
