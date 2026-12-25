import 'package:flutter/material.dart';
import 'models.dart';

class AddEntryScreen extends StatefulWidget {
  final DateTime initialDate;
  final AppSettings settings;
  final Map<int, List<WorkEntry>> dayEntriesCache;
  final WorkEntry? existingEntry;
  final ValueChanged<Map<String, dynamic>>? onSaveResult;
  final VoidCallback? onClose;

  const AddEntryScreen({
    super.key,
    required this.initialDate,
    required this.settings,
    required this.dayEntriesCache,
    this.existingEntry,
    this.onSaveResult,
    this.onClose,
  });

  @override
  State<AddEntryScreen> createState() => _AddEntryScreenState();
}

class _AddEntryScreenState extends State<AddEntryScreen> {
late DateTime _pickerMonth;
late Set<DateTime> _selectedDates;
late DateTime _lastTappedDate;
late EntryType _selectedType;
String? _selectedPayoutCategoryId;
bool _payoutSeparateRow = false;
bool _payoutExcludeFromBalance = false;

late int _accountingYear;
late int _accountingMonth;

late TextEditingController _hoursController;
late TextEditingController _rateController;
late TextEditingController _multiplierController;
late TextEditingController _payoutAmountController;
late TextEditingController _noteController;
late ScrollController _scrollController;
late FocusNode _noteFocusNode;
late FocusNode _payoutAmountFocusNode;
final GlobalKey _noteFieldKey = GlobalKey();

final List<String> _monthNames = [
'Январь', 'Февраль', 'Март', 'Апрель', 'Май', 'Июнь',
'Июль', 'Август', 'Сентябрь', 'Октябрь', 'Ноябрь', 'Декабрь'
];

final List<String> _shortWeekDays = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];

DateTime _normalize(DateTime d) => DateTime(d.year, d.month, d.day);
int _dayKey(DateTime d) => d.year * 10000 + d.month * 100 + d.day;

@override
void initState() {
super.initState();
final e = widget.existingEntry;
final start = _normalize(e?.date ?? widget.initialDate);
_pickerMonth = DateTime(start.year, start.month);
_selectedDates = {start};
_lastTappedDate = start;
_selectedType = e?.type ?? EntryType.regularShift;
if (e != null && e.type == EntryType.payout) {
_selectedPayoutCategoryId = e.payoutCategoryId;
_payoutSeparateRow = e.payoutSeparateRow;
_payoutExcludeFromBalance = e.payoutSeparateRow && e.payoutExcludeFromBalance;
}

if (e != null && e.type == EntryType.payout && e.accountingYear != null && e.accountingMonth != null) {
_accountingYear = e.accountingYear!;
_accountingMonth = e.accountingMonth!;
} else {
_setDefaultAccountingMonth(start);
}

final initHours = e != null && e.hours > 0
? e.hours
: (_selectedType == EntryType.overtimeShift
? widget.settings.lastOvertimeHours
: widget.settings.lastRegularHours);

final initRate = e != null && e.rate > 0
? e.rate
: (_selectedType == EntryType.overtimeShift
? widget.settings.lastOvertimeRate
: widget.settings.lastRegularRate);

final initMult = e != null && e.type == EntryType.overtimeShift
? 1.0
: widget.settings.lastOvertimeMultiplier;

_hoursController = TextEditingController(text: formatNumber(initHours));
_rateController = TextEditingController(text: formatNumber(initRate));
_multiplierController = TextEditingController(text: formatNumber(initMult));
_payoutAmountController = TextEditingController(
text: e != null && e.type == EntryType.payout ? formatNumber(e.amount) : '',
);
_noteController = TextEditingController(text: e?.note ?? '');
_scrollController = ScrollController();
_noteFocusNode = FocusNode()..addListener(_onBottomFieldFocus);
_payoutAmountFocusNode = FocusNode()..addListener(_onBottomFieldFocus);
}
@override
void didUpdateWidget(covariant AddEntryScreen oldWidget) {
super.didUpdateWidget(oldWidget);
if (widget.existingEntry != oldWidget.existingEntry ||
widget.initialDate != oldWidget.initialDate) {
final e = widget.existingEntry;
final start = _normalize(e?.date ?? widget.initialDate);
_pickerMonth = DateTime(start.year, start.month);
_selectedDates = {start};
_lastTappedDate = start;
_selectedType = e?.type ?? EntryType.regularShift;
if (e != null && e.type == EntryType.payout) {
_selectedPayoutCategoryId = e.payoutCategoryId;
_payoutSeparateRow = e.payoutSeparateRow;
_payoutExcludeFromBalance = e.payoutSeparateRow && e.payoutExcludeFromBalance;
_payoutAmountController.text = formatNumber(e.amount);
if (e.accountingYear != null && e.accountingMonth != null) {
_accountingYear = e.accountingYear!;
_accountingMonth = e.accountingMonth!;
} else {
_setDefaultAccountingMonth(start);
}
} else {
_selectedPayoutCategoryId = null;
_payoutSeparateRow = false;
_payoutExcludeFromBalance = false;
_payoutAmountController.text = '';
_setDefaultAccountingMonth(start);
final initHours = e != null && e.hours > 0
? e.hours
: (_selectedType == EntryType.overtimeShift
? widget.settings.lastOvertimeHours
: widget.settings.lastRegularHours);
final initRate = e != null && e.rate > 0
? e.rate
: (_selectedType == EntryType.overtimeShift
? widget.settings.lastOvertimeRate
: widget.settings.lastRegularRate);
final initMult = e != null && e.type == EntryType.overtimeShift
? 1.0
: widget.settings.lastOvertimeMultiplier;
_hoursController.text = formatNumber(initHours);
_rateController.text = formatNumber(initRate);
_multiplierController.text = formatNumber(initMult);
}
_noteController.text = e?.note ?? '';
}
}

