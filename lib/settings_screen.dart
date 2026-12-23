import 'package:flutter/material.dart';
import 'models.dart';
import 'data_screen.dart';

class SettingsScreen extends StatefulWidget {
  final AppSettings settings;
  final List<WorkEntry> entries;
  final Map<int, List<WorkEntry>> dayEntriesCache;
  final ValueChanged<ClearFilterResult> onClearDates;
  final Future<void> Function(String rawJson) onRestoreJson;
  final Future<void> Function(DateTime month)? onSelectMonth;

  const SettingsScreen({
    super.key,
    required this.settings,
    required this.entries,
    required this.dayEntriesCache,
    required this.onClearDates,
    required this.onRestoreJson,
    this.onSelectMonth,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with SingleTickerProviderStateMixin {
late ThemeMode _themeMode;
late String _currencyType;
late TextEditingController _customSymbolCtrl;
late TextEditingController _customNameCtrl;
late int _firstDayOfWeek;
late CellDisplayMode _cellDisplayMode;

late TextEditingController _mult1Ctrl;
late TextEditingController _mult2Ctrl;

late bool _regEnabled;
late TextEditingController _regHoursCtrl;
late TextEditingController _regRateCtrl;

late bool _ovEnabled;
late TextEditingController _ovHoursCtrl;
late TextEditingController _ovRateCtrl;

final List<({String id, bool enabled, TextEditingController ctrl})> _catItems = [];

bool _advancedExpanded = false;
late final AnimationController _advancedCtrl;
late final Animation<double> _advancedCurve;
bool _popped = false;
late final PageController _pageController;
late final ScrollController _settingsScrollController;
final GlobalKey _advancedBlockKey = GlobalKey();

final List<String> _shortDays = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];

@override
void initState() {
super.initState();
_pageController = PageController(initialPage: 0);
_settingsScrollController = ScrollController();
_advancedCtrl = AnimationController(
vsync: this,
duration: const Duration(milliseconds: 360),
);
_advancedCurve = CurvedAnimation(
parent: _advancedCtrl,
curve: Curves.easeOutCubic,
reverseCurve: Curves.easeInCubic,
);
_advancedCtrl.addListener(_onAdvancedTick);
final s = widget.settings;
_themeMode = s.themeMode;
_currencyType = s.currencyType;
_customSymbolCtrl = TextEditingController(text: s.customSymbol);
_customNameCtrl = TextEditingController(text: s.customName);
_firstDayOfWeek = s.firstDayOfWeek;
_cellDisplayMode = s.cellDisplayMode;

_mult1Ctrl = TextEditingController(text: formatNumber(s.overtimePreset1));
_mult2Ctrl = TextEditingController(text: formatNumber(s.overtimePreset2));

_regEnabled = s.regularTpl1.enabled;
_regHoursCtrl = TextEditingController(text: formatNumber(s.regularTpl1.hours));
_regRateCtrl = TextEditingController(text: formatNumber(s.regularTpl1.rate));

_ovEnabled = s.overtimeTpl1.enabled;
_ovHoursCtrl = TextEditingController(text: formatNumber(s.overtimeTpl1.hours));
_ovRateCtrl = TextEditingController(text: formatNumber(s.overtimeTpl1.rate));

_loadCategoriesFromSettings(s);
}
void _loadCategoriesFromSettings(AppSettings s) {
for (final item in _catItems) {
item.ctrl.dispose();
}
_catItems.clear();
for (final c in s.payoutCategories) {
_catItems.add((
id: c.id,
enabled: c.enabled,
ctrl: TextEditingController(text: c.name),
));
}
}

void _syncFromSettings() {
final s = widget.settings;
_themeMode = s.themeMode;
_currencyType = s.currencyType;
_customSymbolCtrl.text = s.customSymbol;
_customNameCtrl.text = s.customName;
_firstDayOfWeek = s.firstDayOfWeek;
_cellDisplayMode = s.cellDisplayMode;

_mult1Ctrl.text = formatNumber(s.overtimePreset1);
_mult2Ctrl.text = formatNumber(s.overtimePreset2);

_regEnabled = s.regularTpl1.enabled;
_regHoursCtrl.text = formatNumber(s.regularTpl1.hours);
_regRateCtrl.text = formatNumber(s.regularTpl1.rate);

_ovEnabled = s.overtimeTpl1.enabled;
_ovHoursCtrl.text = formatNumber(s.overtimeTpl1.hours);
_ovRateCtrl.text = formatNumber(s.overtimeTpl1.rate);

_loadCategoriesFromSettings(s);
}

@override
void dispose() {
_advancedCtrl.removeListener(_onAdvancedTick);
_advancedCtrl.dispose();
_pageController.dispose();
_settingsScrollController.dispose();
_customSymbolCtrl.dispose();
_customNameCtrl.dispose();
_mult1Ctrl.dispose();
_mult2Ctrl.dispose();
_regHoursCtrl.dispose();
_regRateCtrl.dispose();
_ovHoursCtrl.dispose();
_ovRateCtrl.dispose();
for (final item in _catItems) {
item.ctrl.dispose();
}
super.dispose();
}

void _onAdvancedTick() {
if (!_advancedExpanded || !_settingsScrollController.hasClients) return;
final ctx = _advancedBlockKey.currentContext;
if (ctx == null) return;
final box = ctx.findRenderObject() as RenderBox?;
final listBox = _settingsScrollController.position.context.storageContext
.findRenderObject() as RenderBox?;
if (box == null || listBox == null) return;

final dy = box.localToGlobal(Offset.zero, ancestor: listBox).dy;
final desired = (_settingsScrollController.offset + dy - 8)
.clamp(0.0, _settingsScrollController.position.maxScrollExtent);
if (desired > _settingsScrollController.offset) {
_settingsScrollController.jumpTo(desired);
}
}

void _toggleAdvancedSection() {
final next = !_advancedExpanded;
setState(() => _advancedExpanded = next);
if (next) {
_advancedCtrl.forward();
} else {
_advancedCtrl.reverse();
}
}

double _parseNum(TextEditingController ctrl, double fallback) {
final v = double.tryParse(ctrl.text.replaceAll(',', '.'));
return (v != null && v > 0) ? v : fallback;
}

void _applyValues() {
final s = widget.settings;
s.themeMode = _themeMode;
s.currencyType = _currencyType;
s.customSymbol = _customSymbolCtrl.text.trim();
s.customName = _customNameCtrl.text.trim();
s.firstDayOfWeek = _firstDayOfWeek;
s.cellDisplayMode = _cellDisplayMode;

s.overtimePreset1 = _parseNum(_mult1Ctrl, 1.5);
s.overtimePreset2 = _parseNum(_mult2Ctrl, 2.0);

s.regularTpl1 = ShiftTemplate(
enabled: _regEnabled,
hours: _parseNum(_regHoursCtrl, 8),
rate: _parseNum(_regRateCtrl, 500),
);
s.overtimeTpl1 = ShiftTemplate(
enabled: _ovEnabled,
hours: _parseNum(_ovHoursCtrl, 2),
rate: _parseNum(_ovRateCtrl, 750),
);

s.payoutCategories = List.generate(_catItems.length, (i) {
final item = _catItems[i];
final trimmed = item.ctrl.text.trim();
final fallback = i == 0
? 'Наличные'
: (i == 1 ? 'Премия' : 'Категория ${i + 1}');
return PayoutCategoryConfig(
id: item.id,
enabled: item.enabled,
name: trimmed.isNotEmpty ? trimmed : fallback,
);
});
}
void _saveAndPop() {
if (_popped) return;
_popped = true;
_applyValues();
Navigator.pop(context, true);
}

void _showCategoryInfoDialog() {
showDialog(
context: context,
builder: (ctx) => AlertDialog(
title: const Text(
'Как работают категории выплат',
style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
),
content: const SingleChildScrollView(
child: Column(
mainAxisSize: MainAxisSize.min,
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Text(
'Включённые категории появляются как кнопки при добавлении или редактировании выплаты. После выбора категории можно задать её режим:',
style: TextStyle(fontSize: 13.5),
),
SizedBox(height: 10),
Text(
'• Оба пункта выключены:\n'
'Выплата идёт в общую строку «Выплачено» и уменьшает «Остаток», но имеет свою подпись в списке за день и в Excel.',
style: TextStyle(fontSize: 13.5),
),
SizedBox(height: 10),
Text(
'• Выводить отдельной строкой:\n'
'Сумма показывается отдельной строкой под «Выплачено» (с дефисом), при этом учитывается в выплатах и уменьшает «Остаток».',
style: TextStyle(fontSize: 13.5),
),
SizedBox(height: 10),
Text(
'• Не учитывать в балансе:\n'
'Сумма выводится отдельной строкой с пометкой «(отдельно)», не прибавляется к «Выплачено» и не уменьшает «Остаток» (учитывается в «Доп. доход» на вкладке «Данные»).',
style: TextStyle(fontSize: 13.5),
),
SizedBox(height: 10),
Text(
'Параметры запоминаются внутри каждой выплаты — изменение или отключение кнопки позже не повлияет на старые записи.',
style: TextStyle(fontSize: 12.5, color: Colors.grey),
),
],
),
),
actions: [
TextButton(
onPressed: () => Navigator.pop(ctx),
child: const Text('Понятно'),
),
],
),
);
}

void _openClearDatesScreen() async {
_applyValues();
final filterResult = await Navigator.push<ClearFilterResult>(
context,
MaterialPageRoute(
builder: (context) => ClearEntriesScreen(
settings: widget.settings,
dayEntriesCache: widget.dayEntriesCache,
),
),
);

if (filterResult != null && filterResult.dates.isNotEmpty) {
widget.onClearDates(filterResult);
if (mounted) {
ScaffoldMessenger.of(context).showSnackBar(
SnackBar(content: Text('Удалены записи за ${filterResult.dates.length} дн.')),
);
setState(() {});
}
}
}

Widget _oneLineText(String text) {
return Text(
text,
maxLines: 1,
softWrap: false,
overflow: TextOverflow.visible,
style: const TextStyle(fontSize: 13),
);
}

ButtonStyle _compactSegmentStyle() {
return ButtonStyle(
padding: WidgetStateProperty.all(const EdgeInsets.symmetric(horizontal: 6, vertical: 0)),
visualDensity: VisualDensity.compact,
);
}
Widget _buildWeekDayBar(bool isDark) {
final borderColor = isDark ? Colors.grey.shade700 : Colors.grey.shade400;
final selectedBg = Theme.of(context).colorScheme.secondaryContainer;
final selectedFg = Theme.of(context).colorScheme.onSecondaryContainer;

return Container(
height: 40,
decoration: BoxDecoration(
borderRadius: BorderRadius.circular(20),
border: Border.all(color: borderColor),
),
child: ClipRRect(
borderRadius: BorderRadius.circular(19),
child: Row(
children: List.generate(7, (index) {
final dayValue = index + 1;
final isSelected = _firstDayOfWeek == dayValue;

return Expanded(
child: GestureDetector(
behavior: HitTestBehavior.opaque,
onTap: () => setState(() => _firstDayOfWeek = dayValue),
child: Container(
decoration: BoxDecoration(
color: isSelected ? selectedBg : Colors.transparent,
border: index > 0
? Border(left: BorderSide(color: borderColor, width: 0.8))
: null,
),
child: Center(
child: Text(
_shortDays[index],
maxLines: 1,
softWrap: false,
style: TextStyle(
fontSize: 13,
fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
color: isSelected
? selectedFg
: (isDark ? Colors.grey.shade300 : Colors.black87),
),
),
),
),
),
);
}),
),
),
);
}

Widget _buildTemplateEditor({
required bool enabled,
required ValueChanged<bool> onToggle,
required TextEditingController hoursCtrl,
required TextEditingController rateCtrl,
required String sym,
required Color accentColor,
}) {
final borderColor = enabled
? accentColor.withValues(alpha: 0.75)
: accentColor.withValues(alpha: 0.3);

OutlineInputBorder capsuleBorder(Color color, [double width = 1.4]) =>
OutlineInputBorder(
borderRadius: BorderRadius.circular(20),
borderSide: BorderSide(color: color, width: width),
);

return Padding(
padding: const EdgeInsets.only(bottom: 10),
child: Row(
children: [
SizedBox(
width: 42,
height: 34,
child: Transform.scale(
scale: 0.82,
alignment: Alignment.centerLeft,
child: Switch(
value: enabled,
onChanged: onToggle,
materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
),
),
),
const SizedBox(width: 16),
Expanded(
child: SizedBox(
height: 34,
child: TextField(
controller: hoursCtrl,
enabled: enabled,
textAlign: TextAlign.center,
keyboardType: const TextInputType.numberWithOptions(decimal: true),
style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
decoration: InputDecoration(
labelText: 'Часы',
isDense: true,
contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
enabledBorder: capsuleBorder(borderColor),
focusedBorder: capsuleBorder(accentColor, 1.8),
disabledBorder: capsuleBorder(borderColor),
),
),
),
),
const SizedBox(width: 8),
Expanded(
child: SizedBox(
height: 34,
child: TextField(
controller: rateCtrl,
enabled: enabled,
textAlign: TextAlign.center,
keyboardType: const TextInputType.numberWithOptions(decimal: true),
style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
decoration: InputDecoration(
labelText: 'Сумма ($sym)',
isDense: true,
contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
enabledBorder: capsuleBorder(borderColor),
focusedBorder: capsuleBorder(accentColor, 1.8),
disabledBorder: capsuleBorder(borderColor),
),
),
),
),
],
),
);
}
Widget _buildPayoutCategoryRow(int index) {
  final item = _catItems[index];
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final inactiveBorder = isDark ? Colors.grey.shade700 : Colors.grey.shade400;
  final inactiveColor = isDark ? Colors.grey.shade400 : Colors.grey.shade700;

  final hint = index == 0
      ? 'Напр. Наличные'
      : (index == 1 ? 'Напр. Премия' : 'Название категории');

  return Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      children: [
        Flexible(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 215),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              height: 30,
              padding: const EdgeInsets.only(left: 5, right: 10),
              decoration: BoxDecoration(
                color: item.enabled
                    ? Colors.green.withValues(alpha: isDark ? 0.22 : 0.14)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(15),
                border: Border.all(
                  color: item.enabled ? Colors.green : inactiveBorder,
                  width: item.enabled ? 1.4 : 1.0,
                ),
              ),
              child: Row(
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      setState(() {
                        _catItems[index] = (
                        id: item.id,
                        enabled: !item.enabled,
                        ctrl: item.ctrl,
                        );
                      });
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        item.enabled
                            ? Icons.check_circle
                            : Icons.add_circle_outline,
                        size: 16,
                        color: item.enabled ? Colors.green : inactiveColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: TextField(
                      controller: item.ctrl,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: item.enabled
                            ? FontWeight.w600
                            : FontWeight.normal,
                        color: item.enabled
                            ? (isDark
                            ? Colors.green.shade300
                            : Colors.green.shade900)
                            : null,
                      ),
                      decoration: InputDecoration(
                        hintText: hint,
                        hintStyle: TextStyle(
                          fontSize: 12.5,
                          color: inactiveColor.withValues(alpha: 0.7),
                        ),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding:
                        const EdgeInsets.symmetric(vertical: 5),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 4),
        IconButton(
          icon: const Icon(Icons.close, size: 18, color: Colors.grey),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
          onPressed: () {
            setState(() {
              item.ctrl.dispose();
              _catItems.removeAt(index);
            });
          },
        ),
      ],
    ),
  );
}

@override
Widget build(BuildContext context) {
final isDark = Theme.of(context).brightness == Brightness.dark;
final borderColor = isDark ? Colors.grey.shade700 : Colors.grey.shade400;
final sym = _currencyType == 'usd'
? '\$'
: (_currencyType == 'custom' && _customSymbolCtrl.text.trim().isNotEmpty
? _customSymbolCtrl.text.trim()
: '₽');

return PopScope(
canPop: false,
onPopInvokedWithResult: (didPop, result) {
if (didPop) return;
_saveAndPop();
},
child: Scaffold(
appBar: AppBar(
automaticallyImplyLeading: false,
titleSpacing: 0,
title: LayoutBuilder(
builder: (context, constraints) {
return AnimatedBuilder(
animation: _pageController,
builder: (context, _) {
final page = (_pageController.hasClients &&
_pageController.position.hasContentDimensions)
? (_pageController.page ?? 0.0)
: 0.0;
final w = constraints.maxWidth;
final shift = w * 0.45;

return SizedBox(
height: kToolbarHeight,
width: w,
child: Stack(
alignment: Alignment.center,
clipBehavior: Clip.none,
children: [
Transform.translate(
offset: Offset(-page * shift, 0),
child: GestureDetector(
behavior: HitTestBehavior.opaque,
onTap: () => _pageController.animateToPage(
0,
duration: const Duration(milliseconds: 190),
curve: Curves.easeOutCubic,
),
child: Opacity(
opacity: (1.0 - page * 0.65).clamp(0.35, 1.0),
child: const Text(
'Настройки',
style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
),
),
),
),
Transform.translate(
offset: Offset((1.0 - page) * shift, 0),
child: GestureDetector(
behavior: HitTestBehavior.opaque,
onTap: () => _pageController.animateToPage(
1,
duration: const Duration(milliseconds: 190),
curve: Curves.easeOutCubic,
),
child: Opacity(
opacity: (0.35 + page * 0.65).clamp(0.35, 1.0),
child: const Text(
'Данные',
style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
),
),
),
),
],
),
);
},
);
},
),
),
body: PageView(
controller: _pageController,
physics: const _FastSwipePagePhysics(speedMultiplier: 1.35),
allowImplicitScrolling: true,
children: [
ListView(
controller: _settingsScrollController,
padding: const EdgeInsets.all(14),
children: [
_sectionTitle('Тема оформления'),
SegmentedButton<ThemeMode>(
showSelectedIcon: false,
style: _compactSegmentStyle(),
segments: [
ButtonSegment(value: ThemeMode.light, label: _oneLineText('Светлая')),
ButtonSegment(value: ThemeMode.dark, label: _oneLineText('Темная')),
ButtonSegment(value: ThemeMode.system, label: _oneLineText('Системная')),
],
selected: {_themeMode},
onSelectionChanged: (val) => setState(() => _themeMode = val.first),
),
const SizedBox(height: 18),

_sectionTitle('Валюта'),
SegmentedButton<String>(
showSelectedIcon: false,
style: _compactSegmentStyle(),
segments: [
ButtonSegment(value: 'rub', label: _oneLineText('Рубль (₽)')),
ButtonSegment(value: 'usd', label: _oneLineText('Доллар (\$)')),
ButtonSegment(value: 'custom', label: _oneLineText('Своя')),
],
selected: {_currencyType},
onSelectionChanged: (val) => setState(() => _currencyType = val.first),
),
if (_currencyType == 'custom') ...[
const SizedBox(height: 12),
const Row(
children: [
SizedBox(
width: 105,
child: Padding(
padding: EdgeInsets.only(left: 12),
child: Text('Значок', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
),
),
SizedBox(width: 1),
Expanded(
child: Padding(
padding: EdgeInsets.only(left: 14),
child: Text('Наименование', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
),
),
],
),
const SizedBox(height: 6),
Container(
height: 40,
decoration: BoxDecoration(
borderRadius: BorderRadius.circular(20),
border: Border.all(color: borderColor),
),
child: ClipRRect(
borderRadius: BorderRadius.circular(19),
child: Row(
children: [
SizedBox(
width: 105,
child: TextField(
controller: _customSymbolCtrl,
maxLength: 5,
textAlign: TextAlign.center,
style: const TextStyle(fontSize: 14),
onChanged: (_) => setState(() {}),
decoration: const InputDecoration(
counterText: '',
border: InputBorder.none,
isDense: true,
contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
),
),
),
Container(width: 0.8, color: borderColor),
Expanded(
child: TextField(
controller: _customNameCtrl,
style: const TextStyle(fontSize: 14),
decoration: const InputDecoration(
border: InputBorder.none,
isDense: true,
contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
),
),
),
],
),
),
),
],
const SizedBox(height: 18),

_sectionTitle('Первый день недели'),
_buildWeekDayBar(isDark),
const SizedBox(height: 18),

_sectionTitle('Отображение в ячейках календаря'),
RadioListTile<CellDisplayMode>(
dense: true,
contentPadding: EdgeInsets.zero,
title: const Text('Часы и сумма (например: 8/4000)'),
value: CellDisplayMode.hoursAndAmount,
groupValue: _cellDisplayMode,
onChanged: (val) => setState(() => _cellDisplayMode = val!),
),
RadioListTile<CellDisplayMode>(
dense: true,
contentPadding: EdgeInsets.zero,
title: const Text('Только сумма'),
value: CellDisplayMode.amountOnly,
groupValue: _cellDisplayMode,
onChanged: (val) => setState(() => _cellDisplayMode = val!),
),
RadioListTile<CellDisplayMode>(
dense: true,
contentPadding: EdgeInsets.zero,
title: const Text('Только часы'),
value: CellDisplayMode.hoursOnly,
groupValue: _cellDisplayMode,
onChanged: (val) => setState(() => _cellDisplayMode = val!),
),
RadioListTile<CellDisplayMode>(
dense: true,
contentPadding: EdgeInsets.zero,
title: const Text('Только цветные точки смен'),
value: CellDisplayMode.dotsOnly,
groupValue: _cellDisplayMode,
onChanged: (val) => setState(() => _cellDisplayMode = val!),
),
const SizedBox(height: 12),

Container(
key: _advancedBlockKey,
decoration: BoxDecoration(
color: isDark ? const Color(0xFF161B22) : Colors.grey.shade100,
borderRadius: BorderRadius.circular(20),
border: Border.all(
color: isDark ? Colors.grey.shade700 : Colors.grey.shade400,
),
),
child: Column(
crossAxisAlignment: CrossAxisAlignment.stretch,
children: [
InkWell(
borderRadius: BorderRadius.circular(20),
onTap: _toggleAdvancedSection,
child: SizedBox(
height: 40,
child: Padding(
padding: const EdgeInsets.symmetric(horizontal: 16),
child: Row(
mainAxisAlignment: MainAxisAlignment.spaceBetween,
children: [
const Text(
'Расширенные настройки',
style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
),
AnimatedRotation(
turns: _advancedExpanded ? 0.5 : 0.0,
duration: const Duration(milliseconds: 360),
curve: Curves.easeOutCubic,
child: const Icon(Icons.expand_more, size: 22),
),
],
),
),
),
),
SizeTransition(
sizeFactor: _advancedCurve,
axisAlignment: -1.0,
child: Padding(
padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
child: Column(
crossAxisAlignment: CrossAxisAlignment.stretch,
children: [
const Divider(height: 12),
const SizedBox(height: 4),
_sectionTitle('Кнопки коэффициента переработки'),
Row(
children: [
Expanded(
child: SizedBox(
height: 34,
child: TextField(
controller: _mult1Ctrl,
textAlign: TextAlign.center,
keyboardType: const TextInputType.numberWithOptions(decimal: true),
style: const TextStyle(fontSize: 13.5),
decoration: InputDecoration(
labelText: 'Кнопка 1 (напр. 1.5)',
isDense: true,
contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
border: OutlineInputBorder(
borderRadius: BorderRadius.circular(20),
),
),
),
),
),
const SizedBox(width: 10),
Expanded(
child: SizedBox(
height: 34,
child: TextField(
controller: _mult2Ctrl,
textAlign: TextAlign.center,
keyboardType: const TextInputType.numberWithOptions(decimal: true),
style: const TextStyle(fontSize: 13.5),
decoration: InputDecoration(
labelText: 'Кнопка 2 (напр. 2.0)',
isDense: true,
contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
border: OutlineInputBorder(
borderRadius: BorderRadius.circular(20),
),
),
),
),
),
],
),
const SizedBox(height: 18),
_sectionTitle('Быстрые шаблоны'),
_buildTemplateEditor(
enabled: _regEnabled,
onToggle: (v) => setState(() => _regEnabled = v),
hoursCtrl: _regHoursCtrl,
rateCtrl: _regRateCtrl,
sym: sym,
accentColor: Colors.blue,
),
_buildTemplateEditor(
enabled: _ovEnabled,
onToggle: (v) => setState(() => _ovEnabled = v),
hoursCtrl: _ovHoursCtrl,
rateCtrl: _ovRateCtrl,
sym: sym,
accentColor: Colors.orange,
),
const SizedBox(height: 10),
Padding(
padding: const EdgeInsets.only(bottom: 8),
child: Row(
children: [
const Text(
'Категории выплат',
style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
),
const SizedBox(width: 6),
InkWell(
borderRadius: BorderRadius.circular(14),
onTap: _showCategoryInfoDialog,
child: Padding(
padding: const EdgeInsets.all(2),
child: Icon(
Icons.info_outline,
size: 19,
color: isDark ? Colors.grey.shade400 : Colors.grey.shade700,
),
),
),
],
),
),
...List.generate(
_catItems.length,
(i) => _buildPayoutCategoryRow(i),
),
  if (_catItems.length < 8)
    Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Align(
        alignment: Alignment.centerLeft,
        child: GestureDetector(
          onTap: () {
            setState(() {
              final newId =
                  'cat_${DateTime.now().millisecondsSinceEpoch}';
              _catItems.add((
              id: newId,
              enabled: true,
              ctrl: TextEditingController(),
              ));
            });
            WidgetsBinding.instance
                .addPostFrameCallback((_) {
              if (!mounted ||
                  !_settingsScrollController
                      .hasClients) return;
              _settingsScrollController.animateTo(
                _settingsScrollController
                    .position.maxScrollExtent,
                duration: const Duration(
                    milliseconds: 240),
                curve: Curves.easeOutCubic,
              );
            });
          },
          child: Container(
            padding: const EdgeInsets.symmetric(
                horizontal: 11, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.green.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(
                color: Colors.green,
                width: 1.2,
              ),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.add_circle_outline,
                  size: 15,
                  color: Colors.green,
                ),
                SizedBox(width: 5),
                Text(
                  'Добавить категорию',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.green,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
],
),
),
),
],
),
),
  const SizedBox(height: 16),
],
),

  DataTab(
    entries: widget.entries,
    settings: widget.settings,
    onRestoreJson: (rawJson) async {
      await widget.onRestoreJson(rawJson);
      if (mounted) {
        setState(() {
          _syncFromSettings();
        });
      }
    },
    onSelectMonth: (month) async {
      if (widget.onSelectMonth != null) {
        await widget.onSelectMonth!(month);
        if (mounted) setState(() {});
      }
    },
    onOpenClearDates: _openClearDatesScreen,
  ),
],
),
  bottomNavigationBar: SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
      child: FilledButton(
        onPressed: _saveAndPop,
        style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 11)),
        child: const Text('Назад', style: TextStyle(fontSize: 15)),
      ),
    ),
  ),
),
);
}

Widget _sectionTitle(String text) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(text, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
  );
}
}

class _FastSwipePagePhysics extends PageScrollPhysics {
  final double speedMultiplier;

