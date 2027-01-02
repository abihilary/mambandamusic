import 'dart:async';

import '../../data/models.dart';
import '../../data/repositories/shop_repository.dart';
import 'cart_area.dart';
import 'library_area.dart' show LibraryArea;

/// Where a payment has got to.
enum PayStep { asking, page, waiting }

/// Paying, and looking after what was bought.
mixin ShopArea on CartArea {
  ShopRepository get shop;

  /// Reads the account again, now or as soon as there is a connection.
  Future<void> again();

  List<Owed> owed = [];
  ({String state, String note})? student;

  // ------------------------------------------------------------ paying

  PayStep? payStep;
  Completer<void>? _leave;

  /// How often, and for how long, to ask whether MTN or Orange have answered.
  Duration payEvery = const Duration(seconds: 5), payPatience = const Duration(minutes: 5);

  /// Orders with no answer yet. Someone may pay and close the app at once.
  final Set<String> _unanswered = {};
  bool get awaiting => _unanswered.isNotEmpty;
  Timer? _watch;
  Duration _gap = Duration.zero;

  void _step(PayStep? s) {
    payStep = s;
    notifyListeners();
  }

  /// Buys what is in the cart. Answers with the order once MTN or Orange said
  /// yes or no, or still open when the person stops waiting.
  Future<Order> pay() async {
    final who = person, leave = _leave = Completer<void>();
    try {
      _step(PayStep.asking);
      var o = await shop.order(orderId ??= LibraryArea.newId(), lines, cartTotal);
      // The last try was refused or ran out of time, so this is a new one.
      if (o.status == 'failed' || o.status == 'expired') o = await shop.order(orderId = LibraryArea.newId(), lines, cartTotal);
      if (o.status == 'open') {
        _step(PayStep.page);
        await shop.pay(o.id);
        _step(PayStep.waiting);
        o = o.answered(await _ask(o.id, leave));
      }
      if (who != person || disposed) return o;
      if (o.status == 'open') {
        watchOrders([o.id]);
      } else {
        await _answered(o.id, o.status);
      }
      return o;
    } finally {
      _step(null);
    }
  }

  void stopWaiting() {
    if (_leave?.isCompleted == false) _leave!.complete();
  }

  Future<String> _ask(String id, Completer<void> leave) async {
    final until = DateTime.now().add(payPatience);
    while (!leave.isCompleted && !disposed && DateTime.now().isBefore(until)) {
      try {
        final s = await shop.status(id);
        if (s != 'open') return s;
      } catch (_) {
        // No connection for a moment. Keep asking.
      }
      await Future.any([leave.future, Future<void>.delayed(payEvery)]);
    }
    return 'open';
  }

  Future<void> _answered(String id, String status) async {
    _unanswered.remove(id);
    if (orderId == id) {
      orderId = null;
      if (status != 'failed' && status != 'expired') cart.clear();
    }
    await again();
  }

  /// Asks about [ids] now and then, more and more slowly, until each has an answer.
  void watchOrders(Iterable<String> ids) {
    if (ids.every(_unanswered.contains)) return;
    _unanswered.addAll(ids);
    _watch?.cancel();
    _gap = payEvery;
    _watch = Timer(_gap, _look);
  }

  Future<void> _look() async {
    final who = person;
    for (final id in _unanswered.toList()) {
      if (payStep != null && id == orderId) continue; // being asked about already
      try {
        final s = await shop.status(id);
        if (who != person || disposed) return;
        if (s == 'open') continue;
        await _answered(id, s);
        if (who != person || disposed) return;
        if (s == 'paid') say('Your payment arrived. What you bought is in your library.', good: true);
        if (s == 'check') say('Your payment arrived, but it needs a closer look. We will deliver it or send your money back.');
      } catch (_) {
        // Asked again below.
      }
    }
    if (who != person || disposed) return;
    _gap *= 1.5;
    if (_gap > const Duration(minutes: 5)) _gap = const Duration(minutes: 5);
    _watch = _unanswered.isEmpty ? null : Timer(_gap, _look);
  }

  void clearShop() {
    _watch?.cancel();
    _watch = null;
    _unanswered.clear();
    stopWaiting();
    cart.clear();
    orderId = null;
    owed = [];
    student = null;
  }

  // ------------------------------------------------------------ what was bought

  Future<void> _then(Future<void> change) async {
    await change;
    await again();
  }

  Future<void> giftTicket(TicketItem t, bool on) => _then(shop.giftTicket(t.id, on));
  Future<void> sellTicket(TicketItem t, Payee? to) => _then(shop.sellTicket(t.id, to));
  Future<void> sendOwed(Owed o, Payee to) => _then(shop.sendOwed(o.id, to));
  Future<void> askStudent(String school, String number) => _then(shop.askStudent(school, number));

  /// Takes someone out of the person's plan, or leaves another's with null.
  Future<void> removeMember(String? id) => _then(shop.removeMember(id));
  Future<UsedCode> useCode(String code) async {
    final used = await shop.useCode(code);
    if (used.kind != 'door') await again();
    return used;
  }

  @override
  void dispose() {
    _watch?.cancel();
    stopWaiting();
    super.dispose();
  }
}