void _jumpToBottomNow() {
WidgetsBinding.instance.addPostFrameCallback((_) {
if (!mounted || !_scrollController.hasClients) return;
_scrollController.jumpTo(_scrollController.position.maxScrollExtent);
});
}

void _onBottomFieldFocus() {
if (_noteFocusNode.hasFocus || _payoutAmountFocusNode.hasFocus) {
_jumpToBottomNow();
}
}

@override
void dispose() {
_noteFocusNode.removeListener(_onBottomFieldFocus);
_payoutAmountFocusNode.removeListener(_onBottomFieldFocus);
_noteFocusNode.dispose();
_payoutAmountFocusNode.dispose();
_scrollController.dispose();
_hoursController.dispose();
_rateController.dispose();
_multiplierController.dispose();
_payoutAmountController.dispose();
_noteController.dispose();
super.dispose();
}

void _setDefaultAccountingMonth(DateTime date) {
if (date.day <= 10) {
final prev = DateTime(date.year, date.month - 1);
_accountingYear = prev.year;
_accountingMonth = prev.month;
} else {
_accountingYear = date.year;
_accountingMonth = date.month;
}
}

void _changeAccountingMonth(int offset) {
setState(() {
final next = DateTime(_accountingYear, _accountingMonth + offset);
_accountingYear = next.year;
_accountingMonth = next.month;
});
}

double get _currentMultiplier {
if (_selectedType != EntryType.overtimeShift) return 1.0;
final m = double.tryParse(_multiplierController.text.replaceAll(',', '.')) ?? 1.0;
return m > 0 ? m : 1.0;
}

double get _calculatedShiftSum {
final h = double.tryParse(_hoursController.text.replaceAll(',', '.')) ?? 0;
final r = double.tryParse(_rateController.text.replaceAll(',', '.')) ?? 0;
return h * r * _currentMultiplier;
}
Color _activeColorForType(EntryType type) {
switch (type) {
case EntryType.regularShift:
return Colors.blue;
case EntryType.overtimeShift:
return Colors.orange;
case EntryType.payout:
return Colors.green;
}
}

void _onTypeChanged(EntryType newType) {
if (_selectedType == newType) return;
setState(() {
_selectedType = newType;
if (newType == EntryType.payout) {
_selectedDates = {_lastTappedDate};
_pickerMonth = DateTime(_lastTappedDate.year, _lastTappedDate.month);
_setDefaultAccountingMonth(_lastTappedDate);
} else if (widget.existingEntry == null) {
if (newType == EntryType.regularShift) {
_hoursController.text = formatNumber(widget.settings.lastRegularHours);
} else if (newType == EntryType.overtimeShift) {
_hoursController.text = formatNumber(widget.settings.lastOvertimeHours);
_multiplierController.text = formatNumber(widget.settings.lastOvertimeMultiplier);
}
}
});
if (_noteFocusNode.hasFocus || _payoutAmountFocusNode.hasFocus) {
_jumpToBottomNow();
}
}

