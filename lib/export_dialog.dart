import 'package:flutter/material.dart';
import 'models.dart';
import 'export_service.dart';

class ExcelExportSheet extends StatefulWidget {
  final int initialYear;
  final List<WorkEntry> entries;
  final AppSettings settings;

  const ExcelExportSheet({
    super.key,
    required this.initialYear,
    required this.entries,
    required this.settings,
  });

  @override
  State<ExcelExportSheet> createState() => _ExcelExportSheetState();
}

class _ExcelExportSheetState extends State<ExcelExportSheet> {
  late int _year;
  final Map<int, Set<int>> _selectedByYear = {};
  ExportHoursMode _hoursMode = ExportHoursMode.combined;
  ExportPayMode _payMode = ExportPayMode.combined;
  bool _includePayouts = true;
  bool _includeTotals = true;

  static const List<String> _shortMonths = [
    'Янв', 'Фев', 'Мар', 'Апр', 'Май', 'Июн',
    'Июл', 'Авг', 'Сен', 'Окт', 'Ноя', 'Дек',
  ];

  Set<int> _monthsForYear(int year) {
    return _selectedByYear.putIfAbsent(year, () {
      final now = DateTime.now();
      return year == now.year ? {now.month} : <int>{};
    });
  }

  Set<int> get _currentYearMonths => _monthsForYear(_year);

  int get _totalSelectedCount =>
      _selectedByYear.values.fold(0, (sum, set) => sum + set.length);

  @override
  void initState() {
    super.initState();
    _year = widget.initialYear;
    _monthsForYear(_year);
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
    padding: WidgetStateProperty.all(
      const EdgeInsets.symmetric(horizontal: 6, vertical: 0),
    ),
    visualDensity: VisualDensity.compact,
  );
}

Widget _compactSwitchRow({
  required String title,
  required bool value,
  required ValueChanged<bool> onChanged,
}) {
  return InkWell(
    borderRadius: BorderRadius.circular(12),
    onTap: () => onChanged(!value),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: 14.5),
            ),
          ),
          SizedBox(
            width: 44,
            height: 30,
            child: Transform.scale(
              scale: 0.82,
              alignment: Alignment.centerRight,
              child: Switch(
                value: value,
                onChanged: onChanged,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

  Future<void> _runExport() async {
    final activeYears = _selectedByYear.entries
        .where((e) => e.value.isNotEmpty)
        .toList()
      ..sort((a, b) => a.key.compareTo(b.key));

    if (activeYears.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Выберите хотя бы один месяц')),
      );
      return;
    }
    if (_hoursMode == ExportHoursMode.none &&
        _payMode == ExportPayMode.none &&
        !_includePayouts) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Включите хотя бы одну строку данных')),
      );
      return;
    }

    final config = ExcelExportConfig(
      monthsByYear: {
        for (final entry in activeYears) entry.key: entry.value.toList(),
      },
      hoursMode: _hoursMode,
      payMode: _payMode,
      includePayouts: _includePayouts,
      includeTotalsColumn: _includeTotals,
    );

    final xlsxEntries = ExportService.generateXlsxFiles(
      entries: widget.entries,
      settings: widget.settings,
      config: config,
    );

    final totalMonths = _totalSelectedCount;
    final fileName = activeYears.length == 1
        ? 'tabel_${activeYears.first.key}_${totalMonths}m.xlsx'
        : 'tabel_${activeYears.first.key}-${activeYears.last.key}_${totalMonths}m.xlsx';

    try {
      await ExportService.shareZipFile(
        fileName: fileName,
        entries: xlsxEntries,
        mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Ошибка экспорта: $e')),
        );
      }
    }
  }

  Widget _buildMonthChip(int monthIndex, bool isDark) {
    final m = monthIndex + 1;
    final selected = _currentYearMonths.contains(m);
    final cs = Theme.of(context).colorScheme;
    final inactiveBorder = isDark ? Colors.grey.shade700 : Colors.grey.shade400;

    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            if (selected) {
              _currentYearMonths.remove(m);
            } else {
              _currentYearMonths.add(m);
            }
          });
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: 32,
          decoration: BoxDecoration(
            color: selected
                ? cs.primary.withValues(alpha: isDark ? 0.28 : 0.16)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? cs.primary : inactiveBorder,
              width: selected ? 1.5 : 1.0,
            ),
          ),
          child: Center(
            child: Text(
              _shortMonths[monthIndex],
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                color: selected
                    ? (isDark ? Colors.white : cs.primary)
                    : (isDark ? Colors.grey.shade300 : Colors.black87),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currentMonths = _currentYearMonths;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          16,
          16 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Экспорт табеля в Excel',
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(fontSize: 17.5, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    icon: const Icon(Icons.chevron_left, size: 20),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 28, minHeight: 30),
                    onPressed: () => setState(() {
                      _year--;
                      _monthsForYear(_year);
                    }),
                  ),
                  Text(
                    '$_year',
                    style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600),
                  ),
                  IconButton(
                    icon: const Icon(Icons.chevron_right, size: 20),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 28, minHeight: 30),
                    onPressed: () => setState(() {
                      _year++;
                      _monthsForYear(_year);
                    }),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _totalSelectedCount > currentMonths.length
                        ? 'Месяцы за $_year г. (всего: $_totalSelectedCount):'
                        : 'Месяцы за $_year г.:',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () {
                      setState(() {
                        if (currentMonths.length == 12) {
                          currentMonths.clear();
                        } else {
                          currentMonths.addAll([1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]);
                        }
                      });
                    },
                    child: Text(currentMonths.length == 12 ? 'Сбросить' : 'Выбрать все'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  _buildMonthChip(0, isDark),
                  const SizedBox(width: 6),
                  _buildMonthChip(1, isDark),
                  const SizedBox(width: 6),
                  _buildMonthChip(2, isDark),
                  const SizedBox(width: 6),
                  _buildMonthChip(3, isDark),
                  const SizedBox(width: 6),
                  _buildMonthChip(4, isDark),
                  const SizedBox(width: 6),
                  _buildMonthChip(5, isDark),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  _buildMonthChip(6, isDark),
                  const SizedBox(width: 6),
                  _buildMonthChip(7, isDark),
                  const SizedBox(width: 6),
                  _buildMonthChip(8, isDark),
                  const SizedBox(width: 6),
                  _buildMonthChip(9, isDark),
                  const SizedBox(width: 6),
                  _buildMonthChip(10, isDark),
                  const SizedBox(width: 6),
                  _buildMonthChip(11, isDark),
                ],
              ),
  const SizedBox(height: 16),
  const Text('Часы под датами:', style: TextStyle(fontWeight: FontWeight.w600)),
  const SizedBox(height: 6),
  SegmentedButton<ExportHoursMode>(
    showSelectedIcon: false,
    style: _compactSegmentStyle(),
    segments: [
      ButtonSegment(value: ExportHoursMode.none, label: _oneLineText('Нет')),
      ButtonSegment(value: ExportHoursMode.combined, label: _oneLineText('Вместе')),
      ButtonSegment(value: ExportHoursMode.split, label: _oneLineText('2 строки')),
    ],
    selected: {_hoursMode},
    onSelectionChanged: (v) => setState(() => _hoursMode = v.first),
  ),
  const SizedBox(height: 14),
  const Text('Оплата под датами:', style: TextStyle(fontWeight: FontWeight.w600)),
  const SizedBox(height: 6),
  SegmentedButton<ExportPayMode>(
    showSelectedIcon: false,
    style: _compactSegmentStyle(),
    segments: [
      ButtonSegment(value: ExportPayMode.none, label: _oneLineText('Нет')),
      ButtonSegment(value: ExportPayMode.combined, label: _oneLineText('Вместе')),
      ButtonSegment(value: ExportPayMode.split, label: _oneLineText('2 строки')),
    ],
    selected: {_payMode},
    onSelectionChanged: (v) => setState(() => _payMode = v.first),
  ),
  const SizedBox(height: 12),
  _compactSwitchRow(
    title: 'Выводить строку выплат',
    value: _includePayouts,
    onChanged: (v) => setState(() => _includePayouts = v),
  ),
  _compactSwitchRow(
    title: 'Колонка «Итого» справа',
    value: _includeTotals,
    onChanged: (v) => setState(() => _includeTotals = v),
  ),
  const SizedBox(height: 12),
  FilledButton.icon(
    style: FilledButton.styleFrom(
      padding: const EdgeInsets.symmetric(vertical: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
    ),
    onPressed: _runExport,
    icon: const Icon(Icons.table_view_rounded),
    label: const Text(
      'Сформировать и отправить Excel',
      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
    ),
  ),
],
),
),
),
);
}
}

