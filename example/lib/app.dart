import 'package:dio/dio.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

/// The example app.
class ExampleApp extends StatelessWidget {
  /// Creates the example app.
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'net_inspector example',
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      home: const HomePage(),
    );
  }
}

/// Home screen providing interactive buttons for testing Dio, http, and error scenarios.
class HomePage extends StatefulWidget {
  /// Creates the home screen.
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final Dio _dio = Dio(
    BaseOptions(
      baseUrl: 'https://httpbin.org',
      connectTimeout: const Duration(seconds: 5),
    ),
  );

  String _status = 'Tap any button to trigger an HTTP request';

  void _setStatus(String text) {
    if (mounted) {
      setState(() {
        _status = text;
      });
    }
  }

  Future<void> _makeDioGet() async {
    try {
      _setStatus('Sending Dio GET /get ...');
      final res = await _dio.get<Map<String, dynamic>>('/get');
      _setStatus('Dio GET Success: ${res.statusCode}');
    } catch (e) {
      _setStatus('Dio GET Error: $e');
    }
  }

  Future<void> _makeDioPostJson() async {
    try {
      _setStatus('Sending Dio POST JSON /post ...');
      final res = await _dio.post<Map<String, dynamic>>(
        '/post',
        data: {
          'user': 'Ritik Patle',
          'password': 'my-secret-password-123',
          'role': 'Developer',
        },
      );
      _setStatus('Dio POST Success: ${res.statusCode}');
    } catch (e) {
      _setStatus('Dio POST Error: $e');
    }
  }

  Future<void> _makeHttpGet() async {
    try {
      _setStatus('Sending package:http GET /get ...');
      final res = await http.get(Uri.parse('https://httpbin.org/get'));
      _setStatus('http GET Success: ${res.statusCode}');
    } catch (e) {
      _setStatus('http GET Error: $e');
    }
  }

  Future<void> _makeDio404() async {
    try {
      _setStatus('Sending Dio GET /status/404 ...');
      await _dio.get<dynamic>('/status/404');
    } on DioException catch (e) {
      _setStatus('Dio 404 Captured: ${e.response?.statusCode}');
    }
  }

  Future<void> _makeDio500() async {
    try {
      _setStatus('Sending Dio GET /status/500 ...');
      await _dio.get<dynamic>('/status/500');
    } on DioException catch (e) {
      _setStatus('Dio 500 Captured: ${e.response?.statusCode}');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('net_inspector example')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  _status,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              icon: const Icon(Icons.download),
              label: const Text('Dio GET Request'),
              onPressed: _makeDioGet,
            ),
            const SizedBox(height: 8),
            ElevatedButton.icon(
              icon: const Icon(Icons.send),
              label: const Text('Dio POST JSON (With Password)'),
              onPressed: _makeDioPostJson,
            ),
            const SizedBox(height: 8),
            ElevatedButton.icon(
              icon: const Icon(Icons.http),
              label: const Text('package:http GET Request'),
              onPressed: _makeHttpGet,
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              icon: const Icon(Icons.warning_amber),
              label: const Text('Trigger 404 Not Found Error'),
              onPressed: _makeDio404,
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              icon: const Icon(Icons.error_outline),
              label: const Text('Trigger 500 Server Error'),
              onPressed: _makeDio500,
            ),
          ],
        ),
      ),
    );
  }
}
