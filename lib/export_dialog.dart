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
late Set<int> _selectedMonths;
ExportHoursMode _hoursMode = ExportHoursMode.combined;
ExportPayMode _payMode = ExportPayMode.combined;
bool _includePayouts = true;
bool _includeTotals = true;

static const List<String> _shortMonths = [
'Янв', 'Фев', 'Мар', 'Апр', 'Май', 'Июн',
'Июл', 'Авг', 'Сен', 'Окт', 'Ноя', 'Дек',
];

@override
void initState() {
super.initState();
_year = widget.initialYear;
final now = DateTime.now();
_selectedMonths = {_year == now.year ? now.month : 1};
}

Future<void> _runExport() async {
  if (_selectedMonths.isEmpty) {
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
    year: _year,
    months: _selectedMonths.toList(),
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

  final fileName = 'tabel_${_year}_${_selectedMonths.length}m.xlsx';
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

@override
Widget build(BuildContext context) {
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
mainAxisAlignment: MainAxisAlignment.spaceBetween,
children: [
const Text(
'Экспорт табеля в Excel',
style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
),
Row(
children: [
IconButton(
icon: const Icon(Icons.chevron_left),
onPressed: () => setState(() => _year--),
),
Text(
'$_year',
style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
),
IconButton(
icon: const Icon(Icons.chevron_right),
onPressed: () => setState(() => _year++),
),
],
),
],
),
const SizedBox(height: 8),
Row(
mainAxisAlignment: MainAxisAlignment.spaceBetween,
children: [
const Text('Месяцы:', style: TextStyle(fontWeight: FontWeight.w600)),
TextButton(
onPressed: () {
setState(() {
if (_selectedMonths.length == 12) {
_selectedMonths = {DateTime.now().month};
} else {
_selectedMonths = {1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12};
}
});
},
child: Text(_selectedMonths.length == 12 ? 'Сбросить' : 'Выбрать все'),
),
],
),
  Wrap(
    spacing: 6,
    runSpacing: 6,
    children: List.generate(12, (index) {
      final m = index + 1;
      final selected = _selectedMonths.contains(m);
      return FilterChip(
        label: Text(_shortMonths[index]),
        selected: selected,
        onSelected: (val) {
          setState(() {
            if (val) {
              _selectedMonths.add(m);
            } else {
              _selectedMonths.remove(m);
            }
          });
        },
      );
    }),
  ),
  const SizedBox(height: 16),
  const Text('Часы под датами:', style: TextStyle(fontWeight: FontWeight.w600)),
  const SizedBox(height: 6),
  SegmentedButton<ExportHoursMode>(
    segments: const [
      ButtonSegment(value: ExportHoursMode.none, label: Text('Нет')),
      ButtonSegment(value: ExportHoursMode.combined, label: Text('Вместе')),
      ButtonSegment(value: ExportHoursMode.split, label: Text('2 строки')),
    ],
    selected: {_hoursMode},
    onSelectionChanged: (v) => setState(() => _hoursMode = v.first),
  ),
  const SizedBox(height: 14),
  const Text('Оплата под датами:', style: TextStyle(fontWeight: FontWeight.w600)),
  const SizedBox(height: 6),
  SegmentedButton<ExportPayMode>(
    segments: const [
      ButtonSegment(value: ExportPayMode.none, label: Text('Нет')),
      ButtonSegment(value: ExportPayMode.combined, label: Text('Вместе')),
      ButtonSegment(value: ExportPayMode.split, label: Text('2 строки')),
    ],
    selected: {_payMode},
    onSelectionChanged: (v) => setState(() => _payMode = v.first),
  ),
  const SizedBox(height: 10),
  SwitchListTile(
    contentPadding: EdgeInsets.zero,
    title: const Text('Выводить строку выплат'),
    value: _includePayouts,
    onChanged: (v) => setState(() => _includePayouts = v),
  ),
  SwitchListTile(
    contentPadding: EdgeInsets.zero,
    title: const Text('Колонка «Итого» справа'),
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
