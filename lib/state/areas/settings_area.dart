import '../../core/fmt.dart';
import '../../data/models.dart';
import 'store_base.dart';

/// Prices, Premium, what this copy of the app may sell, and preferences.
mixin SettingsArea on StoreBase {
  String cur = 'XAF', quality = 'auto';
  final Map<String, bool> set = {'autoplay': true, 'saver': false, 'normalize': true, 'nNew': true, 'nTix': true, 'nSms': true, 'priv': false};
  Prices prices = const Prices();

  /// Whether this copy of the app may sell songs, Premium, tips and online
  /// shows. An app from Google Play may not take MTN or Orange for those.
  bool get digital;

  /// An owner opens sales in the admin panel.
  bool get salesOpen => demo || prices.salesOpen;
  bool get sellsMusic => digital && salesOpen;
  bool sellsShow(EventItem e) => salesOpen && (digital || !e.online || e.tiers.every((t) => t.price == 0));

  PremiumPass? premium;
  bool get prem => premium != null && premium!.until.isAfter(DateTime.now());

  String money(num v) => cur == 'XAF' ? '${fmtN(v)} FCFA' : '\$${(v / kUsdRate).toStringAsFixed(2)}';
  void toggleCur() { cur = cur == 'XAF' ? 'USD' : 'XAF'; notifyListeners(); }
  void setQuality(String q) { quality = q; notifyListeners(); }
  void toggleSet(String k) {
    set[k] = !(set[k] ?? false);
    if (k == 'saver') quality = set[k]! ? '64' : 'auto';
    notifyListeners();
  }
}