void _toggleDate(DateTime date) {
final norm = _normalize(date);
setState(() {
_lastTappedDate = norm;
if (_selectedType == EntryType.payout) {
_selectedDates = {norm};
_setDefaultAccountingMonth(norm);
} else {
if (_selectedDates.contains(norm)) {
if (_selectedDates.length > 1) {
_selectedDates.remove(norm);
}
} else {
_selectedDates.add(norm);
}
}
});
}

void _finishWithResult(Map<String, dynamic> payload) {
FocusManager.instance.primaryFocus?.unfocus();
if (widget.onSaveResult != null) {
widget.onSaveResult!(payload);
} else {
Navigator.pop(context, payload);
}
}

void _save() {
if (_selectedDates.isEmpty) return;
final List<WorkEntry> created = [];
int counter = 0;

if (_selectedType == EntryType.payout) {
final amount = double.tryParse(_payoutAmountController.text.replaceAll(',', '.')) ?? 0;
if (amount <= 0) return;

final singleDate = _selectedDates.first;
final existing = widget.existingEntry;

String? catName;
bool catSeparate = false;
bool catExclude = false;

if (_selectedPayoutCategoryId != null) {
if (existing != null &&
existing.type == EntryType.payout &&
existing.payoutCategoryId == _selectedPayoutCategoryId &&
existing.payoutCategoryName != null) {
catName = existing.payoutCategoryName;
} else {
final cfg = widget.settings.getPayoutCategory(_selectedPayoutCategoryId);
if (cfg != null) {
final trimmed = cfg.name.trim();
catName = trimmed.isNotEmpty
? trimmed
: (_selectedPayoutCategoryId == 'cat1' ? 'Наличные' : 'Премия');
} else {
catName = _selectedPayoutCategoryId == 'cat1' ? 'Наличные' : 'Премия';
}
}
catSeparate = _payoutSeparateRow;
catExclude = _payoutSeparateRow && _payoutExcludeFromBalance;
}

created.add(WorkEntry(
id: '${DateTime.now().millisecondsSinceEpoch}_${counter++}',
date: singleDate,
type: EntryType.payout,
amount: amount,
note: _noteController.text.trim(),
accountingYear: _accountingYear,
accountingMonth: _accountingMonth,
payoutCategoryId: _selectedPayoutCategoryId,
payoutCategoryName: catName,
payoutSeparateRow: catSeparate,
payoutExcludeFromBalance: catExclude,
));
_finishWithResult({'entries': created, 'replacedId': widget.existingEntry?.id});
} else {
final hours = double.tryParse(_hoursController.text.replaceAll(',', '.')) ?? 0;
final baseRate = double.tryParse(_rateController.text.replaceAll(',', '.')) ?? 0;
if (hours <= 0 || baseRate <= 0) return;

final mult = _currentMultiplier;
final effectiveRate = baseRate * mult;
if (_selectedType == EntryType.overtimeShift) {
widget.settings.lastOvertimeMultiplier = mult;
}

for (final date in _selectedDates) {
created.add(WorkEntry(
id: '${DateTime.now().millisecondsSinceEpoch}_${counter++}',
date: date,
type: _selectedType,
hours: hours,
rate: effectiveRate,
amount: hours * effectiveRate,
note: _noteController.text.trim(),
));
}
_finishWithResult({
'entries': created,
'replacedId': widget.existingEntry?.id,
'savedType': _selectedType,
'savedHours': hours,
'savedRate': baseRate,
});
}
}
void _saveFromTemplate(ShiftTemplate tpl, EntryType targetType) {
if (_selectedDates.isEmpty) return;
final List<WorkEntry> created = [];
int counter = 0;

for (final date in _selectedDates) {
created.add(WorkEntry(
id: '${DateTime.now().millisecondsSinceEpoch}_${counter++}',
date: date,
type: targetType,
hours: tpl.hours,
rate: tpl.rate,
amount: tpl.hours * tpl.rate,
note: _noteController.text.trim(),
));
}
_finishWithResult({
'entries': created,
'replacedId': widget.existingEntry?.id,
});
}

