// ignore: deprecated_member_use
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'models.dart';
import 'settings_screen.dart';
import 'add_entry_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);
  final settings = await StorageService.loadSettings();
  final entries = await StorageService.loadEntries();
  runApp(ShiftTrackerApp(initialSettings: settings, initialEntries: entries));
}

class ShiftTrackerApp extends StatefulWidget {
  final AppSettings initialSettings;
  final List<WorkEntry> initialEntries;

  const ShiftTrackerApp({
    super.key,
    required this.initialSettings,
    required this.initialEntries,
  });

  @override
  State<ShiftTrackerApp> createState() => _ShiftTrackerAppState();
}

class _ShiftTrackerAppState extends State<ShiftTrackerApp> {
  late AppSettings _settings;

  @override
  void initState() {
    super.initState();
    _settings = widget.initialSettings;
  }

  void _onSettingsUpdated() {
    setState(() {});
    StorageService.saveSettings(_settings);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Учет смен',
      debugShowCheckedModeBanner: false,
      themeMode: _settings.themeMode,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.blue,
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: Colors.white,
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.blue,
          brightness: Brightness.dark,
          surface: const Color(0xFF101215),
        ),
        scaffoldBackgroundColor: const Color(0xFF0A0C0E),
        appBarTheme: const AppBarTheme(backgroundColor: Color(0xFF14171C)),
        useMaterial3: true,
      ),
      home: CalendarHomeScreen(
        settings: _settings,
        initialEntries: widget.initialEntries,
        onSettingsChanged: _onSettingsUpdated,
      ),
    );
  }
}

class CalendarHomeScreen extends StatefulWidget {
  final AppSettings settings;
  final List<WorkEntry> initialEntries;
  final VoidCallback onSettingsChanged;
  final DateTime? initialMonth;
  final bool isMonthPreview;

  const CalendarHomeScreen({
    super.key,
    required this.settings,
    required this.initialEntries,
    required this.onSettingsChanged,
    this.initialMonth,
    this.isMonthPreview = false,
  });

  @override
  State<CalendarHomeScreen> createState() => _CalendarHomeScreenState();
}

class _CalendarHomeScreenState extends State<CalendarHomeScreen> {
static const int _initialPage = 1200;
late final PageController _pageController;
late final PageController _verticalPageController;
late final PageController _topRowController;
int _verticalPageIndex = 1;
bool _programmaticVerticalJump = false;
late final DateTime _baseMonth;

final Map<int, DateTime> _selectedDayByMonth = {};
late final ValueNotifier<int> _selectionVersion;
late List<WorkEntry> _entries;

final Map<int, List<WorkEntry>> _dayEntriesCache = {};
final Map<int, List<WorkEntry>> _monthEntriesCache = {};
bool _dayListStartedAtTop = true;
Drag? _verticalDrag;
bool _showExitHint = false;
Timer? _exitHintTimer;

final List<String> _monthNames = [
'Январь', 'Февраль', 'Март', 'Апрель', 'Май', 'Июнь',
'Июль', 'Август', 'Сентябрь', 'Октябрь', 'Ноябрь', 'Декабрь'
];

final List<String> _shortWeekDays = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];

DateTime _selectedDayForMonth(DateTime month) {
final mk = _monthKey(month.year, month.month);
return _selectedDayByMonth.putIfAbsent(
mk,
() => _defaultSelectedDayForMonth(month),
);
}

DateTime get _currentVisibleMonth {
final page = (_pageController.hasClients &&
_pageController.position.hasContentDimensions)
? (_pageController.page?.round() ?? _initialPage)
: _initialPage;
return _monthForPage(page);
}

@override
void initState() {
super.initState();
final start = widget.initialMonth ?? DateTime.now();
_baseMonth = DateTime(start.year, start.month);
_selectionVersion = ValueNotifier(0);
_selectedDayForMonth(_baseMonth);
_pageController = PageController(initialPage: _initialPage);
_verticalPageController = PageController(initialPage: 1);
_topRowController = PageController(initialPage: 0);
_entries = List.of(widget.initialEntries);
_rebuildCache();
}

@override
void dispose() {
_exitHintTimer?.cancel();
_pageController.dispose();
_verticalPageController.dispose();
_topRowController.dispose();
_selectionVersion.dispose();
super.dispose();
}

