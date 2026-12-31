import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'repositories/catalogue_repository.dart';

/// Said to the listener as it is.
class ServerException implements Exception {
  const ServerException(this.message, {this.status = 0, this.code = ''});
  final String message, code;
  final int status;
  @override
  String toString() => message;
}

/// The Mambanda server. The address and key are public by design: the database
/// decides what each person may see.
class Server {
  Server({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;

  static const base = String.fromEnvironment('MUSIC_SERVER', defaultValue: 'https://vnmmqujmeoamuksgdoqd.supabase.co');
  static const _key = 'sb_publishable_ImOqFcjPQ4I7uwlf5UHeOA_ykbjOkgz';

  static String? cover(Object? path) => path == null ? null : '$base/storage/v1/object/public/music-covers/${encode(path as String)}';
  static String encode(String path) => path.split('/').map(Uri.encodeComponent).join('/');

  /// Answers the decoded body. Throws [OfflineException] when nothing answers.
  Future<Object?> send(String method, String url, {Object? body, String? token}) async {
    final uri = Uri.parse(url.startsWith('https://') ? url : '$base$url');
    final http.Response res;
    try {
      final q = http.Request(method, uri)
        ..headers.addAll({'Content-Type': 'application/json', if (uri.toString().startsWith(base)) 'apikey': _key, if (token != null) 'Authorization': 'Bearer $token'});
      if (body != null) q.body = jsonEncode(body);
      res = await http.Response.fromStream(await _client.send(q)).timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw const OfflineException();
    } on http.ClientException {
      throw const OfflineException();
    }
    Object? data;
    try {
      data = res.bodyBytes.isEmpty ? null : jsonDecode(utf8.decode(res.bodyBytes));
    } on FormatException {
      data = null;
    }
    if (res.statusCode >= 200 && res.statusCode < 300) return data;
    final m = data is Map ? data : const {};
    throw ServerException('${m['message'] ?? m['msg'] ?? m['error_description'] ?? 'Something went wrong. Try again.'}', status: res.statusCode, code: '${m['error_code'] ?? m['code'] ?? ''}');
  }

  Future<Object?> rpc(String name, Map<String, Object?> args, {String? token}) => send('POST', '/rest/v1/rpc/$name', body: args, token: token);
}
