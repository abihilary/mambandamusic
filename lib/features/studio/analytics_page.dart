import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/fmt.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/store.dart';
import '../../widgets/common.dart';

/// Money received on one calendar day.
typedef DayIncome = ({DateTime day, int amount});

/// Income per day for the last [days] days, oldest first. Payouts, fees and ad
/// spending are not income, so only the four earning kinds count.
List<DayIncome> dailyIncome(List<LedgerEntry> ledger, DateTime now, {int days = 14}) {
  const income = {'streams', 'sales', 'tickets', 'tips'};
  return List.generate(days, (i) {
    final day = DateTime(now.year, now.month, now.day - (days - 1 - i));
    final amount = ledger
        .where((l) => income.contains(l.kind) && l.amt > 0 && DateUtils.isSameDay(l.t, day))
        .fold(0, (a, l) => a + l.amt);
    return (day: day, amount: amount);
  });
}

class AnalyticsPage extends ConsumerWidget {
  const AnalyticsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider);
    final releases = s.mine.where((r) => r.status != 'Draft').toList()..sort((a, b) => b.sales.compareTo(a.sales));
    final songs = releases.expand((r) => r.tracks).where((t) => t.plays > 0).toList()..sort((a, b) => b.plays.compareTo(a.plays));
    final shows = s.myEvents;
    if (releases.isEmpty && shows.isEmpty) {
      return const Empty(Icons.bar_chart, 'No figures yet', 'Publish a release or a show and its results appear here.');
    }
    final days = dailyIncome(s.ledger, DateTime.now());
    final total = days.fold(0, (a, d) => a + d.amount);
    final streams = releases.fold(0, (a, r) => a + r.streams);
    final sales = releases.fold(0, (a, r) => a + r.sales);
    final tickets = shows.fold(0, (a, e) => a + e.sold);

    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 30), children: [
      Row(children: [
        Expanded(child: Kpi('Streams', compact(streams))),
        const SizedBox(width: 10),
        Expanded(child: Kpi('Sales', fmtN(sales))),
        const SizedBox(width: 10),
        Expanded(child: Kpi('Tickets', fmtN(tickets))),
      ]),
      _head('Money in, last 14 days', s.money(total)),
      _IncomeChart(days: days, money: s.money),
      if (songs.isNotEmpty) ...[
        _head('Most played songs', 'Streams'),
        for (final t in songs.take(5)) _Bar(t.title, compact(t.plays), t.plays / songs.first.plays),
      ],
      if (sales > 0) ...[
        _head('Best-selling releases', 'Sales'),
        for (final r in releases.where((r) => r.sales > 0).take(5)) _Bar(r.title, fmtN(r.sales), r.sales / releases.first.sales),
      ],
      if (shows.isNotEmpty) ...[
        _head('Tickets sold', 'Of capacity'),
        for (final e in shows) _Bar(e.title, '${fmtN(e.sold)} of ${fmtN(e.cap)}', e.cap == 0 ? 0 : e.sold / e.cap),
      ],
      if (s.campaigns.isNotEmpty) ...[
        _head('Boost', '${s.campaigns.length} campaigns'),
        Panel(
          child: Column(children: [
            Row2('Times seen', fmtN(s.campaigns.fold(0, (a, c) => a + c.impr))),
            Row2('Clicks', fmtN(s.campaigns.fold(0, (a, c) => a + c.clicks))),
            Row2('Results', fmtN(s.campaigns.fold(0, (a, c) => a + c.conv))),
            Row2('Spent', s.money(s.campaigns.fold(0, (a, c) => a + c.spent)), bold: true),
          ]),
        ),
      ],
    ]);
  }

  Widget _head(String title, String note) => Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 10),
        child: Row(children: [
          Expanded(child: Text(title, style: display(16))),
          const SizedBox(width: 12),
          Text(note, style: const TextStyle(color: C.mute, fontSize: 12, fontWeight: FontWeight.w700)),
        ]),
      );
}

class _Bar extends StatelessWidget {
  const _Bar(this.label, this.value, this.share);
  final String label, value;
  final double share;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(children: [
          Row(children: [
            Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700))),
            const SizedBox(width: 12),
            Text(value, style: const TextStyle(fontWeight: FontWeight.w800)),
          ]),
          const SizedBox(height: 6),
          ExcludeSemantics(child: Meter(share)),
        ]),
      );
}

class _IncomeChart extends StatelessWidget {
  const _IncomeChart({required this.days, required this.money});
  final List<DayIncome> days;
  final String Function(num) money;

  @override
  Widget build(BuildContext context) {
    final paid = days.where((d) => d.amount > 0).toList();
    if (paid.isEmpty) {
      return const Panel(child: Text('No money received in the last 14 days.', style: TextStyle(color: C.mute)));
    }
    final top = paid.map((d) => d.amount).reduce((a, b) => a > b ? a : b);
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ExcludeSemantics(
          child: SizedBox(
            height: 170,
            child: BarChart(BarChartData(
              maxY: top * 1.15,
              alignment: BarChartAlignment.spaceBetween,
              borderData: FlBorderData(show: false),
              gridData: FlGridData(
                drawVerticalLine: false,
                horizontalInterval: top / 2,
                getDrawingHorizontalLine: (_) => const FlLine(color: C.line, strokeWidth: 1),
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                leftTitles: const AxisTitles(),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 24,
                    getTitlesWidget: (x, _) {
                      final i = x.toInt();
                      // Every third day, so labels never touch on a small phone.
                      if ((days.length - 1 - i) % 3 != 0) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text('${days[i].day.day}', style: const TextStyle(color: C.mute, fontSize: 11)),
                      );
                    },
                  ),
                ),
              ),
              barTouchData: BarTouchData(
                touchExtraThreshold: const EdgeInsets.symmetric(horizontal: 6, vertical: 160),
                touchTooltipData: BarTouchTooltipData(
                  getTooltipColor: (_) => C.s3,
                  fitInsideHorizontally: true,
                  fitInsideVertically: true,
                  getTooltipItem: (_, i, __, ___) => BarTooltipItem(
                    '${fmtDate(days[i].day)}\n${money(days[i].amount)}',
                    const TextStyle(color: C.text, fontWeight: FontWeight.w700, fontSize: 12),
                  ),
                ),
              ),
              barGroups: [
                for (var i = 0; i < days.length; i++)
                  BarChartGroupData(x: i, barRods: [
                    BarChartRodData(
                      toY: days[i].amount.toDouble(),
                      color: C.lime,
                      width: 10,
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                    ),
                  ]),
              ],
            )),
          ),
        ),
        const SizedBox(height: 10),
        for (final d in paid.reversed) Row2(fmtDate(d.day), money(d.amount)),
      ]),
    );
  }
}