void _handleSystemBack() {
if (_verticalPageIndex == 0) {
_goToMainHome();
return;
}
if (_showExitHint) {
_exitHintTimer?.cancel();
SystemNavigator.pop();
return;
}
setState(() => _showExitHint = true);
_exitHintTimer?.cancel();
_exitHintTimer = Timer(const Duration(seconds: 3), () {
if (mounted) {
setState(() => _showExitHint = false);
}
});
}

Future<void> _restoreFromJson(String rawJson) async {
final decoded = jsonDecode(rawJson);
if (decoded is! Map<String, dynamic> || decoded['app'] != 'shift_tracker') {
throw Exception('Неверный формат файла резервной копии');
}

if (decoded['settings'] is Map<String, dynamic>) {
final loaded =
AppSettings.fromJson(decoded['settings'] as Map<String, dynamic>);
widget.settings
..themeMode = loaded.themeMode
..currencyType = loaded.currencyType
..customSymbol = loaded.customSymbol
..customName = loaded.customName
..firstDayOfWeek = loaded.firstDayOfWeek
..cellDisplayMode = loaded.cellDisplayMode
..lastRegularHours = loaded.lastRegularHours
..lastRegularRate = loaded.lastRegularRate
..lastOvertimeHours = loaded.lastOvertimeHours
..lastOvertimeRate = loaded.lastOvertimeRate
..lastOvertimeMultiplier = loaded.lastOvertimeMultiplier
..overtimePreset1 = loaded.overtimePreset1
..overtimePreset2 = loaded.overtimePreset2
..regularTpl1 = loaded.regularTpl1
..regularTpl2 = loaded.regularTpl2
..overtimeTpl1 = loaded.overtimeTpl1
..overtimeTpl2 = loaded.overtimeTpl2
..payoutCategories = loaded.payoutCategories
..includeExtraIncomeInStats = loaded.includeExtraIncomeInStats;
widget.onSettingsChanged();
}

final List<WorkEntry> restoredEntries = [];
if (decoded['entries'] is List) {
for (final item in (decoded['entries'] as List)) {
if (item is Map<String, dynamic>) {
restoredEntries.add(WorkEntry.fromJson(item));
}
}
}

setState(() {
_entries
..clear()
..addAll(restoredEntries);
_rebuildCache();
});
await StorageService.saveEntries(_entries);
}

Future<void> _openMonthFromStats(DateTime targetMonth) async {
await Navigator.push(
context,
MaterialPageRoute(
builder: (_) => CalendarHomeScreen(
settings: widget.settings,
initialEntries: _entries,
onSettingsChanged: widget.onSettingsChanged,
initialMonth: targetMonth,
isMonthPreview: true,
),
),
);
final freshEntries = await StorageService.loadEntries();
if (mounted) {
setState(() {
_entries
..clear()
..addAll(freshEntries);
_rebuildCache();
});
}
}

int _dayKey(DateTime d) => d.year * 10000 + d.month * 100 + d.day;
int _monthKey(int year, int month) => year * 100 + month;

void _rebuildCache() {
_dayEntriesCache.clear();
_monthEntriesCache.clear();
for (final e in _entries) {
final dk = _dayKey(e.date);
_dayEntriesCache.putIfAbsent(dk, () => []).add(e);

final mk = _monthKey(e.date.year, e.date.month);
_monthEntriesCache.putIfAbsent(mk, () => []).add(e);
}
for (final list in _dayEntriesCache.values) {
list.sort(compareDayEntries);
}
}

DateTime _monthForPage(int page) {
return DateTime(_baseMonth.year, _baseMonth.month + (page - _initialPage));
}

DateTime _defaultSelectedDayForMonth(DateTime month) {
final now = DateTime.now();
if (month.year == now.year && month.month == now.month) {
return DateTime(now.year, now.month, now.day);
}
final firstDay = DateTime(month.year, month.month, 1);
final diff = (DateTime.monday - firstDay.weekday + 7) % 7;
return DateTime(month.year, month.month, 1 + diff);
}

void _onPageChanged(int page) {
final newMonth = _monthForPage(page);
_selectedDayForMonth(newMonth);
}

void _animateToMonthOffset(int offset) {
if (!_pageController.hasClients) return;
final currentPage = _pageController.page?.round() ?? _initialPage;
_pageController.animateToPage(
currentPage + offset,
duration: const Duration(milliseconds: 240),
curve: Curves.easeOutCubic,
);
}

