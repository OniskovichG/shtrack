import 'package:flutter/material.dart';
import 'models.dart';
import 'export_dialog.dart';

class _MonthStats {
  final int month;
  double regHours = 0;
  double otHours = 0;
  double regPay = 0;
  double otPay = 0;
  double payouts = 0;
  final Set<int> workDays = {};

  _MonthStats(this.month);

  int get shiftDays => workDays.length;
  double get totalHours => regHours + otHours;
  double get totalPay => regPay + otPay;
  bool get hasActivity => totalHours > 0 || totalPay > 0 || payouts > 0;
}

class StatsScreen extends StatefulWidget {
  final List<WorkEntry> entries;
  final AppSettings settings;
  final Future<void> Function(String rawJson) onRestoreJson;
  final void Function(DateTime month)? onSelectMonth;

  const StatsScreen({
    super.key,
    required this.entries,
    required this.settings,
    required this.onRestoreJson,
    this.onSelectMonth,
  });

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
late int _year;

static const List<String> _monthNames = [
'Январь', 'Февраль', 'Март', 'Апрель', 'Май', 'Июнь',
'Июль', 'Август', 'Сентябрь', 'Октябрь', 'Ноябрь', 'Декабрь',
];

static const List<String> _shortMonths = [
'Я', 'Ф', 'М', 'А', 'М', 'И', 'И', 'А', 'С', 'О', 'Н', 'Д',
];

@override
void initState() {
super.initState();
_year = DateTime.now().year;
}

String _fmtMoney(double v) {
final s = v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(0);
return '$s ${widget.settings.currencySymbol}';
}

String _fmtHours(double h) {
return h == h.roundToDouble() ? '${h.toInt()} ч' : '${h.toStringAsFixed(1)} ч';
}

List<_MonthStats> _calculateYearStats() {
final months = List.generate(12, (i) => _MonthStats(i + 1));

for (final e in widget.entries) {
if (e.type == EntryType.payout) {
final targetYear = e.accountingYear ?? e.date.year;
if (targetYear == _year) {
final targetMonth = (e.accountingMonth ?? e.date.month).clamp(1, 12);
months[targetMonth - 1].payouts += e.amount;
}
} else if (e.date.year == _year) {
final m = months[e.date.month - 1];
if (e.type == EntryType.regularShift) {
m.regHours += e.hours;
m.regPay += e.amount;
m.workDays.add(e.date.day);
} else if (e.type == EntryType.overtimeShift) {
m.otHours += e.hours;
m.otPay += e.amount;
m.workDays.add(e.date.day);
}
}
}

return months;
}

void _openExcelSheet() {
showModalBottomSheet(
context: context,
isScrollControlled: true,
shape: const RoundedRectangleBorder(
borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
),
builder: (_) => ExcelExportSheet(
initialYear: _year,
entries: widget.entries,
settings: widget.settings,
),
);
}

void _openBackupSheet() {
BackupDialog.show(
context,
entries: widget.entries,
settings: widget.settings,
onRestoreJson: (raw) async {
await widget.onRestoreJson(raw);
if (mounted) setState(() {});
},
);
}
@override
Widget build(BuildContext context) {
  final cs = Theme.of(context).colorScheme;
  final months = _calculateYearStats();

  double yearRegH = 0, yearOtH = 0, yearRegPay = 0, yearOtPay = 0, yearPayouts = 0;
  int activeMonths = 0, totalDays = 0;
  double maxMonthPay = 0;

  for (final m in months) {
    yearRegH += m.regHours;
    yearOtH += m.otHours;
    yearRegPay += m.regPay;
    yearOtPay += m.otPay;
    yearPayouts += m.payouts;
    totalDays += m.shiftDays;
    if (m.totalPay > 0) activeMonths++;
    if (m.totalPay > maxMonthPay) maxMonthPay = m.totalPay;
  }

  final yearTotalPay = yearRegPay + yearOtPay;
  final yearBalance = yearTotalPay - yearPayouts;
  final avgMonthPay = activeMonths > 0 ? yearTotalPay / activeMonths : 0.0;

  return Scaffold(
    appBar: AppBar(
      title: const Text('Годовая сводка'),
      centerTitle: true,
      actions: [
        IconButton(
          tooltip: 'Экспорт в Excel',
          icon: const Icon(Icons.table_view_rounded),
          onPressed: _openExcelSheet,
        ),
        IconButton(
          tooltip: 'Резервная копия',
          icon: const Icon(Icons.backup_rounded),
          onPressed: _openBackupSheet,
        ),
      ],
    ),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              icon: const Icon(Icons.chevron_left_rounded, size: 28),
              onPressed: () => setState(() => _year--),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              decoration: BoxDecoration(
                color: cs.surfaceContainerHighest.withOpacity(0.6),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '$_year год',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.chevron_right_rounded, size: 28),
              onPressed: () => setState(() => _year++),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: cs.surfaceContainerLow,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: cs.outlineVariant.withOpacity(0.4)),
          ),
          child: Column(
            children: [
              _statRow('Основные (${_fmtHours(yearRegH)})', _fmtMoney(yearRegPay), Colors.blue),
              const SizedBox(height: 6),
              _statRow('Переработки (${_fmtHours(yearOtH)})', _fmtMoney(yearOtPay), Colors.orange),
              const Divider(height: 20),
              _statRow('Итого за год (${_fmtHours(yearRegH + yearOtH)})', _fmtMoney(yearTotalPay), cs.onSurface, bold: true),
              const SizedBox(height: 6),
              _statRow('Выплачено', _fmtMoney(yearPayouts), Colors.green),
              const SizedBox(height: 6),
              _statRow('Остаток за год', _fmtMoney(yearBalance), yearBalance >= 0 ? cs.primary : cs.error, bold: true),
              const Divider(height: 20),
              _statRow('Рабочих дней / Средн. в мес.', '$totalDays дн.  •  ${_fmtMoney(avgMonthPay)}', cs.onSurfaceVariant),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
          decoration: BoxDecoration(
            color: cs.surfaceContainerLow,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: cs.outlineVariant.withOpacity(0.4)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(left: 4, bottom: 12),
                child: Text('Доход по месяцам', style: TextStyle(fontWeight: FontWeight.w600)),
              ),
              SizedBox(
                height: 120,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: List.generate(12, (i) {
                    final m = months[i];
                    final regRatio = maxMonthPay > 0 ? (m.regPay / maxMonthPay) : 0.0;
                    final otRatio = maxMonthPay > 0 ? (m.otPay / maxMonthPay) : 0.0;
                    return Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Container(
                            width: 14,
                            height: (92 * otRatio).clamp(otRatio > 0 ? 3.0 : 0.0, 92.0),
                            decoration: const BoxDecoration(
                              color: Colors.orange,
                              borderRadius: BorderRadius.vertical(top: Radius.circular(4)),
                            ),
                          ),
                          Container(
                            width: 14,
                            height: (92 * regRatio).clamp(regRatio > 0 ? 3.0 : 0.0, 92.0),
                            decoration: BoxDecoration(
                              color: Colors.blue,
                              borderRadius: BorderRadius.vertical(
                                top: otRatio == 0 ? const Radius.circular(4) : Radius.zero,
                                bottom: const Radius.circular(4),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(_shortMonths[i], style: const TextStyle(fontSize: 11)),
                        ],
                      ),
                    );
                  }),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        ...months.map((m) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: widget.onSelectMonth == null
                  ? null
                  : () {
                widget.onSelectMonth!(DateTime(_year, m.month, 1));
                Navigator.pop(context);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: m.hasActivity
                      ? cs.surfaceContainerLow
                      : cs.surfaceContainerLow.withOpacity(0.45),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: cs.outlineVariant.withOpacity(0.35)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _monthNames[m.month - 1],
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: m.hasActivity ? cs.onSurface : cs.onSurfaceVariant,
                            ),
                          ),
                          if (m.hasActivity)
                            Text(
                              '${_fmtHours(m.totalHours)} (${m.shiftDays} дн.)',
                              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                            ),
                        ],
                      ),
                    ),
                    Text(
                      m.totalPay > 0 ? _fmtMoney(m.totalPay) : '—',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: m.totalPay > 0 ? cs.onSurface : cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ],
    ),
  );
}

Widget _statRow(String label, String value, Color valueColor, {bool bold = false}) {
  return Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Text(label, style: TextStyle(fontWeight: bold ? FontWeight.w600 : FontWeight.normal)),
      Text(
        value,
        style: TextStyle(
          color: valueColor,
          fontWeight: bold ? FontWeight.bold : FontWeight.w600,
        ),
      ),
    ],
  );
}
}
