import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/fmt.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../data/problem.dart';
import '../../state/store.dart';
import '../../widgets/common.dart';
import '../../widgets/sheets.dart';

/// Everything this person bought.
class OrdersPage extends ConsumerStatefulWidget {
  const OrdersPage({super.key});
  @override
  ConsumerState<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends ConsumerState<OrdersPage> {
  late Future<List<Order>> _orders = ref.read(storeProvider).shop.orders();

  Future<void> _reload() async {
    final next = ref.read(storeProvider).shop.orders();
    setState(() => _orders = next);
    await next.then((_) {}, onError: (_) {});
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('Your orders', style: display(17))),
        body: FutureBuilder(future: _orders, builder: (context, got) {
          if (got.hasError) return Empty(Icons.cloud_off, 'Your orders could not be loaded', problem(got.error!), action: 'Try again', onAction: _reload);
          if (!got.hasData) return const Center(child: CircularProgressIndicator(color: C.lime));
          if (got.data!.isEmpty) return const Empty(Icons.receipt_long_outlined, 'No orders yet', 'What you buy is listed here.');
          return RefreshIndicator(
            color: C.lime, backgroundColor: C.s2, onRefresh: _reload,
            child: ListView(padding: EdgeInsets.fromLTRB(16, 8, 16, 30 + MediaQuery.paddingOf(context).bottom), children: [
              for (final o in got.data!)
                Panel(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(
                      switch (o.status) {
                        'paid' => 'Paid ${fmtDay(o.at)}${o.medium.isEmpty ? '' : ', ${o.medium}'}',
                        'check' => 'Paid, and we are looking into it',
                        'refunded' => 'Refunded',
                        _ => 'Waiting for MTN or Orange',
                      },
                      style: TextStyle(fontWeight: FontWeight.w800, color: o.status == 'paid' ? C.text : C.warn),
                    ),
                    const SizedBox(height: 6),
                    OrderLines(o),
                    Text('Order ${o.number}', style: const TextStyle(color: C.mute, fontSize: 13)),
                  ]),
                ),
            ]),
          );
        }),
      );
}