void _goToTopRow({int tabIndex = 0}) {
_programmaticVerticalJump = true;
if (_topRowController.hasClients) {
_topRowController.jumpToPage(tabIndex);
}
if (_verticalPageController.hasClients) {
_verticalPageController
.animateToPage(
0,
duration: const Duration(milliseconds: 240),
curve: Curves.easeOutCubic,
)
.whenComplete(() => _programmaticVerticalJump = false);
} else {
_programmaticVerticalJump = false;
}
}

void _goToMainHome() {
widget.onSettingsChanged();
setState(() {});
if (_verticalPageController.hasClients) {
_verticalPageController.animateToPage(
1,
duration: const Duration(milliseconds: 240),
curve: Curves.easeOutCubic,
);
}
}

Future<void> _handleClearDates(ClearFilterResult filterResult) async {
final keysToRemove = filterResult.dates.map(_dayKey).toSet();
setState(() {
_entries.removeWhere((e) {
if (!keysToRemove.contains(_dayKey(e.date))) return false;
if (e.type == EntryType.regularShift && filterResult.clearRegular) {
return true;
}
if (e.type == EntryType.overtimeShift && filterResult.clearOvertime) {
return true;
}
if (e.type == EntryType.payout && filterResult.clearPayouts) {
return true;
}
return false;
});
_rebuildCache();
});
await StorageService.saveEntries(_entries);
}

void _openEntryForm({WorkEntry? existingEntry, DateTime? targetDate}) async {
final dateToUse = existingEntry?.date ??
targetDate ??
_selectedDayForMonth(_currentVisibleMonth);

final isDark = Theme.of(context).brightness == Brightness.dark;
final result = await Navigator.push<Map<String, dynamic>>(
  context,
  PageRouteBuilder(
    opaque: false,
    transitionDuration: const Duration(milliseconds: 260),
    reverseTransitionDuration: const Duration(milliseconds: 210),
    pageBuilder: (context, animation, secondaryAnimation) => AddEntryScreen(
      initialDate: dateToUse,
      settings: widget.settings,
      dayEntriesCache: _dayEntriesCache,
      existingEntry: existingEntry,
      underneathChild: _buildMainCalendarScaffold(isDark),
    ),
transitionsBuilder: (context, animation, secondaryAnimation, child) {
final curved = CurvedAnimation(
parent: animation,
curve: Curves.easeOutCubic,
reverseCurve: Curves.easeInCubic,
);
return FadeTransition(
opacity: curved,
child: SlideTransition(
position: Tween<Offset>(
begin: const Offset(0, 0.08),
end: Offset.zero,
).animate(curved),
child: child,
),
);
},
),
);
if (result != null) {
final List<WorkEntry> newEntries = result['entries'];
final String? replacedId = result['replacedId'];
final EntryType? savedType = result['savedType'];
final double? savedHours = result['savedHours'];
final double? savedRate = result['savedRate'];

setState(() {
if (replacedId != null) {
_entries.removeWhere((e) => e.id == replacedId);
}
_entries.addAll(newEntries);
_rebuildCache();

if (savedType == EntryType.regularShift &&
savedHours != null &&
savedRate != null) {
widget.settings.lastRegularHours = savedHours;
widget.settings.lastRegularRate = savedRate;
widget.settings.lastOvertimeRate = savedRate;
widget.onSettingsChanged();
} else if (savedType == EntryType.overtimeShift &&
savedHours != null &&
savedRate != null) {
widget.settings.lastOvertimeHours = savedHours;
widget.settings.lastRegularRate = savedRate;
widget.settings.lastOvertimeRate = savedRate;
widget.onSettingsChanged();
}
});
await StorageService.saveEntries(_entries);
}
}

void _onTrashPressed(WorkEntry item) async {
final idx = _entries.indexWhere((e) => e.id == item.id);
if (idx == -1) return;

setState(() {
if (!item.isDisabled) {
_entries[idx] = item.copyWith(isDisabled: true);
} else {
_entries.removeAt(idx);
}
_rebuildCache();
});
await StorageService.saveEntries(_entries);
}

void _restoreDisabledEntry(WorkEntry item) async {
final idx = _entries.indexWhere((e) => e.id == item.id);
if (idx == -1) return;

setState(() {
_entries[idx] = item.copyWith(isDisabled: false);
_rebuildCache();
});
await StorageService.saveEntries(_entries);
}