Widget _buildCompactCalendar(bool isDark) {
final daysInMonth = DateUtils.getDaysInMonth(_pickerMonth.year, _pickerMonth.month);
final rawWeekday = DateTime(_pickerMonth.year, _pickerMonth.month, 1).weekday;
final offset = (rawWeekday - widget.settings.firstDayOfWeek + 7) % 7;
final totalCells = daysInMonth + offset;
final rowCount = (totalCells / 7).ceil();
final activeColor = _activeColorForType(_selectedType);
final isPayout = _selectedType == EntryType.payout;

final orderedDays = List.generate(7, (i) {
final idx = (widget.settings.firstDayOfWeek - 1 + i) % 7;
return _shortWeekDays[idx];
});

return Container(
margin: const EdgeInsets.symmetric(horizontal: 6),
padding: const EdgeInsets.fromLTRB(6, 0, 6, 4),
decoration: BoxDecoration(
color: isDark ? const Color(0xFF1A1D21) : Colors.grey.shade50,
border: Border.all(color: isDark ? Colors.grey.shade800 : Colors.grey.shade300),
borderRadius: BorderRadius.circular(10),
),
child: Column(
children: [
SizedBox(
height: 32,
child: Row(
mainAxisAlignment: MainAxisAlignment.spaceBetween,
children: [
IconButton(
icon: const Icon(Icons.chevron_left, size: 20),
padding: EdgeInsets.zero,
constraints: const BoxConstraints(),
onPressed: () => setState(() => _pickerMonth = DateTime(_pickerMonth.year, _pickerMonth.month - 1)),
),
Text(
isPayout
? '${_monthNames[_pickerMonth.month - 1]} ${_pickerMonth.year}'
: '${_monthNames[_pickerMonth.month - 1]} ${_pickerMonth.year} (выбрано: ${_selectedDates.length})',
style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
),
IconButton(
icon: const Icon(Icons.chevron_right, size: 20),
padding: EdgeInsets.zero,
constraints: const BoxConstraints(),
onPressed: () => setState(() => _pickerMonth = DateTime(_pickerMonth.year, _pickerMonth.month + 1)),
),
],
),
),
Row(
children: orderedDays
.map((d) => Expanded(
child: Center(
child: Text(d, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey)),
),
))
.toList(),
),
const SizedBox(height: 2),
Column(
children: List.generate(rowCount, (r) {
return Row(
children: List.generate(7, (c) {
final index = r * 7 + c;
if (index < offset || index >= totalCells) {
return const Expanded(child: SizedBox(height: 28));
}
final day = index - offset + 1;
final date = DateTime(_pickerMonth.year, _pickerMonth.month, day);
final isChosen = _selectedDates.contains(date);
final existing = widget.dayEntriesCache[_dayKey(date)] ?? const <WorkEntry>[];

final List<Color> dotColors = existing
.where((e) => !e.isDisabled)
.map((e) {
if (e.type == EntryType.regularShift) return Colors.blue;
if (e.type == EntryType.overtimeShift) return Colors.orange;
return Colors.green;
}).toList();

return Expanded(
child: Listener(
behavior: HitTestBehavior.opaque,
onPointerDown: (_) => _toggleDate(date),
child: Container(
height: 28,
margin: const EdgeInsets.all(1.2),
decoration: BoxDecoration(
color: isChosen
? activeColor.withValues(alpha: isDark ? 0.28 : 0.16)
: (isDark ? const Color(0xFF24282E) : Colors.grey.shade100),
borderRadius: BorderRadius.circular(5),
border: Border.all(
color: isChosen ? activeColor : (isDark ? Colors.grey.shade800 : Colors.grey.shade300),
width: isChosen ? 1.5 : 0.8,
),
),
child: Column(
mainAxisAlignment: MainAxisAlignment.center,
children: [
Text(
'$day',
style: TextStyle(
fontWeight: isChosen ? FontWeight.bold : FontWeight.w500,
fontSize: 11,
height: 1.05,
color: isChosen
? (isDark ? Colors.white : activeColor.shade900)
: (isDark ? Colors.grey.shade300 : Colors.black87),
),
),
if (dotColors.isNotEmpty) ...[
const SizedBox(height: 1.5),
Row(
mainAxisAlignment: MainAxisAlignment.center,
children: dotColors.take(6).map((col) {
return Container(
margin: const EdgeInsets.symmetric(horizontal: 0.6),
width: 3.2,
height: 3.2,
decoration: BoxDecoration(color: col, shape: BoxShape.circle),
);
}).toList(),
),
],
],
),
),
),
);
}),
);
}),
),
],
),
);
}
Widget _buildTypeTab(EntryType type, String label, bool isDark) {
final isSelected = _selectedType == type;
final activeColor = _activeColorForType(type);

return Expanded(
child: GestureDetector(
onTap: () => _onTypeChanged(type),
child: AnimatedContainer(
duration: const Duration(milliseconds: 160),
padding: const EdgeInsets.symmetric(vertical: 8),
decoration: BoxDecoration(
color: isSelected
? activeColor.withValues(alpha: isDark ? 0.28 : 0.16)
: Colors.transparent,
borderRadius: BorderRadius.circular(18),
border: Border.all(
color: isSelected ? activeColor : Colors.transparent,
width: 1.5,
),
),
child: Center(
child: Text(
label,
maxLines: 1,
softWrap: false,
style: TextStyle(
fontSize: 13,
fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
color: isSelected
? (isDark ? Colors.white : activeColor.shade900)
: (isDark ? Colors.grey.shade400 : Colors.black87),
),
),
),
),
),
);
}

