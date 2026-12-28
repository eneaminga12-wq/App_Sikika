import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import 'on_device_stub.dart' if (dart.library.js_interop) 'on_device_web.dart';

class ApiError implements Exception {
  final String message;
  const ApiError(this.message);
  @override
  String toString() => message;
}

abstract interface class ApiClient {
  Future<Map<String, dynamic>> get(String path);
  Future<Map<String, dynamic>> post(String path);
  Future<Map<String, dynamic>> upload(
    String path,
    Uint8List bytes,
    Map<String, String> fields,
  );
  void close();
}

class SikikaApi implements ApiClient {
  SikikaApi({required this.baseUrl, required this.token});
  final String baseUrl, token;
  final _client = http.Client();
  Uri _uri(String path) {
    final base = Uri.tryParse(baseUrl.trim());
    if (base == null ||
        !base.hasAuthority ||
        !['http', 'https'].contains(base.scheme) ||
        base.userInfo.isNotEmpty ||
        base.query.isNotEmpty ||
        base.fragment.isNotEmpty ||
        (base.path.isNotEmpty && base.path != '/')) {
      throw const ApiError(
        'Enter a valid server origin, e.g. http://10.0.2.2:8000',
      );
    }
    if (base.scheme == 'http' &&
        !['10.0.2.2', '127.0.0.1', 'localhost'].contains(base.host)) {
      throw const ApiError(
        'For your privacy, HTTP is allowed only for the emulator or USB-loopback development server.',
      );
    }
    return base.replace(path: path);
  }

  Map<String, String> get _headers => {
        'X-Sikika-Token': token,
        'Accept': 'application/json',
      };
  Map<String, dynamic> _decode(http.Response res) {
    dynamic data;
    try {
      data = jsonDecode(res.body);
    } catch (_) {
      throw ApiError(
        'Server returned an invalid response (HTTP ${res.statusCode}).',
      );
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      final detail = data is Map ? data['detail'] : null;
      throw ApiError(
        detail is String ? detail : 'Request failed (HTTP ${res.statusCode}).',
      );
    }
    if (data is! Map<String, dynamic>) {
      throw const ApiError('Unexpected server response.');
    }
    return data;
  }

  @override
  Future<Map<String, dynamic>> get(String path) async {
    try {
      return _decode(
        await _client
            .get(_uri(path), headers: _headers)
            .timeout(const Duration(seconds: 15)),
      );
    } on TimeoutException {
      throw const ApiError(
        'Connection timed out. Check the running backend and URL.',
      );
    } on http.ClientException {
      throw const ApiError(
        'Backend not reachable. Check Settings and Python server.',
      );
    }
  }

  @override
  Future<Map<String, dynamic>> post(String path) async {
    try {
      return _decode(
        await _client
            .post(_uri(path), headers: _headers)
            .timeout(const Duration(seconds: 150)),
      );
    } on TimeoutException {
      throw const ApiError(
        'The operation timed out. Refresh status before retrying.',
      );
    } on http.ClientException {
      throw const ApiError(
        'Backend not reachable. Check Settings and Python server.',
      );
    }
  }

  @override
  Future<Map<String, dynamic>> upload(
    String path,
    Uint8List bytes,
    Map<String, String> fields,
  ) async {
    if (bytes.isEmpty || bytes.length > 8 * 1024 * 1024) {
      throw const ApiError('Use a photo smaller than 8 MB.');
    }
    final req = http.MultipartRequest('POST', _uri(path));
    req.headers.addAll(_headers);
    req.fields.addAll(fields);
    req.files.add(
      http.MultipartFile.fromBytes(
        'image',
        bytes,
        filename: 'sign.jpg',
        contentType: MediaType('application', 'octet-stream'),
      ),
    );
    try {
      final resp = await _client.send(req).timeout(const Duration(seconds: 40));
      return _decode(
        await http.Response.fromStream(resp)
            .timeout(const Duration(seconds: 40)),
      );
    } on TimeoutException {
      throw const ApiError('Image processing timed out. Try a smaller photo.');
    } on http.ClientException {
      throw const ApiError(
        'Backend not reachable. Check Settings and Python server.',
      );
    }
  }

  @override
  void close() => _client.close();
}

/// Same API as the Python backend, running inside the browser.
class OnDeviceApi implements ApiClient {
  @override
  Future<Map<String, dynamic>> get(String path) => _call('GET', path);
  @override
  Future<Map<String, dynamic>> post(String path) => _call('POST', path);
  @override
  Future<Map<String, dynamic>> upload(
    String path,
    Uint8List bytes,
    Map<String, String> fields,
  ) async {
    if (bytes.isEmpty || bytes.length > 8 * 1024 * 1024) {
      throw const ApiError('Use a photo smaller than 8 MB.');
    }
    return _call('POST', path, fields, bytes);
  }

  Future<Map<String, dynamic>> _call(
    String method,
    String path, [
    Map<String, String> fields = const {},
    Uint8List? bytes,
  ]) async {
    final reply = jsonDecode(
      await callOnDevice(method, path, jsonEncode(fields), bytes),
    ) as Map<String, dynamic>;
    if (reply['error'] != null) throw ApiError(reply['error'].toString());
    return reply['data'] as Map<String, dynamic>;
  }

  @override
  void close() {}
}
