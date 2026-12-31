import '../../core/fmt.dart';
import '../../data/models.dart';
import 'store_base.dart';

/// Currency, plan and playback preferences.
mixin SettingsArea on StoreBase {
  String cur = 'XAF', plan = 'free', premiumTier = 'individual', quality = 'auto';
  final Map<String, bool> set = {'autoplay': true, 'saver': false, 'normalize': true, 'nNew': true, 'nTix': true, 'nSms': true, 'priv': false};
  Prices prices = const Prices();
  bool get prem => plan == 'premium';
  int get kbps => plan == 'free' ? (quality == '64' ? 64 : 128) : (quality == 'auto' ? 320 : int.parse(quality));
  String money(num v) => cur == 'XAF' ? '${fmtN(v)} FCFA' : '\$${(v / kUsdRate).toStringAsFixed(2)}';
  void toggleCur() { cur = cur == 'XAF' ? 'USD' : 'XAF'; notifyListeners(); }
  void setQuality(String q) { quality = q; notifyListeners(); }
  void toggleSet(String k) {
    set[k] = !(set[k] ?? false);
    if (k == 'saver') quality = set[k]! ? '64' : 'auto';
    notifyListeners();
  }
}