  const _FastSwipePagePhysics({
    super.parent,
    this.speedMultiplier = 1.35,
  });

  @override
  _FastSwipePagePhysics applyTo(ScrollPhysics? ancestor) {
    return _FastSwipePagePhysics(
      parent: buildParent(ancestor),
      speedMultiplier: speedMultiplier,
    );
  }

  @override
  double applyPhysicsToUserOffset(ScrollMetrics position, double offset) {
    return super.applyPhysicsToUserOffset(position, offset * speedMultiplier);
  }

  @override
  SpringDescription get spring => const SpringDescription(
    mass: 0.7,
    stiffness: 260.0,
    damping: 28.0,
  );

  @override
  double get minFlingVelocity => 120.0;
}
class ClearEntriesScreen extends StatefulWidget {
  final AppSettings settings;
  final Map<int, List<WorkEntry>> dayEntriesCache;

  const ClearEntriesScreen({
    super.key,
    required this.settings,
    required this.dayEntriesCache,
  });

  @override
  State<ClearEntriesScreen> createState() => _ClearEntriesScreenState();
}

class _ClearEntriesScreenState extends State<ClearEntriesScreen> {
static const int _initialPage = 1200;
late final PageController _pageController;
late final DateTime _baseMonth;

final Set<DateTime> _selectedDates = {};
bool _clearRegular = true;
bool _clearOvertime = true;
bool _clearPayouts = true;

final List<String> _monthNames = [
'Январь', 'Февраль', 'Март', 'Апрель', 'Май', 'Июнь',
'Июль', 'Август', 'Сентябрь', 'Октябрь', 'Ноябрь', 'Декабрь'
];
final List<String> _shortWeekDays = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];

@override
void initState() {
super.initState();
final now = DateTime.now();
_baseMonth = DateTime(now.year, now.month);
_pageController = PageController(initialPage: _initialPage);
}

@override
void dispose() {
_pageController.dispose();
super.dispose();
}

int _dayKey(DateTime d) => d.year * 10000 + d.month * 100 + d.day;

DateTime _monthFromPage(int page) {
final diff = page - _initialPage;
return DateTime(_baseMonth.year, _baseMonth.month + diff);
}

void _toggleDate(DateTime day) {
setState(() {
if (_selectedDates.contains(day)) {
_selectedDates.remove(day);
} else {
_selectedDates.add(day);
}
});
}

void _confirmClear() {
if (_selectedDates.isEmpty) return;
if (!_clearRegular && !_clearOvertime && !_clearPayouts) {
ScaffoldMessenger.of(context).showSnackBar(
const SnackBar(content: Text('Выберите хотя бы один тип записей для удаления')),
);
return;
}

Navigator.pop(
context,
ClearFilterResult(
dates: Set.of(_selectedDates),
clearRegular: _clearRegular,
clearOvertime: _clearOvertime,
clearPayouts: _clearPayouts,
),
);
}

Widget _buildMonthCalendarPage(DateTime monthDate, bool isDark, int firstDay, List<String> orderedWeekDays) {
  final daysInMonth = DateTime(monthDate.year, monthDate.month + 1, 0).day;
  final firstWeekdayOfMonth = DateTime(monthDate.year, monthDate.month, 1).weekday;
  final leadingEmpty = (firstWeekdayOfMonth - firstDay + 7) % 7;

  return Column(
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              icon: const Icon(Icons.chevron_left),
              onPressed: () => _pageController.previousPage(duration: const Duration(milliseconds: 220), curve: Curves.easeOut),
            ),
            Text(
              '${_monthNames[monthDate.month - 1]} ${monthDate.year}',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            IconButton(
              icon: const Icon(Icons.chevron_right),
              onPressed: () => _pageController.nextPage(duration: const Duration(milliseconds: 220), curve: Curves.easeOut),
            ),
          ],
        ),
      ),
      Row(
        children: orderedWeekDays
            .map((d) => Expanded(
          child: Center(
            child: Text(d, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: isDark ? Colors.grey.shade400 : Colors.grey.shade600)),
          ),
        ))
            .toList(),
      ),
      const SizedBox(height: 6),
      Expanded(
        child: GridView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            childAspectRatio: 0.9,
            crossAxisSpacing: 4,
            mainAxisSpacing: 4,
          ),
          itemCount: leadingEmpty + daysInMonth,
          itemBuilder: (context, index) {
            if (index < leadingEmpty) return const SizedBox.shrink();
            final dayNum = index - leadingEmpty + 1;
            final cellDate = DateTime(monthDate.year, monthDate.month, dayNum);
            final isSelected = _selectedDates.contains(cellDate);
            final dayEntries = (widget.dayEntriesCache[_dayKey(cellDate)] ?? const <WorkEntry>[])
                .where((e) => !e.isDisabled);

            final hasReg = dayEntries.any((e) => e.type == EntryType.regularShift);
            final hasOv = dayEntries.any((e) => e.type == EntryType.overtimeShift);
            final hasPay = dayEntries.any((e) => e.type == EntryType.payout);

            return GestureDetector(
              onTap: () => _toggleDate(cellDate),
              child: Container(
                decoration: BoxDecoration(
                  color: isSelected
                      ? Colors.red.withValues(alpha: 0.25)
                      : (isDark ? const Color(0xFF1E1E1E) : Colors.grey.shade100),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isSelected ? Colors.red : (isDark ? Colors.grey.shade800 : Colors.grey.shade300),
                    width: isSelected ? 2.0 : 0.8,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '$dayNum',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        color: isSelected ? Colors.red : null,
                      ),
                    ),
                    if (hasReg || hasOv || hasPay) ...[
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (hasReg) _dot(Colors.blue),
                          if (hasOv) _dot(Colors.orange),
                          if (hasPay) _dot(Colors.green),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      ),
    ],
  );
}

