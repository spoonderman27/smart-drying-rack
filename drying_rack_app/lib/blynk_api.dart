import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

class BlynkException implements Exception {
  const BlynkException(this.message, {this.statusCode});

  final String message;

  // null = couldn't reach blynk at all
  final int? statusCode;

  @override
  String toString() => message;
}

// blynk HTTP API. every call = 1 blynk message
class BlynkApi {
  BlynkApi({required this.server, required this.token, http.Client? client})
      : _client = client ?? http.Client();

  final String server;
  final String token;
  final http.Client _client;

  static const _timeout = Duration(seconds: 8);

  // read many pins in one request
  Future<Map<String, dynamic>> read(List<String> pins) async {
    final body = await _get('get', pins.map((pin) => '&$pin').join());
    final data = _decode(body);
    if (data is Map) {
      return data.map(
        (key, value) => MapEntry(key.toString().toLowerCase(), value),
      );
    }
    throw const BlynkException("Blynk sent something the app can't read.");
  }

  Future<void> write(String pin, Object value) async {
    await _get('update', '&$pin=$value');
  }

  Future<bool> isDeviceOnline() async {
    final body = await _get('isHardwareConnected', '');
    return body.trim() == 'true';
  }

  void close() => _client.close();

  Future<String> _get(String endpoint, String query) async {
    final url = Uri.parse(
      'https://$server/external/api/$endpoint?token=$token$query',
    );

    try {
      final response = await _client.get(url).timeout(_timeout);
      if (response.statusCode == 200) return response.body;
      throw BlynkException(
        _describeError(response),
        statusCode: response.statusCode,
      );
    } on TimeoutException {
      throw const BlynkException(
        'Blynk is not answering. Check your internet.',
      );
    } on http.ClientException {
      throw const BlynkException(
        "Can't connect to Blynk. Check your internet.",
      );
    }
  }

  String _describeError(http.Response response) {
    final data = _decode(response.body);
    if (data is Map && data['error'] is Map) {
      final message = data['error']['message'];
      if (message == 'Invalid token.') {
        return 'Wrong Blynk token. Check blynkToken and blynkServer in '
            'lib/config.dart.';
      }
      if (message is String) return 'Blynk: $message';
    }
    return 'Blynk error ${response.statusCode}. Try again.';
  }

  Object? _decode(String body) {
    try {
      return jsonDecode(body);
    } on FormatException {
      return null;
    }
  }
}