Widget _buildMainCalendarScaffold(bool isDark) {
return Scaffold(
appBar: AppBar(
toolbarHeight: 44,
title: const Text(
'Учет смен и дохода',
style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
),
centerTitle: true,
backgroundColor: isDark
? const Color(0xFF14171C)
: Theme.of(context).colorScheme.inversePrimary,
actions: widget.isMonthPreview
? null
: [
IconButton(
icon: const Icon(Icons.settings_outlined),
tooltip: 'Настройки',
onPressed: () => _goToTopRow(tabIndex: 1),
),
],
),

body: Stack(
children: [
Offstage(
offstage: true,
child: TickerMode(
enabled: false,
child: AddEntryScreen(
initialDate: _baseMonth,
settings: widget.settings,
dayEntriesCache: _dayEntriesCache,
),
),
),
PageView.builder(
controller: _pageController,
physics: const FastSwipePagePhysics(speedMultiplier: 1.35),
allowImplicitScrolling: true,
onPageChanged: _onPageChanged,
itemBuilder: (context, pageIndex) {
final month = _monthForPage(pageIndex);
return _buildMonthPage(month, isDark);
},
),
Positioned(
left: 0,
right: 0,
bottom: 12,
child: IgnorePointer(
child: AnimatedOpacity(
opacity: _showExitHint ? 1.0 : 0.0,
duration: const Duration(milliseconds: 200),
child: Center(
child: Container(
padding: const EdgeInsets.symmetric(
horizontal: 16, vertical: 8),
decoration: BoxDecoration(
color: const Color(0xE622262C),
borderRadius: BorderRadius.circular(20),
boxShadow: [
BoxShadow(
color: Colors.black.withValues(alpha: 0.28),
blurRadius: 8,
offset: const Offset(0, 2),
),
],
),
child: const Text(
'Нажмите ещё раз для выхода',
style: TextStyle(
color: Colors.white,
fontSize: 13.5,
fontWeight: FontWeight.w500,
),
),
),
),
),
),
),
],
),
bottomNavigationBar: SafeArea(
child: Padding(
padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
child: FilledButton.icon(
onPressed: () => _openEntryForm(),
style: FilledButton.styleFrom(
backgroundColor: const Color(0xFF3E4752),
foregroundColor: Colors.white,
padding: const EdgeInsets.symmetric(vertical: 11),
),
icon: const Icon(Icons.add, size: 20),
label: const Text('Добавить запись', style: TextStyle(fontSize: 15)),
),
),
),
);
}

@override
Widget build(BuildContext context) {
final isDark = Theme.of(context).brightness == Brightness.dark;

if (widget.isMonthPreview) {
return _buildMainCalendarScaffold(isDark);
}

return PopScope(
canPop: false,
onPopInvokedWithResult: (didPop, result) {
if (didPop) return;
_handleSystemBack();
},
child: PageView(
controller: _verticalPageController,
scrollDirection: Axis.vertical,
physics: const FastSwipePagePhysics(speedMultiplier: 1.35),
allowImplicitScrolling: true,
  onPageChanged: (idx) {
    _verticalPageIndex = idx;
    if (idx == 1) {
      widget.onSettingsChanged();
      setState(() {});
    }
  },
  children: [
    SettingsScreen(
      pageController: _topRowController,
      verticalPageController: _verticalPageController,
      settings: widget.settings,
entries: _entries,
dayEntriesCache: _dayEntriesCache,
onSettingsChanged: () {
widget.onSettingsChanged();
if (mounted) setState(() {});
},
onReturnToHome: _goToMainHome,
onRestoreJson: _restoreFromJson,
onSelectMonth: _openMonthFromStats,
onClearDates: _handleClearDates,
),
_buildMainCalendarScaffold(isDark),
],
),
);
}

String _capitalizeFirst(String s) {
final t = s.trim();
if (t.isEmpty) return t;
return t[0].toUpperCase() + t.substring(1);
}

String _lowercaseFirst(String s) {
final t = s.trim();
if (t.isEmpty) return t;
return t[0].toLowerCase() + t.substring(1);
}

String? _resolvePayoutCategoryName(WorkEntry p) {
final saved = p.payoutCategoryName?.trim();
if (saved != null && saved.isNotEmpty) return saved;
final cfg = widget.settings.getPayoutCategory(p.payoutCategoryId);
final current = cfg?.name.trim();
if (current != null && current.isNotEmpty) return current;
if (p.payoutCategoryId == 'cat1') return 'Наличные';
if (p.payoutCategoryId == 'cat2') return 'Премия';
return null;
}

