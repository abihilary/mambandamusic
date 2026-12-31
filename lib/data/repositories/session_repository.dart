import 'package:shared_preferences/shared_preferences.dart';
import '../models.dart';

/// Who is signed in on this phone. Real accounts replace the demo in Stage 1.
abstract interface class SessionRepository {
  Future<AppUser?> read();
  Future<void> save(AppUser user);
  Future<void> clear();
}

class LocalSessionRepository implements SessionRepository {
  const LocalSessionRepository();

  @override
  Future<AppUser?> read() async {
    final p = await SharedPreferences.getInstance();
    final name = p.getString('user.name');
    if (name == null) return null;
    return AppUser(name, p.getString('user.phone') ?? '', p.getString('user.role') ?? 'listener');
  }

  @override
  Future<void> save(AppUser user) async {
    final p = await SharedPreferences.getInstance();
    await p.setString('user.name', user.name);
    await p.setString('user.phone', user.phone);
    await p.setString('user.role', user.role);
  }

  @override
  Future<void> clear() async {
    final p = await SharedPreferences.getInstance();
    for (final k in ['user.name', 'user.phone', 'user.role']) {
      await p.remove(k);
    }
  }
}
