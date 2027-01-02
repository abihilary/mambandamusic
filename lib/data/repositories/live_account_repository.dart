import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models.dart';
import '../server.dart';
import 'account_repository.dart';
import 'catalogue_repository.dart';

class LiveAccountRepository implements AccountRepository {
  LiveAccountRepository({Server? server}) : _server = server ?? Server();
  final Server _server;

  static const _sessionKey = 'music.session', _guestKey = 'music.guest';
  static const _scheme = 'com.mambanda.music', _googleReturn = '$_scheme://login-callback';

  Map<String, dynamic>? _session, _resetting;
  Future<void>? _renewing;

  // ------------------------------------------------------------ the session

  Future<void> _keep(Object? answer) async {
    final a = answer as Map<String, dynamic>;
    if (a['access_token'] == null) throw const ServerException('Something went wrong. Try again.');
    final s = {
      'access_token': a['access_token'], 'refresh_token': a['refresh_token'],
      'expires_at': DateTime.now().add(Duration(seconds: (a['expires_in'] as num).toInt() - 60)).millisecondsSinceEpoch,
    };
    _session = s;
    final p = await SharedPreferences.getInstance();
    await p.setString(_sessionKey, jsonEncode(s));
    await p.remove(_guestKey);
  }

  Future<void> _forget() async {
    _session = null;
    final p = await SharedPreferences.getInstance();
    // The last three were written by the simulated sign-in.
    for (final k in [_sessionKey, _guestKey, 'user.name', 'user.phone', 'user.role']) {
      await p.remove(k);
    }
  }

  Future<void> _renew() async {
    try {
      await _keep(await _server.send('POST', '/auth/v1/token?grant_type=refresh_token', body: {'refresh_token': _session!['refresh_token']}));
    } on ServerException catch (e) {
      // Only a refusal ends the session. A server in trouble does not.
      if (e.status != 400 && e.status != 401 && e.status != 403) rethrow;
      await _forget();
      throw const SignedOutException();
    }
  }

  /// One renewal at a time: each one replaces the key the next would use.
  Future<void> _renewOnce() => _renewing ??= _renew().whenComplete(() => _renewing = null);

  /// Runs [call] with the person's key, renewing it when needed.
  Future<T> signedIn<T>(Future<T> Function(String token) call) async {
    if (_session == null) throw const SignedOutException();
    if (DateTime.now().millisecondsSinceEpoch >= (_session!['expires_at'] as int)) await _renewOnce();
    try {
      try {
        return await call(_session!['access_token'] as String);
      } on ServerException catch (e) {
        if (e.status != 401) rethrow;
        await _renewOnce();
        return await call(_session!['access_token'] as String);
      }
    } on ServerException catch (e) {
      if (e.message == 'blocked') {
        await _forget();
        throw const SignedOutException('This account is blocked. Contact Mambanda support.');
      }
      if (e.status == 401) {
        await _forget();
        throw const SignedOutException();
      }
      rethrow;
    }
  }

  Future<void> _rpc(String name, [Map<String, Object?> args = const {}]) => signedIn((t) => _server.rpc(name, args, token: t));

  // ------------------------------------------------------------ signing in

  static const _words = {
    'invalid_credentials': 'Wrong email or password.',
    'weak_password': 'Choose a longer password that is harder to guess.',
    'same_password': 'Choose a password you have not used here before.',
    'otp_expired': 'That code is wrong or has expired.',
    'user_already_exists': 'This email already has a Mambanda account. Sign in instead.',
    'email_exists': 'This email already has a Mambanda account. Sign in instead.',
    'email_address_invalid': 'Check the email address.',
    'validation_failed': 'Check the email address.',
    'user_banned': 'This account is blocked. Contact Mambanda support.',
    'over_email_send_rate_limit': 'Too many emails were asked for. Wait a few minutes, then try again.',
    'over_request_rate_limit': 'Too many tries. Wait a few minutes, then try again.',
  };

  Future<Object?> _auth(String path, Map<String, Object?> body, {String method = 'POST', String? token}) async {
    try {
      return await _server.send(method, '/auth/v1/$path', body: body, token: token);
    } on ServerException catch (e) {
      if (e.code == 'email_not_confirmed') throw const EmailNotConfirmed();
      throw ServerException(_words[e.code] ?? (e.status == 429 ? _words['over_request_rate_limit']! : e.message), status: e.status, code: e.code);
    }
  }

  /// The session is dropped again if the account behind it can't be opened.
  Future<Account> _enter(Object? answer) async {
    await _keep(answer);
    try {
      return await reload();
    } catch (_) {
      await _forget();
      rethrow;
    }
  }