Widget _buildMonthPage(DateTime month, bool isDark) {
final monthData =
(_monthEntriesCache[_monthKey(month.year, month.month)] ??
const <WorkEntry>[])
.where((e) => !e.isDisabled)
.toList();
final regularShifts =
monthData.where((e) => e.type == EntryType.regularShift).toList();
final overtimeShifts =
monthData.where((e) => e.type == EntryType.overtimeShift).toList();

final payouts = _entries.where((e) {
if (e.isDisabled || e.type != EntryType.payout) return false;
final accY = e.accountingYear ?? e.date.year;
final accM = e.accountingMonth ?? e.date.month;
return accY == month.year && accM == month.month;
}).toList();

final double regularSum = regularShifts.fold(0, (sum, e) => sum + e.amount);
final double regularHours =
regularShifts.fold(0, (sum, e) => sum + e.hours);
final double overtimeSum =
overtimeShifts.fold(0, (sum, e) => sum + e.amount);
final double overtimeHours =
overtimeShifts.fold(0, (sum, e) => sum + e.hours);

final double totalEarned = regularSum + overtimeSum;
final double totalHours = regularHours + overtimeHours;

double totalPaid = 0;
final Map<String, ({String title, bool exclude, double sum})>
separateGroups = {};

for (final p in payouts) {
if (!p.payoutExcludeFromBalance) {
totalPaid += p.amount;
}
if (p.payoutSeparateRow) {
final rawTitle = _resolvePayoutCategoryName(p) ?? 'Категория';
final normTitle = p.payoutExcludeFromBalance
? _capitalizeFirst(rawTitle)
: _lowercaseFirst(rawTitle);
final key = '${normTitle}_${p.payoutExcludeFromBalance}';
final prev = separateGroups[key];
separateGroups[key] = (
title: normTitle,
exclude: p.payoutExcludeFromBalance,
sum: (prev?.sum ?? 0) + p.amount,
);
}
}

final sortedGroups = separateGroups.values.where((g) => g.sum > 0).toList()
..sort((a, b) {
if (a.exclude == b.exclude) return 0;
return a.exclude ? 1 : -1;
});

final double balance = totalEarned - totalPaid;
final bool isFullyPaid = totalEarned > 0 && balance <= 0.001;
final sym = widget.settings.currencySymbol;
final greenColor = isDark ? Colors.green.shade400 : Colors.green.shade700;

final List<Widget> extraCategoryRows = [];
for (final grp in sortedGroups) {
final lineText = grp.exclude
? '${grp.title}: ${formatNumber(grp.sum)} $sym (отдельно)'
: '- ${grp.title}: ${formatNumber(grp.sum)} $sym';
extraCategoryRows.add(
Padding(
padding: const EdgeInsets.only(top: 2),
child: Row(
mainAxisAlignment: MainAxisAlignment.spaceBetween,
children: [
Text(
lineText,
style: TextStyle(
color: greenColor,
fontWeight: grp.exclude ? FontWeight.w600 : FontWeight.w500,
fontSize: grp.exclude ? 13 : 12,
),
),
],
),
),
);
}

return Column(
children: [
Container(
margin: const EdgeInsets.fromLTRB(10, 6, 10, 4),
padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
decoration: BoxDecoration(
color: isDark ? const Color(0xFF161B22) : Colors.blue.shade50,
borderRadius: BorderRadius.circular(10),
border: Border.all(
color: isDark ? Colors.blue.shade900 : Colors.blue.shade200,
),
),
child: Column(
children: [
_statRow(
'Основные (${formatNumber(regularHours)} ч.):',
'${formatNumber(regularSum)} $sym',
isDark ? Colors.blue.shade300 : Colors.blue.shade800,
),
const SizedBox(height: 2),
_statRow(
'Переработки (${formatNumber(overtimeHours)} ч.):',
'${formatNumber(overtimeSum)} $sym',
isDark ? Colors.orange.shade300 : Colors.orange.shade800,
),
const Divider(height: 8),
_statRow(
'Итого заработано (${formatNumber(totalHours)} ч.):',
'${formatNumber(totalEarned)} $sym',
isDark ? Colors.white : Colors.black,
isBold: true,
),
const SizedBox(height: 3),
Row(
mainAxisAlignment: MainAxisAlignment.spaceBetween,
children: [
Text(
'Выплачено: ${formatNumber(totalPaid)} $sym',
style: TextStyle(
color: greenColor,
fontWeight: FontWeight.w600,
fontSize: 13,
),
),
Text(
'Остаток: ${formatNumber(balance)} $sym',
style: TextStyle(
color: isFullyPaid
? greenColor
: (isDark
? Colors.grey.shade400
: Colors.grey.shade700),
fontWeight: FontWeight.w600,
fontSize: 13,
),
),
],
),
...extraCategoryRows,
],
),
),
SizedBox(
height: 36,
child: Padding(
padding: const EdgeInsets.symmetric(horizontal: 8),
child: Row(
mainAxisAlignment: MainAxisAlignment.spaceBetween,
children: [
IconButton(
icon: const Icon(Icons.chevron_left, size: 22),
padding: EdgeInsets.zero,
onPressed: () => _animateToMonthOffset(-1),
),
Text(
'${_monthNames[month.month - 1]} ${month.year}',
style: const TextStyle(
fontSize: 16,
fontWeight: FontWeight.bold,
),
),
IconButton(
icon: const Icon(Icons.chevron_right, size: 22),
padding: EdgeInsets.zero,
onPressed: () => _animateToMonthOffset(1),
),
],
),
),
),
_buildWeekdayHeader(),
const SizedBox(height: 2),
Expanded(
child: ValueListenableBuilder<int>(
valueListenable: _selectionVersion,
builder: (context, _, __) {
final displayDate = _selectedDayForMonth(month);
final selectedDayEntries =
_dayEntriesCache[_dayKey(displayDate)] ?? const <WorkEntry>[];

return Column(
children: [
RepaintBoundary(
child: _buildCalendarGrid(month, displayDate, isDark),
),
const Divider(height: 8),
Padding(
padding:
const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
child: Row(
children: [
Text(
'Записи за ${displayDate.day}.${displayDate.month.toString().padLeft(2, '0')}.${displayDate.year}:',
style: const TextStyle(
fontWeight: FontWeight.bold,
fontSize: 13,
),
),
],
),
),
  Expanded(
    child: selectedDayEntries.isEmpty
        ? const Center(
      child: Text(
        'Нет записей за этот день',
        style:
        TextStyle(color: Colors.grey, fontSize: 13),
      ),
    )
        : NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (widget.isMonthPreview ||
            !_verticalPageController.hasClients) {
          return false;
        }
        if (notification is ScrollStartNotification &&
            notification.metrics.axis == Axis.vertical) {
          _dayListStartedAtTop =
              notification.metrics.pixels <= 0.5;
        } else if (notification
        is OverscrollNotification &&
            notification.metrics.axis == Axis.vertical &&
            _dayListStartedAtTop &&
            notification.overscroll < 0) {
          final details = notification.dragDetails;
          if (details != null) {
            _verticalDrag ??= _verticalPageController
                .position
                .drag(
              DragStartDetails(
                globalPosition:
                details.globalPosition,
                localPosition: details.localPosition,
              ),
                  () => _verticalDrag = null,
            );
            _verticalDrag?.update(details);
          }
          return true;
        } else if (notification
        is ScrollEndNotification &&
            _verticalDrag != null) {
          final drag = _verticalDrag!;
          _verticalDrag = null;
          drag.end(
            notification.dragDetails ??
                DragEndDetails(primaryVelocity: 0),
          );
        }
        return false;
      },
      child: _AnimatedDayEntriesList(
        entries: selectedDayEntries,
        itemBuilder: (entry) =>
            _buildEntryTile(entry, isDark),
      ),
    ),
  ),
],
);
},
),
),
],
);
}