class BackupDialog {
  static Future<void> show(
      BuildContext context, {
        required List<WorkEntry> entries,
        required AppSettings settings,
        required Future<void> Function(String rawJson) onRestoreJson,
      }) async {
    await showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Резервная копия данных',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Text(
                  'Сохраните все смены, выплаты, шаблоны и настройки в файл JSON или восстановите их.',
                  style: TextStyle(
                    fontSize: 13,
                    color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  icon: const Icon(Icons.upload_file_rounded),
                  label: const Text('Сохранить / Отправить копию'),
                  onPressed: () async {
                    final jsonStr = ExportService.createBackupJson(
                      entries: entries,
                      settings: settings,
                    );
                    final now = DateTime.now();
                    final fileName =
                        'backup_shifts_${now.year}_${now.month.toString().padLeft(2, '0')}_${now.day.toString().padLeft(2, '0')}.json';
                    try {
                      await ExportService.shareTextFile(
                        fileName: fileName,
                        content: jsonStr,
                        mimeType: 'application/json',
                      );
                      if (ctx.mounted) Navigator.pop(ctx);
                    } catch (e) {
                      if (ctx.mounted) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          SnackBar(content: Text('Ошибка сохранения: $e')),
                        );
                      }
                    }
                  },
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  icon: const Icon(Icons.download_rounded),
                  label: const Text('Восстановить из файла (.json)'),
                  onPressed: () async {
                    try {
                      final content = await ExportService.pickTextFile();
                      if (content != null && content.trim().isNotEmpty) {
                        await onRestoreJson(content);
                        if (ctx.mounted) {
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Данные успешно восстановлены')),
                          );
                        }
                      }
                    } catch (e) {
                      if (ctx.mounted) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          SnackBar(content: Text('Ошибка восстановления: $e')),
                        );
                      }
                    }
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
