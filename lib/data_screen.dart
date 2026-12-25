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
  double extraActivity = 0;
  final Set<int> workDays = {};

  _MonthStats(this.month);

  int get shiftDays => workDays.length;
  double get totalHours => regHours + otHours;
  double get totalPay => regPay + otPay;
  bool get hasActivity =>
      totalHours > 0 || totalPay > 0 || payouts > 0 || extraActivity > 0;
}

class DataTab extends StatefulWidget {
  final List<WorkEntry> entries;
  final AppSettings settings;
  final Future<void> Function(String rawJson) onRestoreJson;
  final Future<void> Function(DateTime month)? onSelectMonth;
  final VoidCallback onOpenClearDates;

  const DataTab({
    super.key,
    required this.entries,
    required this.settings,
    required this.onRestoreJson,
    this.onSelectMonth,
    required this.onOpenClearDates,
  });

  @override
  State<DataTab> createState() => _DataTabState();
}

class _DataTabState extends State<DataTab> with AutomaticKeepAliveClientMixin {
late int _year;

static const List<String> _monthNames = [
'Январь', 'Февраль', 'Март', 'Апрель', 'Май', 'Июнь',
'Июль', 'Август', 'Сентябрь', 'Октябрь', 'Ноябрь', 'Декабрь',
];

static const List<String> _shortMonths = [
'Я', 'Ф', 'М', 'А', 'М', 'И', 'И', 'А', 'С', 'О', 'Н', 'Д',
];

@override
bool get wantKeepAlive => true;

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

String _resolvePayoutCategoryName(WorkEntry p) {
final saved = p.payoutCategoryName?.trim();
if (saved != null && saved.isNotEmpty) return saved;
final cfg = widget.settings.getPayoutCategory(p.payoutCategoryId);
final current = cfg?.name.trim();
if (current != null && current.isNotEmpty) return current;
if (p.payoutCategoryId == 'cat1') return 'Наличные';
if (p.payoutCategoryId == 'cat2') return 'Премия';
return 'Категория';
}

List<_MonthStats> _calculateYearStats() {
final months = List.generate(12, (i) => _MonthStats(i + 1));

for (final e in widget.entries) {
if (e.isDisabled) continue;
if (e.type == EntryType.payout) {
final targetYear = e.accountingYear ?? e.date.year;
if (targetYear == _year) {
final targetMonth = (e.accountingMonth ?? e.date.month).clamp(1, 12);
final m = months[targetMonth - 1];
if (!e.payoutExcludeFromBalance) {
m.payouts += e.amount;
} else {
m.extraActivity += e.amount;
}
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
super.build(context);
final cs = Theme.of(context).colorScheme;
final months = _calculateYearStats();

double yearRegH = 0, yearOtH = 0, yearRegPay = 0, yearOtPay = 0;
double yearPayouts = 0, yearExtraIncome = 0;
int activeMonths = 0, totalDays = 0;
double maxMonthPay = 0;

final includeExtra = widget.settings.includeExtraIncomeInStats;

final Map<String, ({String title, double sum})> yearSeparateSalaryGroups = {};
for (final e in widget.entries) {
if (e.isDisabled ||
e.type != EntryType.payout ||
!e.payoutSeparateRow ||
e.payoutExcludeFromBalance) continue;
final targetYear = e.accountingYear ?? e.date.year;
if (targetYear != _year) continue;
final title = _resolvePayoutCategoryName(e);
final prev = yearSeparateSalaryGroups[title];
yearSeparateSalaryGroups[title] = (
title: title,
sum: (prev?.sum ?? 0) + e.amount,
);
}

for (final m in months) {
yearRegH += m.regHours;
yearOtH += m.otHours;
yearRegPay += m.regPay;
yearOtPay += m.otPay;
yearPayouts += m.payouts;
yearExtraIncome += m.extraActivity;
totalDays += m.shiftDays;
final monthEffectivePay =
m.totalPay + (includeExtra ? m.extraActivity : 0.0);
if (monthEffectivePay > 0) activeMonths++;
if (monthEffectivePay > maxMonthPay) maxMonthPay = monthEffectivePay;
}

final yearShiftPay = yearRegPay + yearOtPay;
final yearDisplayedTotal =
yearShiftPay + (includeExtra ? yearExtraIncome : 0.0);
final yearBalance = yearShiftPay - yearPayouts;
final avgMonthPay =
activeMonths > 0 ? yearDisplayedTotal / activeMonths : 0.0;
final avgDayPay = totalDays > 0 ? yearDisplayedTotal / totalDays : 0.0;

final List<Widget> extraYearCatRows = [];
for (final grp in yearSeparateSalaryGroups.values) {
if (grp.sum <= 0) continue;
extraYearCatRows.add(const SizedBox(height: 6));
extraYearCatRows.add(
_statRow('в т.ч. ${grp.title}', _fmtMoney(grp.sum), Colors.green));
}

return ListView(
  physics: const ClampingScrollPhysics(),
  padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
  children: [
Row(
children: [
Expanded(
child: FilledButton.tonalIcon(
onPressed: _openExcelSheet,
style: FilledButton.styleFrom(
padding: const EdgeInsets.symmetric(vertical: 12),
shape: RoundedRectangleBorder(
borderRadius: BorderRadius.circular(20),
),
),
icon: const Icon(Icons.table_view_rounded, size: 20),
label: const Text(
'Экспорт в Excel',
style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
),
),
),
const SizedBox(width: 10),
Expanded(
child: FilledButton.tonalIcon(
onPressed: _openBackupSheet,
style: FilledButton.styleFrom(
padding: const EdgeInsets.symmetric(vertical: 12),
shape: RoundedRectangleBorder(
borderRadius: BorderRadius.circular(20),
),
),
icon: const Icon(Icons.backup_rounded, size: 20),
label: const Text(
'Резервная копия',
style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
),
),
),
],
),
const SizedBox(height: 14),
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
color: cs.surfaceContainerHighest.withValues(alpha: 0.6),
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
border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.4)),
),
child: Column(
children: [
_statRow('Основные (${_fmtHours(yearRegH)})', _fmtMoney(yearRegPay), Colors.blue),
const SizedBox(height: 6),
_statRow('Переработки (${_fmtHours(yearOtH)})', _fmtMoney(yearOtPay), Colors.orange),
const Divider(height: 20),
_statRow('Итого за год (${_fmtHours(yearRegH + yearOtH)})', _fmtMoney(yearDisplayedTotal), cs.onSurface, bold: true),
const SizedBox(height: 6),
_statRow('Выплачено ЗП', _fmtMoney(yearPayouts), Colors.green),
...extraYearCatRows,
const SizedBox(height: 6),
_statRow('Остаток за год', _fmtMoney(yearBalance), yearBalance >= 0 ? cs.primary : cs.error, bold: true),
const Divider(height: 20),
_statRow('Рабочих дней', '$totalDays дн.', cs.onSurfaceVariant),
const SizedBox(height: 6),
_statRow('Средний доход в месяц', _fmtMoney(avgMonthPay), cs.onSurfaceVariant),
const SizedBox(height: 6),
_statRow('Средний доход в день', _fmtMoney(avgDayPay), cs.onSurfaceVariant),
const Divider(height: 20),
_extraIncomeRow(yearExtraIncome, includeExtra, cs),
],
),
),
const SizedBox(height: 16),
Builder(
builder: (context) {
const double maxBarArea = 92.0;
const double bottomLabelsHeight = 20.0;

double effectivePayFor(_MonthStats m) =>
m.totalPay + (includeExtra ? m.extraActivity : 0.0);

double barHeightFor(_MonthStats m) {
if (maxMonthPay <= 0 || effectivePayFor(m) <= 0) return 0.0;
final regH = m.regPay > 0
? (maxBarArea * (m.regPay / maxMonthPay)).clamp(3.0, maxBarArea)
: 0.0;
final otH = m.otPay > 0
? (maxBarArea * (m.otPay / maxMonthPay)).clamp(3.0, maxBarArea)
: 0.0;
final exH = (includeExtra && m.extraActivity > 0)
? (maxBarArea * (m.extraActivity / maxMonthPay)).clamp(3.0, maxBarArea)
: 0.0;
return (regH + otH + exH).clamp(0.0, maxBarArea);
}

final activeList =
months.where((m) => effectivePayFor(m) > 0).toList();
_MonthStats? maxMonth;
_MonthStats? secondMonth;

if (activeList.isNotEmpty) {
activeList.sort(
(a, b) => effectivePayFor(b).compareTo(effectivePayFor(a)));
maxMonth = activeList.first;

if (activeList.length > 1) {
_MonthStats bestAvg = activeList[1];
double bestDiff =
(effectivePayFor(bestAvg) - avgMonthPay).abs();
for (final candidate in activeList.skip(1)) {
final diff =
(effectivePayFor(candidate) - avgMonthPay).abs();
if (diff < bestDiff) {
bestDiff = diff;
bestAvg = candidate;
}
}
secondMonth = bestAvg;

final maxH = barHeightFor(maxMonth);
if ((maxH - barHeightFor(secondMonth)).abs() < 18.0) {
for (final lower in activeList.skip(1)) {
if ((maxH - barHeightFor(lower)).abs() >= 18.0) {
secondMonth = lower;
break;
}
}
}
}
}

final maxLineBottom =
maxMonth != null ? bottomLabelsHeight + barHeightFor(maxMonth) : 0.0;
final secondLineBottom =
secondMonth != null ? bottomLabelsHeight + barHeightFor(secondMonth) : 0.0;
return Container(
padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
decoration: BoxDecoration(
color: cs.surfaceContainerLow,
borderRadius: BorderRadius.circular(24),
border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.4)),
),
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
const Padding(
padding: EdgeInsets.only(left: 4, bottom: 14),
child: Text('Доход по месяцам', style: TextStyle(fontWeight: FontWeight.w600)),
),
SizedBox(
height: 132,
child: Stack(
clipBehavior: Clip.none,
children: [
if (maxMonth != null)
Positioned(
bottom: maxLineBottom,
left: 0,
right: 0,
child: _chartGuideLine(
label:
'макс. ${_fmtMoney(effectivePayFor(maxMonth))}',
color: cs.onSurfaceVariant.withValues(alpha: 0.35),
textColor: cs.onSurfaceVariant.withValues(alpha: 0.8),
),
),
if (secondMonth != null &&
(maxLineBottom - secondLineBottom).abs() >= 16.0)
Positioned(
bottom: secondLineBottom,
left: 0,
right: 0,
child: _chartGuideLine(
label: _fmtMoney(effectivePayFor(secondMonth)),
color: cs.primary.withValues(alpha: 0.4),
textColor: cs.primary.withValues(alpha: 0.85),
),
),
Row(
crossAxisAlignment: CrossAxisAlignment.end,
children: List.generate(12, (i) {
final m = months[i];
final regH = m.regPay > 0
? (maxBarArea * (m.regPay / maxMonthPay)).clamp(3.0, maxBarArea)
: 0.0;
final otH = m.otPay > 0
? (maxBarArea * (m.otPay / maxMonthPay)).clamp(3.0, maxBarArea)
: 0.0;
final exH = (includeExtra && m.extraActivity > 0)
? (maxBarArea * (m.extraActivity / maxMonthPay)).clamp(3.0, maxBarArea)
: 0.0;
final hasBottom = regH > 0 || otH > 0;
return Expanded(
child: Column(
mainAxisAlignment: MainAxisAlignment.end,
children: [
if (exH > 0)
Container(
width: 14,
height: exH,
decoration: BoxDecoration(
color: Colors.green,
borderRadius: BorderRadius.vertical(
top: const Radius.circular(4),
bottom: hasBottom
? Radius.zero
: const Radius.circular(4),
),
),
),
Container(
width: 14,
height: otH,
decoration: BoxDecoration(
color: Colors.orange,
borderRadius: BorderRadius.vertical(
top: exH == 0
? const Radius.circular(4)
: Radius.zero,
bottom: regH == 0
? const Radius.circular(4)
: Radius.zero,
),
),
),
Container(
width: 14,
height: regH,
decoration: BoxDecoration(
color: Colors.blue,
borderRadius: BorderRadius.vertical(
top: (otH == 0 && exH == 0)
? const Radius.circular(4)
: Radius.zero,
bottom: const Radius.circular(4),
),
),
),
const SizedBox(height: 6),
SizedBox(
height: 14,
child: Text(_shortMonths[i], style: const TextStyle(fontSize: 11)),
),
],
),
);
}),
),
],
),
),
],
),
);
},
),
const SizedBox(height: 16),

  ...months.where((m) => m.hasActivity).map((m) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: widget.onSelectMonth == null
            ? null
            : () async {
          await widget.onSelectMonth!(DateTime(_year, m.month, 1));
          if (mounted) setState(() {});
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          decoration: BoxDecoration(
            color: cs.surfaceContainerLow,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.35)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          _monthNames[m.month - 1],
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: cs.onSurface,
                          ),
                        ),
                        if (m.totalHours > 0) ...[
                          Text(
                            '  •  ${_fmtHours(m.totalHours)}',
                            style: TextStyle(
                              fontSize: 11,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ),
                    Text(
                      m.shiftDays > 0
                          ? '${m.shiftDays} дн.  •  ${_fmtMoney(m.totalPay / m.shiftDays)}/дн.'
                          : '${m.shiftDays} дн.',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
if (m.totalPay > 0 || (includeExtra && m.extraActivity > 0))
Column(
crossAxisAlignment: CrossAxisAlignment.end,
children: [
Text(
_fmtMoney(m.totalPay +
(includeExtra ? m.extraActivity : 0.0)),
style: TextStyle(
fontSize: 15,
fontWeight: FontWeight.bold,
color: cs.onSurface,
),
),
const SizedBox(height: 2),
Row(
mainAxisSize: MainAxisSize.min,
children: [
if (m.regPay > 0 || m.totalPay > 0)
Text(
_fmtMoney(m.regPay),
style: const TextStyle(
fontSize: 11.5,
fontWeight: FontWeight.w500,
color: Colors.blue,
),
),
if (m.otPay > 0) ...[
Text(
'  •  ',
style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
),
Text(
_fmtMoney(m.otPay),
style: const TextStyle(
fontSize: 11.5,
fontWeight: FontWeight.w500,
color: Colors.orange,
),
),
],
if (includeExtra && m.extraActivity > 0) ...[
if (m.totalPay > 0)
Text(
'  •  ',
style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
),
Text(
_fmtMoney(m.extraActivity),
style: const TextStyle(
fontSize: 11.5,
fontWeight: FontWeight.w500,
color: Colors.green,
),
),
],
],
),
],
)
else
Text(
'—',
style: TextStyle(
fontWeight: FontWeight.bold,
color: cs.onSurfaceVariant,
),
),
],
),
),
),
);
}),

  const SizedBox(height: 16),
  OutlinedButton.icon(
    onPressed: widget.onOpenClearDates,
    style: OutlinedButton.styleFrom(
      foregroundColor: cs.onSurface,
      padding: const EdgeInsets.symmetric(vertical: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
    ),
    icon: const Icon(Icons.delete_sweep_outlined, color: Colors.red),
    label: const Text(
      'Очистить смены по дням',
      style: TextStyle(fontWeight: FontWeight.w600),
    ),
  ),
],
);
}