Widget _buildWeekdayHeader() {
final orderedDays = List.generate(7, (i) {
final idx = (widget.settings.firstDayOfWeek - 1 + i) % 7;
return _shortWeekDays[idx];
});

return Padding(
padding: const EdgeInsets.symmetric(horizontal: 8),
child: Row(
children: orderedDays
.map((d) => Expanded(
child: Center(
child: Text(
d,
style: const TextStyle(
fontWeight: FontWeight.bold,
color: Colors.grey,
fontSize: 12,
),
),
),
))
.toList(),
),
);
}

Widget _statRow(String label, String value, Color color,
{bool isBold = false}) {
return Row(
mainAxisAlignment: MainAxisAlignment.spaceBetween,
children: [
Text(
label,
style: TextStyle(
fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
fontSize: 13,
),
),
Text(
value,
style: TextStyle(
color: color,
fontWeight: FontWeight.bold,
fontSize: isBold ? 15 : 13,
),
),
],
);
}

Widget _buildCalendarGrid(
DateTime month,
DateTime selectedDate,
bool isDark,
) {
final daysInMonth = DateUtils.getDaysInMonth(month.year, month.month);
final rawWeekday = DateTime(month.year, month.month, 1).weekday;
final offset = (rawWeekday - widget.settings.firstDayOfWeek + 7) % 7;
final totalCells = daysInMonth + offset;
final rowCount = (totalCells / 7).ceil();
final sym = widget.settings.currencySymbol;
final mode = widget.settings.cellDisplayMode;
final mk = _monthKey(month.year, month.month);

return Padding(
padding: const EdgeInsets.symmetric(horizontal: 6),
child: Column(
children: List.generate(rowCount, (rowIndex) {
return Row(
children: List.generate(7, (colIndex) {
final index = rowIndex * 7 + colIndex;
if (index < offset || index >= totalCells) {
return const Expanded(child: SizedBox(height: 46));
}

final dayNumber = index - offset + 1;
final cellDate = DateTime(month.year, month.month, dayNumber);
final dayEntries =
(_dayEntriesCache[_dayKey(cellDate)] ?? const <WorkEntry>[])
.where((e) => !e.isDisabled);

final List<Color> dotColors = [];
double dayIncome = 0;
double dayHours = 0;

for (final e in dayEntries) {
if (e.type == EntryType.regularShift) {
dotColors.add(Colors.blue);
dayIncome += e.amount;
dayHours += e.hours;
} else if (e.type == EntryType.overtimeShift) {
dotColors.add(Colors.orange);
dayIncome += e.amount;
dayHours += e.hours;
} else if (e.type == EntryType.payout) {
dotColors.add(Colors.green);
}
}

String cellSubText = '';
if (dayIncome > 0 || dayHours > 0) {
switch (mode) {
case CellDisplayMode.hoursAndAmount:
cellSubText =
'${formatNumber(dayHours)}/${formatNumber(dayIncome)}$sym';
break;
case CellDisplayMode.amountOnly:
cellSubText = '${formatNumber(dayIncome)}$sym';
break;
case CellDisplayMode.hoursOnly:
cellSubText = '${formatNumber(dayHours)}ч';
break;
case CellDisplayMode.dotsOnly:
cellSubText = '';
break;
}
}

final isSelected = cellDate.day == selectedDate.day;

return Expanded(
child: _FastDayCell(
dayNumber: dayNumber,
subText: cellSubText,
dotColors: dotColors,
isSelected: isSelected,
isDark: isDark,
onTapCell: () {
if (!isSelected) {
_selectedDayByMonth[mk] = cellDate;
_selectionVersion.value++;
} else {
_openEntryForm(targetDate: cellDate);
}
},
),
);
}),
);
}),
),
);
}

