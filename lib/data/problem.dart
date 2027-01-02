import 'repositories/account_repository.dart';
import 'repositories/catalogue_repository.dart';
import 'server.dart';

/// What to tell someone when something fails.
String problem(Object e) => switch (e) {
      ServerException(status: < 500 && != 404) => '$e',
      SignedOutException(:final message) => message,
      OfflineException() => 'No connection. Check your internet, then try again.',
      _ => 'Something went wrong. Try again in a moment.',
    };
