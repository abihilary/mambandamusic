import 'dart:math';

import '../../core/fmt.dart';
import '../../data/models.dart';
import '../../data/seed.dart';
import 'library_area.dart';
import 'settings_area.dart';
import 'wallet_area.dart';

class Receipt {
  final int total, tickets, music;
  final bool plan;
  final List<CartLine> lines;
  Receipt(this.total, this.tickets, this.music, this.plan, this.lines);
}

/// Cart, checkout and ticket actions.
mixin CartArea on SettingsArea, LibraryArea, WalletArea {
  final List<CartItem> cart = [];
  int get cartCount => cart.fold(0, (a, c) => a + c.qty);
  String? addTrack(String id) {
    final x = trackById(id)!;
    if (owns(x.$1, x.$2)) return 'You already own this song';
    if (cart.any((c) => c.kind == 'track' && c.ref == id)) return 'Already in your cart';
    cart.add(CartItem('track', id));
    notifyListeners();
    return null;
  }
  String? addRelease(String id) {
    if (ownedR.contains(id)) return 'You already own this';
    if (cart.any((c) => c.kind == 'release' && c.ref == id)) return null;
    final r = rel(id)!;
    cart.removeWhere((c) => c.kind == 'track' && r.tracks.any((t) => t.id == c.ref));
    cart.add(CartItem('release', id));
    notifyListeners();
    return null;
  }
  void addTickets(String evId, Map<String, int> qty) {
    qty.forEach((tier, q) {
      if (q <= 0) return;
      final ex = cart.where((c) => c.kind == 'ticket' && c.ref == evId && c.tier == tier).firstOrNull;
      if (ex != null) { ex.qty = q; } else { cart.add(CartItem('ticket', evId, tier: tier, qty: q)); }
    });
    notifyListeners();
  }
  void addTip(String artistId, int amt) { cart.add(CartItem('tip', artistId, amt: amt)); notifyListeners(); }
  void addPlan([String optionId = 'individual']) {
    if (prem) return;
    final option = prices.option(optionId);
    cart.removeWhere((item) => item.kind == 'plan');
    cart.add(CartItem('plan', option.id));
    notifyListeners();
  }
  /// Drops anything that is no longer on sale.
  void pruneCart() => cart.removeWhere((c) => switch (c.kind) {
        'track' => trackById(c.ref) == null,
        'release' => rel(c.ref) == null,
        'ticket' => !(ev(c.ref)?.tiers.any((t) => t.id == c.tier) ?? false),
        _ => false,
      });
  void removeCart(CartItem c) { cart.remove(c); notifyListeners(); }

  List<CartLine> get lines => cart.map((c) {
        switch (c.kind) {
          case 'track':
            final x = trackById(c.ref)!;
            return CartLine(c, x.$1.title, 'Song by ${artist(x.$2.artistId).name}', x.$1.price, x.$2.id, cover: x.$2.coverPath);
          case 'release':
            final r = rel(c.ref)!;
            return CartLine(c, r.title, '${r.type.label} by ${artist(r.artistId).name}', r.price, r.id, cover: r.coverPath);
          case 'ticket':
            final e = ev(c.ref)!;
            final t = e.tiers.firstWhere((t) => t.id == c.tier);
            return CartLine(c, e.title, '${t.name} ticket, ${fmtDate(e.date)}', t.price, 'ev${e.id}', ticket: true, cover: e.cover);
          case 'tip':
            return CartLine(c, 'Tip for ${artist(c.ref).name}', 'Goes straight to the artist', c.amt, 'av${c.ref}');
          default:
            final option = prices.option(c.ref);
            return CartLine(c, 'Mambanda Premium ${option.name}', '${option.accounts}, billed monthly', option.price, 'prem_${option.id}');
        }
      }).toList();
  int get subTotal => lines.fold(0, (a, l) => a + l.total);
  int get bookingFee => prices.bookingFee(lines.where((l) => l.ticket).fold(0, (a, l) => a + l.total));
  int get cartTotal => subTotal + bookingFee;

  Receipt fulfill() {
    final L = lines, total = cartTotal;
    var tk = 0, mu = 0, pl = false;
    for (final c in cart) {
      switch (c.kind) {
        case 'track':
          final x = trackById(c.ref)!;
          ownedT.add(c.ref); x.$2.sales++; mu++;
          if (x.$2.artistId == kMe) { final n = (x.$1.price * prices.artistShare).round(); earn['sales'] = earn['sales']! + n; ledgerAdd('Song sale, ${x.$1.title}', n, 'sales', pending: true); }
        case 'release':
          final r = rel(c.ref)!;
          ownedR.add(r.id); r.sales++; mu++;
          if (r.artistId == kMe) { final n = (r.price * prices.artistShare).round(); earn['sales'] = earn['sales']! + n; ledgerAdd('${r.type.label} sale, ${r.title}', n, 'sales', pending: true); }
        case 'ticket':
          final e = ev(c.ref)!; final t = e.tiers.firstWhere((t) => t.id == c.tier);
          for (var i = 0; i < c.qty; i++) {
            tickets.insert(0, TicketItem('MMB-${_code(4)}-${1000 + Random().nextInt(9000)}', e.id, t.id, t.price));
          }
          t.sold = min(t.cap, t.sold + c.qty); tk += c.qty;
          if (e.artistId == kMe) { final n = (t.price * c.qty * .97).round(); earn['tickets'] = earn['tickets']! + n; ledgerAdd('Ticket sales, ${e.title} (x${c.qty})', n, 'tickets', pending: true); }
        case 'tip':
          if (c.ref == kMe) { final n = (c.amt * .95).round(); earn['tips'] = earn['tips']! + n; ledgerAdd('Fan tip', n, 'tips', pending: true); }
        default:
          plan = 'premium'; premiumTier = prices.option(c.ref).id; pl = true;
      }
    }
    cart.clear();
    notifyListeners();
    return Receipt(total, tk, mu, pl, L);
  }

  String _code(int n) { const a = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; final r = Random(); return List.generate(n, (_) => a[r.nextInt(a.length)]).join(); }

  // ticket actions
  void transferTicket(TicketItem t) { t.status = 'transferred'; notifyListeners(); }
  void listTicket(TicketItem t) { t.status = 'listed'; notifyListeners(); }
  void unlistTicket(TicketItem t) { t.status = 'valid'; notifyListeners(); }
}
