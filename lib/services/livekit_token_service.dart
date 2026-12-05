import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

class CallCredentials {
  final String url;
  final String token;
  const CallCredentials({required this.url, required this.token});
}

class CallException implements Exception {
  final String message;
  const CallException(this.message);

  @override
  String toString() => message;
}

/// Asks YOUR server for a LiveKit token. Never put the LiveKit API
/// secret inside the app.
class LiveKitTokenService {
  /// Change this to your deployed token server.
  static const String endpoint = 'https://your-server.example.com/token';

  static Future<CallCredentials> fetch({
    required String identity,
    String? name,
    Map<String, dynamic> farmContext = const {},
  }) async {
    try {
      final res = await http
          .post(
            Uri.parse(endpoint),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'identity': identity,
              'name': name ?? 'Farmer',
              'context': farmContext,
            }),
          )
          .timeout(const Duration(seconds: 15));

      if (res.statusCode != 200) {
        throw const CallException(
            'The expert service is not available right now. Please try later.');
      }

      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final url = data['url']?.toString() ?? '';
      final token = data['token']?.toString() ?? '';
      if (url.isEmpty || token.isEmpty) {
        throw const CallException('The expert service sent a bad reply.');
      }
      return CallCredentials(url: url, token: token);
    } on CallException {
      rethrow;
    } on TimeoutException {
      throw const CallException(
          'The server took too long to answer. Check your internet.');
    } catch (_) {
      throw const CallException(
          'Could not reach the expert service. Check your internet.');
    }
  }
}