Widget _buildShiftInputsRow(String sym, bool isOvertime, bool isDark) {
final borderColor = isDark ? Colors.grey.shade700 : Colors.grey.shade400;

return Column(
crossAxisAlignment: CrossAxisAlignment.stretch,
children: [
Row(
children: [
Expanded(
flex: isOvertime ? 3 : 2,
child: Row(
children: [
const Expanded(
child: Center(
child: Text('Часы', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
),
),
Expanded(
child: Center(
child: Text('Ставка ($sym)', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
),
),
if (isOvertime)
const Expanded(
child: Center(
child: Text('Коэф.', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
),
),
],
),
),
if (isOvertime) ...[
const SizedBox(width: 8),
const SizedBox(width: 102),
],
],
),
const SizedBox(height: 4),
Row(
children: [
Expanded(
flex: isOvertime ? 3 : 2,
child: Container(
height: 38,
decoration: BoxDecoration(
borderRadius: BorderRadius.circular(19),
border: Border.all(color: borderColor),
),
child: ClipRRect(
borderRadius: BorderRadius.circular(18),
child: Row(
children: [
Expanded(
child: TextField(
controller: _hoursController,
textAlign: TextAlign.center,
keyboardType: const TextInputType.numberWithOptions(decimal: true),
style: const TextStyle(fontSize: 13.5),
onChanged: (_) => setState(() {}),
decoration: const InputDecoration(
border: InputBorder.none,
isDense: true,
contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 9),
),
),
),
Container(width: 0.8, color: borderColor),
Expanded(
child: TextField(
controller: _rateController,
textAlign: TextAlign.center,
keyboardType: const TextInputType.numberWithOptions(decimal: true),
style: const TextStyle(fontSize: 13.5),
onChanged: (_) => setState(() {}),
decoration: const InputDecoration(
border: InputBorder.none,
isDense: true,
contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 9),
),
),
),

if (isOvertime) ...[
Container(width: 0.8, color: borderColor),
Expanded(
child: TextField(
controller: _multiplierController,
textAlign: TextAlign.center,
keyboardType: const TextInputType.numberWithOptions(decimal: true),
style: const TextStyle(fontSize: 13.5),
onChanged: (_) => setState(() {}),
decoration: const InputDecoration(
border: InputBorder.none,
isDense: true,
contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 9),
),
),
),
],
],
),
),
),
),
if (isOvertime) ...[
const SizedBox(width: 8),
Container(
width: 102,
height: 38,
decoration: BoxDecoration(
borderRadius: BorderRadius.circular(19),
border: Border.all(color: borderColor),
),
child: ClipRRect(
borderRadius: BorderRadius.circular(18),
child: Row(
children: [
Expanded(
child: InkWell(
onTap: () => setState(() {
_multiplierController.text = formatNumber(widget.settings.overtimePreset1);
}),
child: Center(
child: Text(
'×${formatNumber(widget.settings.overtimePreset1)}',
style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
),
),
),
),
Container(width: 0.8, color: borderColor),
Expanded(
child: InkWell(
onTap: () => setState(() {
_multiplierController.text = formatNumber(widget.settings.overtimePreset2);
}),
child: Center(
child: Text(
'×${formatNumber(widget.settings.overtimePreset2)}',
style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
),
),
),
),
],
),
),
),
],
],
),
],
);
}

String _capitalizeFirst(String s) {
final t = s.trim();
if (t.isEmpty) return t;
return t[0].toUpperCase() + t.substring(1);
}

