import '../core/fmt.dart';
import 'models.dart';

const kMe = 'ar1';
const kStores = ['Spotify', 'Apple Music', 'YouTube Music', 'Boomplay', 'Audiomack', 'Deezer', 'TikTok and CapCut'];
const kGenres = ['Makossa', 'Bikutsi', 'Afrobeats', 'Hip-Hop', 'Gospel', 'Soul', 'R&B', 'Electronic', 'Dance', 'World', 'Folk'];
const kCities = ['Douala', 'Yaoundé', 'Bafoussam', 'Bamenda', 'Limbe', 'Kribi', 'Garoua'];

const kPlacements = <Placement>[
  Placement('home', 'Sponsored on Home', 'Top of the fan home screen', cpm: 1000),
  Placement('search', 'Search results', 'Boosted when fans search your genre', cpm: 600),
  Placement('playlist', 'Playlist pitch', 'Pitched to Mambanda editors for 7 days', flat: 6000),
  Placement('audio', 'Audio ad between songs', '6 second spot for free listeners', cpm: 1600),
  Placement('meta', 'Instagram and Facebook', 'Run for you through Meta Ads', cpm: 700, external: true),
  Placement('tiktok', 'TikTok', 'Spark ads from your best 15 seconds', cpm: 900, external: true),
  Placement('yt', 'YouTube', 'Skippable in-stream ads', cpm: 1200, external: true),
];

const kSponsors = [
  ('Douala Fresh', 'Cold juice, warm mornings. Order on the Douala Fresh app.'),
  ('Zuri Airtime', 'Top up with Zuri and get double data on weekends.'),
  ('Mont Cameroun Coffee', 'Grown on the hills, roasted in Douala.'),
];

List<Artist> seedArtists() => [
      Artist('ar1', 'Jules Mbarga', 'Makossa', 'Douala', 1240, 18400, 'Douala songwriter blending soul, makossa and street percussion.'),
      Artist('ar2', 'Nadège Tchoumi', 'Soul', 'Limbe', 9800, 112000, 'Soul vocalist from the Limbe coast.'),
      Artist('ar3', 'DJ Toxxyk', 'Electronic', 'Douala', 15200, 240000, 'Electronic producer and club resident.'),
      Artist('ar4', 'SHE', 'R&B', 'Yaoundé', 11300, 160000, 'Late night R&B from Bonanjo.'),
      Artist('ar5', 'Mboa Collective', 'Hip-Hop', 'Bafoussam', 8700, 97000, 'Six MCs and one drum machine.'),
      Artist('ar6', 'Chorale De Yaoundé', 'Gospel', 'Yaoundé', 6400, 88000, 'A 60 voice choir recording live in the sanctuary.'),
      Artist('ar7', 'Ariel Nomad', 'World', 'Bamenda', 2100, 21000, 'Travel notes turned into songs.'),
      Artist('ar8', 'Neon Douala', 'Dance', 'Douala', 7600, 133000, 'Four on the floor until sunrise.'),
      Artist('ar9', 'Ben & Chance', 'Folk', 'Bamenda', 3300, 31000, 'Mvet, guitar and two voices.'),
    ];

Release _r(String id, String ar, String title, RType type, String genre, int year, int sales, String status,
    List<(String, int, int)> tr,
    {String plan = 'mambanda', List<Split>? splits, Map<String, String>? stores, int dayOff = -60}) {
  var i = 0;
  return Release(
    id: id, artistId: ar, title: title, type: type, genre: genre, year: year, status: status, sales: sales,
    plan: plan, splits: splits, stores: stores, date: DateTime.now().add(Duration(days: dayOff)),
    upc: (hashStr(id) * 7919).toString().padLeft(12, '0').substring(0, 12),
    tracks: tr.map((t) {
      i++;
      return Track('$id' 't$i', t.$1, t.$2, t.$3, isrc: 'CM-MMB-26-${10000 + hashStr('$id$i') % 90000}');
    }).toList(),
  );
}