Widget _buildEntryTile(WorkEntry item, bool isDark) {
  String title;
  Color activeColor;
  String subtitle;
  final sym = widget.settings.currencySymbol;
  final disabled = item.isDisabled;

  switch (item.type) {
    case EntryType.regularShift:
      title = 'Основная смена';
      activeColor = Colors.blue;
      subtitle =
      '${formatNumber(item.hours)} ч. × ${formatNumber(item.rate)} $sym/ч';
      break;
    case EntryType.overtimeShift:
      title = 'Переработка';
      activeColor = Colors.orange;
      subtitle =
      '${formatNumber(item.hours)} ч. × ${formatNumber(item.rate)} $sym/ч';
      break;
    case EntryType.payout:
      final catName = _resolvePayoutCategoryName(item);
      title = catName != null
          ? 'Выплата (${_capitalizeFirst(catName)})'
          : 'Выплата зарплаты';
      activeColor = Colors.green;
      final accM = item.accountingMonth ?? item.date.month;
      final accY = item.accountingYear ?? item.date.year;
      final accLabel = 'за ${_monthNames[accM - 1].toLowerCase()} $accY';
      subtitle = item.note.isNotEmpty
          ? '${item.note} ($accLabel)'
          : 'Учет $accLabel';
      break;
  }

  final mutedGrey = isDark ? Colors.grey.shade600 : Colors.grey.shade500;
  final badgeColor = disabled ? mutedGrey : activeColor;
  final titleColor = disabled
      ? mutedGrey
      : (isDark ? Colors.white : Colors.black);
  final subtitleColor = disabled
      ? mutedGrey
      : (isDark ? Colors.grey.shade400 : Colors.grey.shade700);
  final amountColor = disabled ? mutedGrey : activeColor;

  return InkWell(
    onTap: disabled
        ? () => _restoreDisabledEntry(item)
        : () => _openEntryForm(existingEntry: item),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
      child: Row(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 280),
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: badgeColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 280),
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: titleColor,
                  ),
                  child: Text(title),
                ),
                AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 280),
                  style: TextStyle(
                    fontSize: 11,
                    color: subtitleColor,
                  ),
                  child: Text(
                    subtitle +
                        (item.note.isNotEmpty &&
                            item.type != EntryType.payout
                            ? ' (${item.note})'
                            : ''),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 280),
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 14,
              color: amountColor,
            ),
            child: Text('${formatNumber(item.amount)} $sym'),
          ),
          IconButton(
            icon: Icon(
              Icons.delete_outline,
              color: disabled ? Colors.red.shade400 : Colors.red,
              size: 19,
            ),
            padding: const EdgeInsets.only(left: 6),
            constraints: const BoxConstraints(),
            onPressed: () => _onTrashPressed(item),
          ),
        ],
      ),
    ),
  );
}
}