  @override
  Future<Account?> restore() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_sessionKey);
    if (raw == null) return p.getBool(_guestKey) == true ? Account.guest() : null;
    try {
      _session = jsonDecode(raw) as Map<String, dynamic>;
      return await reload();
    } on FormatException {
      await _forget();
      return null;
    }
  }

  @override
  Future<Account> continueAsGuest() async {
    await (await SharedPreferences.getInstance()).setBool(_guestKey, true);
    return Account.guest();
  }

  @override
  Future<Account> signIn(String email, String password) async => _enter(await _auth('token?grant_type=password', {'email': email, 'password': password}));

  @override
  Future<Account> signInWithGoogle() async {
    final random = Random.secure();
    final verifier = base64UrlEncode(List.generate(48, (_) => random.nextInt(256)));
    final challenge = base64UrlEncode(sha256.convert(ascii.encode(verifier)).bytes).replaceAll('=', '');
    final String back;
    try {
      back = await FlutterWebAuth2.authenticate(
        url: '${Server.base}/auth/v1/authorize?provider=google&redirect_to=${Uri.encodeComponent(_googleReturn)}&code_challenge=$challenge&code_challenge_method=s256',
        callbackUrlScheme: _scheme,
      );
    } on PlatformException catch (e) {
      if (e.code == 'CANCELED') throw const SignInCancelled();
      rethrow;
    }
    final code = Uri.parse(back).queryParameters['code'];
    if (code == null) throw const ServerException('Google sign-in did not finish. Try again.');
    return _enter(await _auth('token?grant_type=pkce', {'auth_code': code, 'code_verifier': verifier}));
  }

  @override
  Future<void> signUp({required String name, required String email, required String password, required bool artist}) async {
    final a = await _auth('signup', {
      'email': email, 'password': password,
      'data': {'full_name': name, if (artist) 'music_artist': 'true'},
    }) as Map<String, dynamic>;
    // The server does not call a known address an error; the empty list tells.
    if ((a['identities'] as List?)?.isEmpty ?? false) throw ServerException(_words['user_already_exists']!);
  }

  @override
  Future<void> resendCode(String email) async => _auth('resend', {'type': 'signup', 'email': email});
  @override
  Future<Account> confirmSignUp(String email, String code) async => _enter(await _auth('verify', {'type': 'signup', 'email': email, 'token': code}));

  /// The email also has a link, which opens Market's page for a new password.
  @override
  Future<void> requestPasswordReset(String email) async => _auth('recover?redirect_to=${Uri.encodeComponent('https://app.mambandamarket.com')}', {'email': email});
  @override
  Future<void> confirmPasswordReset(String email, String code) async => _resetting = await _auth('verify', {'type': 'recovery', 'email': email, 'token': code}) as Map<String, dynamic>;
  @override
  Future<Account> setNewPassword(String password) async {
    final r = _resetting!;
    await _auth('user', {'password': password}, method: 'PUT', token: r['access_token'] as String);
    _resetting = null;
    return _enter(r);
  }

  @override
  Future<void> signOut() async {
    final token = _session?['access_token'] as String?;
    await _forget();
    if (token == null) return;
    try {
      await _server.send('POST', '/auth/v1/logout?scope=local', token: token);
    } on OfflineException {
      // The phone has already forgotten it.
    } on ServerException {
      // Already ended on the server.
    }
  }

  // ------------------------------------------------------------ the account

  @override
  Future<Account> reload() async {
    final a = await signedIn((t) => _server.rpc('music_account', const {}, token: t)) as Map<String, dynamic>;
    final saved = (a['saved'] as List).cast<Map<String, dynamic>>();
    Set<String> kind(String k) => {for (final s in saved) if (s['kind'] == k) s['id'] as String};
    final p = a['artist'] as Map<String, dynamic>?;
    return Account(
      name: a['name'], email: a['email'], wantsArtist: a['wants_artist'],
      artist: p == null
          ? null
          : ArtistProfile(id: p['id'], name: p['name'], genre: p['genre'], city: p['city'], bio: p['bio'], photo: Server.cover(p['photo_path']), state: p['state'], note: p['note'], followers: p['followers']),
      tracks: kind('track'), releases: kind('release'), artists: kind('artist'),
      playlists: [for (final l in (a['playlists'] as List).cast<Map<String, dynamic>>()) Playlist(l['id'], l['name'], (l['tracks'] as List).cast<String>().toList())],
    );
  }

  @override
  Future<void> rename(String name) => _rpc('music_rename', {'p_name': name});
  @override
  Future<void> save(String kind, List<String> ids, bool on) => _rpc('music_save', {'p_kind': kind, 'p_ids': ids, 'p_on': on});
  @override
  Future<void> savePlaylist(String id, String name, List<String> tracks) => _rpc('music_save_playlist', {'p_id': id, 'p_name': name, 'p_tracks': tracks});
  @override
  Future<void> deletePlaylist(String id) => _rpc('music_delete_playlist', {'p_id': id});
  @override
  Future<void> applyAsArtist({required String name, required String genre, required String city, required String bio}) =>
      _rpc('music_artist_apply', {'d': {'name': name, 'genre': genre, 'city': city, 'bio': bio}});
  @override
  Future<bool> played(String trackId) async => await signedIn((t) => _server.rpc('music_play', {'p_track': trackId}, token: t)) == true;
  @override
  Future<List<String>> recent() async => (await signedIn((t) => _server.rpc('music_recent', const {}, token: t)) as List).cast<String>();
  @override
  Future<void> deleteMusicData() async {
    await _rpc('music_leave');
    await signOut();
  }
  @override
  Future<void> requestAccountDeletion() => signedIn((t) => _server.send('POST', 'https://api.mambandamarket.com/account/request-deletion', body: {'locale': 'en'}, token: t));
}
