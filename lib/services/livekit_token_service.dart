import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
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

/// LiveKit Cloud token server - generates access tokens for video calls.
/// Uses the local token server running on your PC.
class LiveKitTokenService {
  /// Local token server endpoint (your PC).
  static const String endpoint = 'http://192.168.0.108:8000/token';

  /// LiveKit Cloud WebSocket URL.
  static const String livekitUrl = 'wss://test-2txq5w2v.livekit.cloud';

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
        throw CallException(
            'Token server returned error: ${res.statusCode}');
      }

      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final url = data['url']?.toString() ?? LiveKitTokenService.livekitUrl;
      final token = data['token']?.toString() ?? '';

      if (token.isEmpty) {
        throw const CallException('Token server sent empty token.');
      }

      return CallCredentials(url: url, token: token);
    } on CallException {
      rethrow;
    } on TimeoutException {
      throw const CallException(
          'Token server timed out. Check your internet connection.');
    } catch (e) {
      throw const CallException(
          'Could not reach token server. Check your internet connection.');
    }
  }
}
