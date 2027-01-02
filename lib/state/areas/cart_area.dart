import 'dart:math';

import '../../core/fmt.dart';
import '../../data/models.dart';
import 'library_area.dart';
import 'settings_area.dart';

/// What someone is about to buy. Adding answers why not, or null.
mixin CartArea on SettingsArea, LibraryArea {
  final List<CartItem> cart = [];

  /// The order made for this cart. It lasts until the cart changes, so trying
  /// again never pays for the same things twice.
  String? orderId;

  /// Tickets of one type that can be bought at a time.
  static const most = 6;

  int get cartCount => cart.fold(0, (a, c) => a + c.qty);
  void _changed() {
    orderId = null;
    notifyListeners();
  }

  CartItem? _inCart(String kind, String ref, [String? tier]) => cart.where((c) => c.kind == kind && c.ref == ref && c.tier == tier).firstOrNull;

  String? addTrack(String id) {
    final (t, r) = trackById(id)!;
    if (owns(t, r)) return 'You already own this song';
    if (_inCart('track', id) != null) return 'Already in your cart';
    if (_inCart('release', r.id) != null) return '${r.title} is in your cart, and this song is part of it';
    cart.add(CartItem('track', id));
    _changed();
    return null;
  }

  String? addRelease(String id) {
    if (ownedR.contains(id)) return 'You already own this';
    if (_inCart('release', id) != null) return null;
    final r = rel(id)!;
    cart.removeWhere((c) => c.kind == 'track' && r.tracks.any((t) => t.id == c.ref));
    cart.add(CartItem('release', id));
    _changed();
    return null;
  }

  int ticketsInCart(String evId, String tier) => _inCart('ticket', evId, tier)?.qty ?? 0;
  void addTickets(String evId, Map<String, int> qty) {
    qty.forEach((tier, q) {
      final had = _inCart('ticket', evId, tier);
      if (q <= 0) {
        cart.remove(had);
      } else if (had != null) {
        had.qty = min(q, most);
      } else {
        cart.add(CartItem('ticket', evId, tier: tier, qty: min(q, most)));
      }
    });
    _changed();
  }

  void addTip(String artistId, int amt) {
    cart.remove(_inCart('tip', artistId));
    cart.add(CartItem('tip', artistId, amt: amt));
    _changed();
  }

  String? addPlan([String optionId = 'individual']) {
    final p = premium;
    if (prem && p!.tier != optionId) return 'Your plan runs until ${fmtDate(p.until)}. You can change after that.';
    cart.removeWhere((c) => c.kind == 'plan');
    cart.add(CartItem('plan', prices.option(optionId).id));
    _changed();
    return null;
  }

  void removeCart(CartItem c) {
    cart.remove(c);
    _changed();
  }

  /// Drops what can no longer be bought. Once there is an order, its seats are
  /// held, so they look sold here but are not.
  void pruneCart() {
    final before = cartCount;
    Tier? tier(CartItem c) => ev(c.ref)?.tiers.where((t) => t.id == c.tier).firstOrNull;
    cart.removeWhere((c) {
      if (c.kind != 'ticket') {
        if (!sellsMusic) return true;
        if (c.kind == 'track') return switch (trackById(c.ref)) { (final t, final r) => owns(t, r), null => true };
        return c.kind == 'release' && (rel(c.ref) == null || ownedR.contains(c.ref)) || c.kind == 'tip' && artists.every((a) => a.id != c.ref);
      }
      final e = ev(c.ref), t = tier(c);
      return e == null || t == null || !sellsShow(e) || e.over || orderId == null && t.left <= 0;
    });
    if (orderId == null) {
      for (final c in cart.where((c) => c.kind == 'ticket')) {
        c.qty = min(c.qty, tier(c)!.left);
      }
    }
    if (cartCount != before) orderId = null;
  }

  List<CartLine> get lines => [
        for (final c in cart)
          switch (c.kind) {
            'track' => switch (trackById(c.ref)!) { (final t, final r) => CartLine(c, t.title, 'Song by ${artist(r.artistId).name}', t.price, r.id, cover: r.coverPath) },
            'release' => switch (rel(c.ref)!) { final r => CartLine(c, r.title, '${r.type.label} by ${artist(r.artistId).name}', r.price, r.id, cover: r.coverPath) },
            'ticket' => switch ((ev(c.ref)!, ev(c.ref)!.tiers.firstWhere((t) => t.id == c.tier))) { (final e, final t) => CartLine(c, e.title, '${t.name}, ${fmtDate(e.date)}', t.price, 'ev${e.id}', show: e, cover: e.cover) },
            'tip' => CartLine(c, 'Tip for ${artist(c.ref).name}', '${prices.tipFeePct} percent goes to Mambanda', c.amt, 'av${c.ref}'),
            _ => switch (prices.option(c.ref)) { final o => CartLine(c, 'Premium ${o.name}', '30 days. It does not renew by itself', o.price, 'prem_${o.id}') },
          },
      ];
  int get subTotal => lines.fold(0, (a, l) => a + l.total);
  int get bookingFee => prices.bookingFee(lines.where((l) => l.show != null).fold(0, (a, l) => a + l.total));
  int get cartTotal => subTotal + bookingFee;
}