@override
Widget build(BuildContext context) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final firstDay = widget.settings.firstDayOfWeek;
  final orderedWeekDays = List.generate(7, (i) => _shortWeekDays[(firstDay - 1 + i) % 7]);

  return Scaffold(
    appBar: AppBar(
      title: const Text('Очистка записей', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
      centerTitle: true,
      actions: [
        if (_selectedDates.isNotEmpty)
          TextButton(
            onPressed: () => setState(() => _selectedDates.clear()),
            child: const Text('Сбросить'),
          ),
      ],
    ),
    body: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '1. Выберите типы записей для удаления:',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: isDark ? Colors.grey.shade400 : Colors.grey.shade700),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: FilterChip(
                      label: const Text('Основные', style: TextStyle(fontSize: 12)),
                      selected: _clearRegular,
                      selectedColor: Colors.blue.withValues(alpha: 0.25),
                      showCheckmark: true,
                      onSelected: (v) => setState(() => _clearRegular = v),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: FilterChip(
                      label: const Text('Переработки', style: TextStyle(fontSize: 12)),
                      selected: _clearOvertime,
                      selectedColor: Colors.orange.withValues(alpha: 0.25),
                      showCheckmark: true,
                      onSelected: (v) => setState(() => _clearOvertime = v),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: FilterChip(
                      label: const Text('Выплаты', style: TextStyle(fontSize: 12)),
                      selected: _clearPayouts,
                      selectedColor: Colors.green.withValues(alpha: 0.25),
                      showCheckmark: true,
                      onSelected: (v) => setState(() => _clearPayouts = v),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const Divider(height: 8),
        Expanded(
          child: PageView.builder(
            controller: _pageController,
            allowImplicitScrolling: true,
            itemBuilder: (context, pageIndex) {
              final monthDate = _monthFromPage(pageIndex);
              return _buildMonthCalendarPage(monthDate, isDark, firstDay, orderedWeekDays);
            },
          ),
        ),
      ],
    ),
    bottomNavigationBar: SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
        child: FilledButton.icon(
          onPressed: _selectedDates.isEmpty ? null : _confirmClear,
          style: FilledButton.styleFrom(
            backgroundColor: Colors.red,
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
          icon: const Icon(Icons.delete_forever),
          label: Text(
            _selectedDates.isEmpty
                ? 'Выберите дни в календаре'
                : 'Удалить выбранное за ${_selectedDates.length} дн.',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
          ),
        ),
      ),
    ),
  );
}

Widget _dot(Color color) {
  return Container(
    margin: const EdgeInsets.symmetric(horizontal: 1.5),
    width: 6,
    height: 6,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}
}

