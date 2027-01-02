import '../../data/models.dart';
import '../../data/repositories/shop_repository.dart';
import 'library_area.dart' show LibraryArea;
import 'settings_area.dart';

/// What an artist earned, and taking it out.
mixin WalletArea on SettingsArea {
  ShopRepository get shop;
  Wallet? wallet;
  bool walletFailed = false;

  Future<void> loadWallet() async {
    final who = person;
    try {
      final w = await shop.wallet();
      if (who != person || disposed) return;
      wallet = w;
      walletFailed = false;
    } catch (_) {
      if (who != person || disposed) return;
      walletFailed = true;
    }
    notifyListeners();
  }

  Future<void> savePayee(Payee p) async {
    await shop.savePayee(p);
    await loadWallet();
  }

  String? _withdrawal; // the same one until it is taken, so it cannot go out twice
  Future<void> withdraw(int amount) async {
    await shop.withdraw(_withdrawal ??= LibraryArea.newId(), amount);
    _withdrawal = null;
    await loadWallet();
  }

  Future<void> answerShare(String id, bool yes) async {
    await shop.answerShare(id, yes);
    await loadWallet();
  }

  void clearWallet() {
    wallet = null;
    walletFailed = false;
    _withdrawal = null;
  }

  // The demo pays for campaigns and distribution from its invented balance.
  int get avail => wallet?.available ?? 0;
  void ledgerAdd(String label, int amount, String kind) {
    wallet?.available += amount;
    wallet?.history.insert(0, LedgerEntry('l${DateTime.now().microsecondsSinceEpoch}', label, amount, kind, DateTime.now()));
    notifyListeners();
  }
}