class _AnimatedDayEntriesList extends StatefulWidget {
  final List<WorkEntry> entries;
  final Widget Function(WorkEntry entry) itemBuilder;

  const _AnimatedDayEntriesList({
    required this.entries,
    required this.itemBuilder,
  });

  @override
  State<_AnimatedDayEntriesList> createState() =>
      _AnimatedDayEntriesListState();
}

class _AnimatedDayEntriesListState extends State<_AnimatedDayEntriesList> {
  static const double _itemHeight = 42.0;
  Map<String, int> _prevIndexById = {};

  @override
  void initState() {
    super.initState();
    _prevIndexById = {
      for (int i = 0; i < widget.entries.length; i++) widget.entries[i].id: i,
    };
  }

  @override
  void didUpdateWidget(covariant _AnimatedDayEntriesList oldWidget) {
    super.didUpdateWidget(oldWidget);
    _prevIndexById = {
      for (int i = 0; i < oldWidget.entries.length; i++)
        oldWidget.entries[i].id: i,
    };
  }

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: EdgeInsets.zero,
      physics: widget.entries.length <= 3
          ? const NeverScrollableScrollPhysics()
          : const ClampingScrollPhysics(),
      itemCount: widget.entries.length,
      itemBuilder: (context, index) {
        final item = widget.entries[index];
        final prevIndex = _prevIndexById[item.id] ?? index;
        final deltaY = (prevIndex - index) * _itemHeight;

        return TweenAnimationBuilder<double>(
          key: ValueKey('${item.id}_$index'),
          tween: Tween<double>(begin: deltaY, end: 0.0),
          duration: const Duration(milliseconds: 360),
          curve: Curves.easeOutCubic,
          builder: (context, offsetY, child) {
            return Transform.translate(
              offset: Offset(0, offsetY),
              child: child,
            );
          },
          child: widget.itemBuilder(item),
        );
      },
    );
  }
}

class _FastDayCell extends StatelessWidget {
  final int dayNumber;
  final String subText;
  final List<Color> dotColors;
  final bool isSelected;
  final bool isDark;
  final VoidCallback onTapCell;

  const _FastDayCell({
    required this.dayNumber,
    required this.subText,
    required this.dotColors,
    required this.isSelected,
    required this.isDark,
    required this.onTapCell,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = isSelected
        ? (isDark ? Colors.blue.withValues(alpha: 0.25) : Colors.blue.shade100)
        : (isDark ? const Color(0xFF1A1E24) : Colors.grey.shade100);

    final borderColor = isSelected
        ? Colors.blue
        : (isDark ? Colors.grey.shade800 : Colors.grey.shade300);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTapCell,
      child: Container(
        height: 46,
        margin: const EdgeInsets.all(1.5),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(7),
          border: Border.all(
            color: borderColor,
            width: isSelected ? 1.8 : 0.8,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '$dayNumber',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 12,
                color: isDark ? Colors.white : Colors.black87,
              ),
            ),
            if (subText.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 1),
                child: Text(
                  subText,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.clip,
                  style: TextStyle(
                    fontSize: 8.5,
                    color: isDark ? Colors.grey.shade300 : Colors.black87,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            if (dotColors.isNotEmpty) ...[
              const SizedBox(height: 1.5),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: dotColors.take(6).map((c) {
                  return Container(
                    margin: const EdgeInsets.symmetric(horizontal: 0.8),
                    width: 4.5,
                    height: 4.5,
                    decoration: BoxDecoration(color: c, shape: BoxShape.circle),
                  );
                }).toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }
}