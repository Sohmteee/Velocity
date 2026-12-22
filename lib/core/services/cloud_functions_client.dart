import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:velocity/firebase_options.dart';

/// Thin client for Firebase Cloud Functions callables over HTTPS.
///
/// Callables use the protocol `POST /<name>` with a JSON body of the form
/// `{"data": {...}}` and a response of `{"result": ...}` or `{"error": ...}`.
class CloudFunctionsClient {
  final String projectId;

  CloudFunctionsClient({required this.projectId});

  String get baseUrl => 'https://us-central1-$projectId.cloudfunctions.net';

  Future<Map<String, dynamic>> call(
    String name, {
    Map<String, dynamic> data = const {},
    String? idToken,
  }) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/$name'),
          headers: {
            'Content-Type': 'application/json',
            if (idToken != null) 'Authorization': 'Bearer $idToken',
          },
          body: jsonEncode({'data': data}),
        )
        .timeout(const Duration(seconds: 30));

    Map<String, dynamic> body = const {};
    if (response.body.isNotEmpty) {
      try {
        body = jsonDecode(response.body) as Map<String, dynamic>;
      } catch (_) {}
    }

    final error = body['error'];
    if (response.statusCode != 200 || error != null) {
      final message = error is Map && error['message'] != null
          ? error['message'].toString()
          : 'Cloud function $name failed (${response.statusCode})';
      throw Exception(message);
    }

    final result = body['result'];
    return result is Map<String, dynamic> ? result : <String, dynamic>{};
  }
}

final cloudFunctionsClientProvider = Provider<CloudFunctionsClient>((ref) {
  return CloudFunctionsClient(
    projectId: DefaultFirebaseOptions.currentPlatform.projectId,
  );
});