List<Release> seedReleases() => [
      _r('r1', 'ar1', 'Midnight In Douala', RType.album, 'Makossa', 2026, 124, 'Live',
          [('Douala Nights', 222, 48200), ('Akwa Love', 241, 31900), ('Mont Cameroun Echo', 195, 72400), ('Neon Marché', 178, 19800), ('Mambanda Road', 213, 64100)],
          plan: 'all', dayOff: -35,
          splits: [Split('Jules Mbarga', 'Artist', 70), Split('Eric Fotso', 'Producer', 20), Split('Nadège Tchoumi', 'Featured', 10)],
          stores: {'Spotify': 'Live', 'Apple Music': 'Live', 'YouTube Music': 'Live', 'Boomplay': 'In review', 'Audiomack': 'Submitted', 'Deezer': 'Submitted', 'TikTok and CapCut': 'In review'}),
      _r('r2', 'ar1', 'Caldera', RType.single, 'Afrobeats', 2026, 0, 'Draft', [('Caldera', 236, 0)],
          dayOff: 25, splits: [Split('Jules Mbarga', 'Artist', 100)]),
      _r('r3', 'ar3', 'Electric Wouri', RType.album, 'Electronic', 2026, 210, 'Live',
          [('Harvest Bass', 200, 5200000), ('Drum Circle 2AM', 371, 3900000), ('Ntumu Future', 242, 2700000), ('Lake Nyos Wave', 315, 1500000), ('City Lights', 224, 2200000), ('Cameroon Rave', 295, 4100000)]),
      _r('r4', 'ar2', 'Bamenda Hills Sessions', RType.ep, 'Soul', 2025, 89, 'Live',
          [('Tea Fields', 252, 3400000), ('Rain On Roof', 235, 1100000), ('Mother Tongue', 188, 2300000), ('Calabash', 284, 980000)]),
      _r('r5', 'ar4', 'Neon Bonanjo', RType.ep, 'R&B', 2026, 156, 'Live',
          [('Driver', 198, 2900000), ('Phone On DND', 164, 4500000), ('Late Check Out', 231, 3100000), ('Rooftop Bonapriso', 185, 2000000)]),
      _r('r6', 'ar5', 'The Mboa Tape', RType.ep, 'Hip-Hop', 2025, 98, 'Live',
          [('Intro (Mbolo)', 72, 1500000), ('Benskin Flow', 175, 2800000), ('Bank Account', 190, 6100000), ('Features', 222, 1900000)]),
      _r('r7', 'ar6', 'Sunday Service', RType.ep, 'Gospel', 2025, 45, 'Live',
          [('Merci Papa', 321, 3300000), ('Ma Foi', 295, 2500000), ('Dieu Est Bon', 250, 4000000)]),
      _r('r8', 'ar7', 'Desert To Lake', RType.ep, 'World', 2026, 34, 'Live',
          [('Sahara Wind', 225, 1100000), ('Zebra Crossing', 202, 890000), ('Giraffe Neck', 255, 1400000), ('Victoria Falls', 301, 2000000)]),
      _r('r9', 'ar8', 'After Hours DLA', RType.ep, 'Dance', 2026, 201, 'Live',
          [('Rooftop Intro', 191, 2300000), ('2AM Bonapriso', 239, 1700000), ('Benskin Home', 207, 2900000), ('Afterparty', 273, 3500000), ('Sunrise Bastos', 248, 1200000)]),
      _r('r10', 'ar9', 'Acoustic Roots', RType.ep, 'Folk', 2025, 12, 'Live',
          [('Mvet Dreams', 210, 800000), ('Wooden Heart', 192, 620000), ('Congo Trail', 260, 1000000)]),
      _r('r11', 'ar2', 'Saltwater', RType.single, 'Soul', 2026, 70, 'Live',
          [('Saltwater', 222, 3800000)], dayOff: -5),
    ];

