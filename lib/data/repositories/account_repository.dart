import '../models.dart';
import '../seed.dart';

/// The session ended: signed out elsewhere, expired, or blocked.
class SignedOutException implements Exception {
  const SignedOutException([this.message = 'Please sign in again.']);
  final String message;
}

/// The person closed Google's page.
class SignInCancelled implements Exception {
  const SignInCancelled();
}

/// The password is right, but the email address was never confirmed.
class EmailNotConfirmed implements Exception {
  const EmailNotConfirmed();
}

class ArtistProfile {
  const ArtistProfile({required this.id, required this.name, this.genre = '', this.city = '', this.bio = '', this.photo, this.state = 'approved', this.note = '', this.followers = 0});
  final String id, name, genre, city, bio, note;

  /// pending, approved, declined or suspended.
  final String state;
  final String? photo;
  final int followers;
}

/// The person using the app, what is saved for them and what they bought.
class Account {
  Account({required this.name, required this.email, this.artist, this.wantsArtist = false, this.tracks = const {}, this.releases = const {}, this.artists = const {}, this.playlists = const [],
      Set<String>? ownedTracks, Set<String>? ownedReleases, this.premium, this.student, List<TicketItem>? tickets, this.owed = const [], this.paying = const []})
      : ownedTracks = ownedTracks ?? {}, ownedReleases = ownedReleases ?? {}, tickets = tickets ?? [];
  Account.guest() : this(name: 'Guest', email: '');
  final String name, email;
  final ArtistProfile? artist;

  /// Chose "I make music" when signing up.
  final bool wantsArtist;
  final Set<String> tracks, releases, artists; // liked songs and releases, followed artists
  final List<Playlist> playlists;
  final Set<String> ownedTracks, ownedReleases;
  PremiumPass? premium;

  /// state: waiting | approved | declined | ended
  final ({String state, String note})? student;
  final List<TicketItem> tickets;
  final List<Owed> owed;

  /// Orders that MTN or Orange have not answered for yet.
  final List<String> paying;
  bool get guest => email.isEmpty;
}

/// Mambanda accounts, shared with Mambanda Market, and each person's library.
abstract interface class AccountRepository {
  /// Whoever was using the app last, or null.
  Future<Account?> restore();

  /// That person as this phone last saw them, for when there is no connection.
  Future<Account?> last();
  Future<Account> continueAsGuest();
  Future<Account> signIn(String email, String password);
  Future<Account> signInWithGoogle();

  /// Sends a code to [email].
  Future<void> signUp({required String name, required String email, required String password, required bool artist});
  Future<void> resendCode(String email);
  Future<Account> confirmSignUp(String email, String code);
  Future<void> requestPasswordReset(String email);
  Future<void> confirmPasswordReset(String email, String code);

  /// Follows [confirmPasswordReset].
  Future<Account> setNewPassword(String password);
  Future<void> signOut();

  /// The signed-in person's account as the server has it now.
  Future<Account> reload();
  Future<void> rename(String name);

  /// Likes or follows. [kind] is track, release or artist.
  Future<void> save(String kind, List<String> ids, bool on);
  Future<void> savePlaylist(String id, String name, List<String> tracks);
  Future<void> deletePlaylist(String id);
  Future<void> applyAsArtist({required String name, required String genre, required String city, required String bio});

  /// Tells the server a song was listened to. Answers whether it counted.
  Future<bool> played(String trackId);

  /// Releases this person played last, newest first.
  Future<List<String>> recent();

  /// Deletes what Music holds. The Mambanda account stays.
  Future<void> deleteMusicData();

  /// Emails a link that deletes the whole Mambanda account.
  Future<void> requestAccountDeletion();
}

/// Lets anyone in and forgets them when the app closes.
class DemoAccountRepository implements AccountRepository {
  Account? account;

  @override
  Future<Account?> restore() async => account;
  @override
  Future<Account?> last() async => account;
  @override
  Future<Account> continueAsGuest() async => account = Account.guest();
  @override
  Future<Account> signIn(String email, String password) async => account = Account(name: email.split('@').first, email: email, artist: const ArtistProfile(id: kMe, name: 'Jules Mbarga'));
  @override
  Future<Account> signInWithGoogle() => signIn('demo@example.com', '');
  @override
  Future<void> signUp({required String name, required String email, required String password, required bool artist}) async {}
  @override
  Future<void> resendCode(String email) async {}
  @override
  Future<Account> confirmSignUp(String email, String code) => signIn(email, '');
  @override
  Future<void> requestPasswordReset(String email) async {}
  @override
  Future<void> confirmPasswordReset(String email, String code) async {}
  @override
  Future<Account> setNewPassword(String password) => signIn('demo@example.com', password);
  @override
  Future<void> signOut() async => account = null;
  @override
  Future<Account> reload() async => account ?? (throw const SignedOutException());
  @override
  Future<void> rename(String name) async {}
  @override
  Future<void> save(String kind, List<String> ids, bool on) async {}
  @override
  Future<void> savePlaylist(String id, String name, List<String> tracks) async {}
  @override
  Future<void> deletePlaylist(String id) async {}
  @override
  Future<void> applyAsArtist({required String name, required String genre, required String city, required String bio}) async {
    final a = account!;
    account = Account(name: a.name, email: a.email, artist: ArtistProfile(id: kMe, name: name, genre: genre, city: city, bio: bio));
  }
  @override
  Future<bool> played(String trackId) async => true;
  @override
  Future<List<String>> recent() async => const [];
  @override
  Future<void> deleteMusicData() => signOut();
  @override
  Future<void> requestAccountDeletion() async {}
}