Widget _buildQuickTemplatesRow(String sym, bool isDark) {
final regTpl = widget.settings.regularTpl1;
final ovTpl = widget.settings.overtimeTpl1;

final List<Widget> buttons = [];
if (regTpl.enabled) {
buttons.add(
Expanded(
child: OutlinedButton(
onPressed: () => _saveFromTemplate(regTpl, EntryType.regularShift),
style: OutlinedButton.styleFrom(
foregroundColor: isDark ? Colors.white : Colors.blue.shade900,
side: BorderSide(color: Colors.blue.withValues(alpha: 0.6)),
padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
visualDensity: VisualDensity.compact,
),
child: Text(
'${formatNumber(regTpl.hours)}ч / ${formatNumber(regTpl.rate)}$sym',
maxLines: 1,
softWrap: false,
style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
),
),
),
);
}

if (regTpl.enabled && ovTpl.enabled) {
buttons.add(const SizedBox(width: 8));
}
if (ovTpl.enabled) {
buttons.add(
Expanded(
child: OutlinedButton(
onPressed: () => _saveFromTemplate(ovTpl, EntryType.overtimeShift),
style: OutlinedButton.styleFrom(
foregroundColor: isDark ? Colors.white : Colors.orange.shade900,
side: BorderSide(color: Colors.orange.withValues(alpha: 0.6)),
padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
visualDensity: VisualDensity.compact,
),
child: Text(
'${formatNumber(ovTpl.hours)}ч / ${formatNumber(ovTpl.rate)}$sym',
maxLines: 1,
softWrap: false,
style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
),
),
),
);
}

if (buttons.isEmpty) return const SizedBox.shrink();
return Padding(
padding: const EdgeInsets.only(top: 8),
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Padding(
padding: const EdgeInsets.only(left: 6, bottom: 4),
child: Text(
'Быстрый ввод',
style: TextStyle(
fontSize: 11.5,
fontWeight: FontWeight.w600,
color: isDark ? Colors.grey.shade400 : Colors.grey.shade700,
),
),
),
Row(children: buttons),
],
),
);
}

Widget _buildCapsuleChip({
required String label,
required bool active,
required bool isDark,
required VoidCallback onTap,
bool iconRight = false,
}) {
final inactiveBorder = isDark ? Colors.grey.shade700 : Colors.grey.shade400;
final inactiveText = isDark ? Colors.grey.shade300 : Colors.grey.shade800;

final iconWidget = Icon(
active ? Icons.check_circle : Icons.add_circle_outline,
size: 15,
color: active ? Colors.green : inactiveText,
);

final textWidget = Text(
label,
maxLines: 1,
softWrap: false,
style: TextStyle(
fontSize: 13,
fontWeight: active ? FontWeight.w600 : FontWeight.normal,
color: active
? (isDark ? Colors.green.shade300 : Colors.green.shade800)
: inactiveText,
),
);

return GestureDetector(
onTap: onTap,
child: AnimatedContainer(
duration: const Duration(milliseconds: 160),
padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
decoration: BoxDecoration(
color: active
? Colors.green.withValues(alpha: isDark ? 0.24 : 0.16)
: Colors.transparent,
borderRadius: BorderRadius.circular(15),
border: Border.all(
color: active ? Colors.green : inactiveBorder,
width: active ? 1.4 : 1.0,
),
),
child: Row(
mainAxisSize: MainAxisSize.min,
children: iconRight
? [textWidget, const SizedBox(width: 5), iconWidget]
: [iconWidget, const SizedBox(width: 5), textWidget],
),
),
);
}