DateTime _d(int days, [int hour = 19]) {
  final n = DateTime.now().add(Duration(days: days));
  return DateTime(n.year, n.month, n.day, hour);
}

List<EventItem> seedEvents() => [
      EventItem('e1', 'Midnight In Douala, album launch', 'ar1', 'Rooftop Bonapriso', 'Douala', _d(12),
          [Tier('a', 'Early bird', 2000, 100, 100), Tier('b', 'Regular', 3000, 250, 143), Tier('c', 'VIP', 10000, 40, 18), Tier('d', 'Table for four', 35000, 10, 4)],
          desc: 'The full album live with a six piece band, guest vocals from Nadège Tchoumi and a late set by DJ Toxxyk. Doors at 18:00.'),
      EventItem('e2', 'Electric Wouri night', 'ar3', 'Warehouse 9, Bonabéri', 'Douala', _d(19),
          [Tier('a', 'General', 5000, 500, 312), Tier('b', 'VIP', 12000, 60, 41)], desc: 'Seven hours of electronic music across two rooms.'),
      EventItem('e3', 'Limbe sunset sessions', 'ar2', 'Beach stage, Down Beach', 'Limbe', _d(26),
          [Tier('a', 'Standing', 3000, 300, 96), Tier('b', 'Lounge', 8000, 50, 12)], desc: 'Acoustic soul on the beach, golden hour to moonrise.'),
      EventItem('e4', 'Sunday service, live stream', 'ar6', 'Online, watch from anywhere', 'Online', _d(8),
          [Tier('a', 'Stream pass', 1000, 5000, 842)],
          online: true, desc: 'The choir live from the sanctuary for family and friends abroad. Replay for 7 days.'),
      EventItem('e5', 'Hip-hop cypher live', 'ar5', 'University arena', 'Bafoussam', _d(33),
          [Tier('a', 'Student', 1500, 400, 55), Tier('b', 'VIP', 5000, 40, 3)], desc: 'Open cypher, guest MCs and a full band battle.'),
      EventItem('e6', 'Bamenda acoustic evening', 'ar9', 'Cultural hall', 'Bamenda', _d(40),
          [Tier('a', 'General', 2000, 180, 20)], desc: 'Mvet, guitar and stories from the grassfields.'),
    ];

List<Playlist> seedMoods() => [
      Playlist('p1', 'Douala after dark', ['r5t2', 'r9t2', 'r3t2', 'r5t3', 'r9t4', 'r1t1']),
      Playlist('p2', 'Dimanche matin', ['r7t1', 'r4t1', 'r7t3', 'r4t3', 'r7t2']),
      Playlist('p3', 'Limbe sunset', ['r4t2', 'r8t1', 'r10t1', 'r1t3', 'r4t4']),
      Playlist('p4', 'Cypher season', ['r6t3', 'r6t2', 'r6t4', 'r6t1', 'r1t5']),
    ];

List<ReelPost> seedReels() => [
      ReelPost(id: 'reel1', artistId: 'ar2', caption: 'A little soul for the ride home 🌊', coverId: 'r4', trackId: 'r4t1', likes: 184, comments: [ReelComment('Kiki', 'This one is on repeat!'), ReelComment('MboaFan', 'Beautiful vibes 🌊')]),
      ReelPost(id: 'reel2', artistId: 'ar5', caption: 'Benskin Flow — studio take 🎤', coverId: 'r6', trackId: 'r6t2', likes: 96, comments: [ReelComment('Nana', 'That beat is crazy 🔥')]),
      ReelPost(id: 'reel3', artistId: 'ar3', caption: 'Wouri after dark. Turn it up ⚡', coverId: 'r3', trackId: 'r3t1', likes: 241, comments: [ReelComment('DJ Nono', 'Need the full mix!')]),
      ReelPost(id: 'reel4', artistId: 'ar8', caption: 'One more dance before sunrise ✨', coverId: 'r9', trackId: 'r9t2', likes: 153, comments: [ReelComment('Mimi', 'What a feeling ✨')]),
    ];
