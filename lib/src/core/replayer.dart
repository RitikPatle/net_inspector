import 'package:http/http.dart' as http;

import '../net_inspector.dart';
import 'models/net_call.dart';

/// Replays or resends captured network calls.
class CallReplayer {
  /// Replays [call] using [inspector.httpClient()], capturing the new request-response cycle.
  static Future<http.StreamedResponse> replay(
    NetCall call, {
    required NetInspector inspector,
  }) async {
    final client = inspector.httpClient();
    final req = http.Request(call.request.method, call.request.uri);
    req.headers.addAll(call.request.headers);

    if (call.request.body != null && call.request.body!.isNotEmpty) {
      req.bodyBytes = call.request.body!;
    }

    try {
      return await client.send(req);
    } finally {
      client.close();
    }
  }
}