Widget _buildPayoutCategoriesRow(bool isDark) {
final existing = widget.existingEntry;
final List<({String id, String label})> items = [];

for (final c in widget.settings.payoutCategories) {
final isSelected = _selectedPayoutCategoryId == c.id;
if (!c.enabled && !isSelected) continue;
String rawLabel;
if (isSelected &&
existing != null &&
existing.type == EntryType.payout &&
existing.payoutCategoryId == c.id &&
existing.payoutCategoryName != null &&
existing.payoutCategoryName!.trim().isNotEmpty) {
rawLabel = existing.payoutCategoryName!.trim();
} else {
rawLabel = c.name.trim().isNotEmpty ? c.name.trim() : 'Категория';
}
items.add((id: c.id, label: _capitalizeFirst(rawLabel)));
}

if (_selectedPayoutCategoryId != null &&
!items.any((it) => it.id == _selectedPayoutCategoryId)) {
final savedName = existing?.payoutCategoryName?.trim();
final fallback = (savedName != null && savedName.isNotEmpty)
? savedName
: (_selectedPayoutCategoryId == 'cat1' ? 'Наличные' : 'Премия');
items.add((
id: _selectedPayoutCategoryId!,
label: _capitalizeFirst(fallback),
));
}

if (items.isEmpty) return const SizedBox.shrink();

return Padding(
padding: const EdgeInsets.only(top: 8),
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Padding(
padding: const EdgeInsets.only(left: 6, bottom: 5),
child: Text(
'Категория выплаты',
style: TextStyle(
fontSize: 11.5,
fontWeight: FontWeight.w600,
color: isDark ? Colors.grey.shade400 : Colors.grey.shade700,
),
),
),
Wrap(
spacing: 8,
runSpacing: 6,
children: items.map((it) {
final isSelected = _selectedPayoutCategoryId == it.id;
return _buildCapsuleChip(
label: it.label,
active: isSelected,
isDark: isDark,
onTap: () {
setState(() {
if (isSelected) {
_selectedPayoutCategoryId = null;
_payoutSeparateRow = false;
_payoutExcludeFromBalance = false;
} else {
_selectedPayoutCategoryId = it.id;
}
});
},
);
}).toList(),
),
if (_selectedPayoutCategoryId != null) ...[
const SizedBox(height: 8),
Align(
alignment: Alignment.centerRight,
child: Wrap(
alignment: WrapAlignment.end,
spacing: 8,
runSpacing: 6,
children: [
_buildCapsuleChip(
label: 'Выводить отдельной строкой',
active: _payoutSeparateRow,
isDark: isDark,
iconRight: true,
onTap: () {
setState(() {
_payoutSeparateRow = !_payoutSeparateRow;
if (!_payoutSeparateRow) {
_payoutExcludeFromBalance = false;
}
});
},
),
if (_payoutSeparateRow)
_buildCapsuleChip(
label: 'Не учитывать в балансе',
active: _payoutExcludeFromBalance,
isDark: isDark,
iconRight: true,
onTap: () {
setState(() {
_payoutExcludeFromBalance = !_payoutExcludeFromBalance;
});
},
),
],
),
),
],
],
),
);
}

Widget _buildNoteField(Color borderColor, bool isPayout) {
return ConstrainedBox(
key: _noteFieldKey,
constraints: const BoxConstraints(minHeight: 38),
child: Container(
decoration: BoxDecoration(
borderRadius: BorderRadius.circular(19),
border: Border.all(color: borderColor),
),
child: ClipRRect(
borderRadius: BorderRadius.circular(18),
child: TextField(
controller: _noteController,
focusNode: _noteFocusNode,
minLines: 1,
maxLines: 2,
textInputAction: TextInputAction.done,
scrollPadding: EdgeInsets.zero,
onTap: _jumpToBottomNow,
onChanged: (_) {
if (_noteFocusNode.hasFocus) {
_jumpToBottomNow();
}
},
style: const TextStyle(fontSize: 13.5),
decoration: InputDecoration(
hintText: isPayout ? 'Комментарий (например: Аванс)' : 'Заметка (необязательно)',
border: InputBorder.none,
isDense: true,
contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
),
),
),
),
);
}

