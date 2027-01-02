import 'dart:io';

import '../../data/models.dart';
import '../../data/repositories/shop_repository.dart';
import 'library_area.dart' show LibraryArea;
import 'studio_area.dart';

/// An artist's own shows.
mixin ShowsArea on StudioArea {
  ShopRepository get shop;
  List<EventItem> shows = [];
  bool showsLoaded = false, showsFailed = false;

  Future<void> loadShows() async {
    final who = person;
    try {
      final all = await shop.shows();
      if (who != person || disposed) return;
      shows = all..sort((a, b) => b.date.compareTo(a.date));
      showsLoaded = true;
      showsFailed = false;
    } catch (_) {
      if (who != person || disposed) return;
      showsFailed = true;
    }
    notifyListeners();
  }

  EventItem newShow() => EventItem(LibraryArea.newId(), '', meId, '', me.city, DateTime.now().add(const Duration(days: 30)), [], status: 'draft');

  Future<void> saveShow(EventItem e, {File? poster}) async {
    if (poster != null && studio != null) e.coverFile = await sendImage(meId, poster);
    await shop.saveShow(e);
    await loadShows();
  }

  Future<void> deleteShow(EventItem e) async {
    await shop.deleteShow(e.id);
    await loadShows();
  }

  void clearShows() {
    shows = [];
    showsLoaded = showsFailed = false;
  }
}