Widget _chartGuideLine({
  required String label,
  required Color color,
  required Color textColor,
}) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Padding(
        padding: const EdgeInsets.only(left: 2, bottom: 1),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: textColor,
          ),
        ),
      ),
      Container(
        height: 1,
        color: color,
      ),
    ],
  );
}

Widget _statRow(String label, String value, Color valueColor, {bool bold = false}) {
  return Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Flexible(
        child: Text(
          label,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontWeight: bold ? FontWeight.w600 : FontWeight.normal),
        ),
      ),
      const SizedBox(width: 8),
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

Widget _extraIncomeRow(double amount, bool active, ColorScheme cs) {
  return Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      GestureDetector(
        onTap: () {
          setState(() {
            widget.settings.includeExtraIncomeInStats = !active;
          });
          StorageService.saveSettings(widget.settings);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: active
                ? Colors.green.withValues(alpha: 0.16)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: active ? Colors.green : cs.outlineVariant,
              width: 1.2,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                active ? Icons.check_circle : Icons.add_circle_outline,
                size: 15,
                color: active ? Colors.green : cs.onSurfaceVariant,
              ),
              const SizedBox(width: 5),
              Text(
                'Доп. доход',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: active ? FontWeight.w600 : FontWeight.normal,
                  color: active ? Colors.green : cs.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
      Text(
        _fmtMoney(amount),
        style: TextStyle(
          color: active ? Colors.green : cs.onSurfaceVariant,
          fontWeight: FontWeight.w600,
        ),
      ),
    ],
  );
}
}