@override
Widget build(BuildContext context) {
final isDark = Theme.of(context).brightness == Brightness.dark;
final borderColor = isDark ? Colors.grey.shade700 : Colors.grey.shade400;
final isPayout = _selectedType == EntryType.payout;
final isOvertime = _selectedType == EntryType.overtimeShift;
final isEditing = widget.existingEntry != null;
final sym = widget.settings.currencySymbol;
final activeColor = _activeColorForType(_selectedType);

return GestureDetector(
behavior: HitTestBehavior.translucent,
onHorizontalDragEnd: (details) {
final dx = details.primaryVelocity ?? 0;
if (dx.abs() < 150) return;
final values = EntryType.values;
final currentIndex = values.indexOf(_selectedType);
if (dx < 0 && currentIndex < values.length - 1) {
_onTypeChanged(values[currentIndex + 1]);
} else if (dx > 0 && currentIndex > 0) {
_onTypeChanged(values[currentIndex - 1]);
}
},
child: Scaffold(
resizeToAvoidBottomInset: false,
appBar: AppBar(
toolbarHeight: 42,
leading: widget.onClose != null
? IconButton(
icon: const Icon(Icons.arrow_back),
onPressed: widget.onClose,
)
: null,
title: Text(
isEditing ? 'Редактирование' : 'Новая запись',
style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
),
centerTitle: true,
),
body: SafeArea(
top: false,
child: _KeyboardInsetBox(
onInsetGrowing: () {
if (_noteFocusNode.hasFocus || _payoutAmountFocusNode.hasFocus) {
_jumpToBottomNow();
}
},
child: Column(
children: [
Padding(
padding: const EdgeInsets.fromLTRB(12, 2, 12, 6),
child: Container(
padding: const EdgeInsets.all(3),
decoration: BoxDecoration(
color: isDark ? const Color(0xFF1E2228) : Colors.grey.shade200,
borderRadius: BorderRadius.circular(20),
),
child: Row(
children: [
_buildTypeTab(EntryType.regularShift, 'Основная', isDark),
_buildTypeTab(EntryType.overtimeShift, 'Переработка', isDark),
_buildTypeTab(EntryType.payout, 'Выплата', isDark),
],
),
),
),
Expanded(
child: SingleChildScrollView(
controller: _scrollController,
physics: const ClampingScrollPhysics(),
keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
child: Column(
crossAxisAlignment: CrossAxisAlignment.stretch,
children: [
RepaintBoundary(
child: _buildCompactCalendar(isDark),
),
const SizedBox(height: 6),
if (!isPayout) ...[
Container(
padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 10),
decoration: BoxDecoration(
color: activeColor.withValues(alpha: isDark ? 0.25 : 0.16),
borderRadius: BorderRadius.circular(10),
border: Border.all(color: activeColor, width: 1.5),
),
child: Text(
_selectedDates.length > 1
? 'Смена: ${formatNumber(_calculatedShiftSum)} $sym  •  Всего (${_selectedDates.length} дн.): ${formatNumber(_calculatedShiftSum * _selectedDates.length)} $sym'
: 'Итого за смену: ${formatNumber(_calculatedShiftSum)} $sym',
style: TextStyle(
fontSize: 13.5,
fontWeight: FontWeight.bold,
color: isDark ? Colors.white : activeColor.shade900,
),
textAlign: TextAlign.center,
),
),
const SizedBox(height: 6),
_buildShiftInputsRow(sym, isOvertime, isDark),
const SizedBox(height: 8),
_buildNoteField(borderColor, false),
_buildQuickTemplatesRow(sym, isDark),
] else ...[
const Center(
child: Text('Учет за месяц', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
),
const SizedBox(height: 4),
Container(
height: 38,
decoration: BoxDecoration(
borderRadius: BorderRadius.circular(19),
border: Border.all(color: borderColor),
),
child: Row(
mainAxisAlignment: MainAxisAlignment.spaceBetween,
children: [
IconButton(
icon: const Icon(Icons.chevron_left, size: 20),
padding: EdgeInsets.zero,
onPressed: () => _changeAccountingMonth(-1),
),
Text(
'${_monthNames[_accountingMonth - 1]} $_accountingYear',
style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
),
IconButton(
icon: const Icon(Icons.chevron_right, size: 20),
padding: EdgeInsets.zero,
onPressed: () => _changeAccountingMonth(1),
),
],
),
),
  const SizedBox(height: 8),
  Container(
    height: 38,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(19),
      border: Border.all(color: borderColor),
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: TextField(
        controller: _payoutAmountController,
        focusNode: _payoutAmountFocusNode,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        scrollPadding: EdgeInsets.zero,
        onTap: _jumpToBottomNow,
        style: const TextStyle(fontSize: 13.5),
        decoration: InputDecoration(
          hintText: 'Сумма выплаты ($sym)',
          border: InputBorder.none,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        ),
      ),
    ),
  ),
  const SizedBox(height: 8),
  _buildNoteField(borderColor, true),
  _buildPayoutCategoriesRow(isDark),
],
],
),
),
),
  Padding(
    padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
    child: SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: _save,
        style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 11)),
        child: Text(isEditing ? 'Сохранить изменения' : 'Сохранить', style: const TextStyle(fontSize: 15)),
      ),
    ),
  ),
],
),
),
),
),
);
}
}

class _KeyboardInsetBox extends StatefulWidget {
  final Widget child;
  final VoidCallback onInsetGrowing;

  const _KeyboardInsetBox({
    required this.child,
    required this.onInsetGrowing,
  });

  @override
  State<_KeyboardInsetBox> createState() => _KeyboardInsetBoxState();
}

class _KeyboardInsetBoxState extends State<_KeyboardInsetBox> {
  double _prevBottom = 0;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    if (bottom > _prevBottom) {
      widget.onInsetGrowing();
    }
    _prevBottom = bottom;

    return Column(
      children: [
        Expanded(child: widget.child),
        SizedBox(height: bottom),
      ],
    );
  }
}

extension on Color {
  Color get shade900 => HSLColor.fromColor(this).withLightness(0.28).toColor();
}

