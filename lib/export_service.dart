import 'dart:convert';
import 'package:flutter/services.dart';
import 'models.dart';

enum ExportHoursMode { none, combined, split }
enum ExportPayMode { none, combined, split }

class ExcelExportConfig {
  final Map<int, List<int>> monthsByYear;
  final ExportHoursMode hoursMode;
  final ExportPayMode payMode;
  final bool includePayouts;
  final bool includeTotalsColumn;

  const ExcelExportConfig({
    required this.monthsByYear,
    this.hoursMode = ExportHoursMode.combined,
    this.payMode = ExportPayMode.combined,
    this.includePayouts = true,
    this.includeTotalsColumn = true,
  });
}

class _XlsxComment {
  final String cellRef;
  final int rowIndex; // 0-based
  final int colIndex; // 0-based
  final String text;

  _XlsxComment({
    required this.cellRef,
    required this.rowIndex,
    required this.colIndex,
    required this.text,
  });
}

class ExportService {
static const MethodChannel _channel = MethodChannel('shift_tracker/files');
static const String _ooxmlHost = 'http://schemas.' 'openxmlformats.org';

static const List<String> _monthNames = [
'Январь', 'Февраль', 'Март', 'Апрель', 'Май', 'Июнь',
'Июль', 'Август', 'Сентябрь', 'Октябрь', 'Ноябрь', 'Декабрь',
];

static String _fmtNum(double v) {
if (v == 0) return '';
return v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2);
}

static String _fmtDate(DateTime d) {
final dd = d.day.toString().padLeft(2, '0');
final mm = d.month.toString().padLeft(2, '0');
return '$dd.$mm.${d.year}';
}

static String _escXml(String text) {
return text
.replaceAll('&', '&amp;')
.replaceAll('<', '&lt;')
.replaceAll('>', '&gt;')
.replaceAll('"', '&quot;')
.replaceAll("'", '&apos;');
}

static String _colLetters(int colIndex1Based) {
int n = colIndex1Based;
final sb = StringBuffer();
while (n > 0) {
final rem = (n - 1) % 26;
sb.writeCharCode(65 + rem);
n = (n - 1) ~/ 26;
}
return sb.toString().split('').reversed.join();
}

static String _cellRef(int col1Based, int row1Based) {
return '${_colLetters(col1Based)}$row1Based';
}

static String _inlineStrCell(String ref, String text, int styleIndex) {
return '<c r="$ref" s="$styleIndex" t="inlineStr"><is><t>${_escXml(text)}</t></is></c>';
}

static String _numCell(String ref, double? value, int styleIndex) {
if (value == null || value == 0) {
return '<c r="$ref" s="$styleIndex"/>';
}
final numStr = value == value.roundToDouble()
? value.toInt().toString()
: value.toStringAsFixed(2);
return '<c r="$ref" s="$styleIndex" t="n"><v>$numStr</v></c>';
}

static Map<String, String> generateXlsxFiles({
required List<WorkEntry> entries,
required AppSettings settings,
required ExcelExportConfig config,
}) {
final List<String> mergeCells = [];
final List<_XlsxComment> comments = [];
final sheetSb = StringBuffer();

const nsMain = '$_ooxmlHost/spreadsheetml/2006/main';
const nsRel = '$_ooxmlHost/officeDocument/2006/relationships';

sheetSb.writeln('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>');
sheetSb.writeln('<worksheet xmlns="$nsMain" xmlns:r="$nsRel">');
sheetSb.writeln('<sheetViews><sheetView showGridLines="1" workbookViewId="0"/></sheetViews>');
sheetSb.writeln('<sheetFormatPr baseColWidth="7" defaultColWidth="7.5" defaultRowHeight="19" customHeight="1"/>');

final List<({int year, int month})> periods = [];
final sortedYears = config.monthsByYear.keys.toList()..sort();
for (final y in sortedYears) {
  final ms = [...(config.monthsByYear[y] ?? const <int>[])]..sort();
  for (final m in ms) {
    periods.add((year: y, month: m));
  }
}

final int maxDays = periods
    .map((p) => DateTime(p.year, p.month + 1, 0).day)
    .reduce((a, b) => a > b ? a : b);

sheetSb.writeln('<cols>');
sheetSb.writeln('<col min="1" max="1" width="24" customWidth="1"/>');
for (int c = 2; c <= maxDays + 1; c++) {
  sheetSb.writeln('<col min="$c" max="$c" width="7.5" customWidth="1"/>');
}
if (config.includeTotalsColumn) {
  final totalColIdx = maxDays + 2;
  sheetSb.writeln('<col min="$totalColIdx" max="$totalColIdx" width="12" customWidth="1"/>');
}
sheetSb.writeln('</cols>');
sheetSb.writeln('<sheetData>');

int currentRow = 1;

for (int mIdx = 0; mIdx < periods.length; mIdx++) {
  final year = periods[mIdx].year;
  final month = periods[mIdx].month;
  final isLastMonth = mIdx == periods.length - 1;
  final daysInMonth = DateTime(year, month + 1, 0).day;
  final totalCols = 1 + maxDays + (config.includeTotalsColumn ? 1 : 0);

  final isWeekendDay = List<bool>.generate(daysInMonth + 1, (d) {
    if (d == 0) return false;
    final wd = DateTime(year, month, d).weekday;
    return wd == DateTime.saturday || wd == DateTime.sunday;
  });

  sheetSb.writeln('<row r="$currentRow" ht="24" customHeight="1">');
  sheetSb.writeln(_inlineStrCell(_cellRef(1, currentRow), '${_monthNames[month - 1]} $year', 1));
for (int c = 2; c <= totalCols; c++) {
sheetSb.writeln('<c r="${_cellRef(c, currentRow)}" s="1"/>');
}
sheetSb.writeln('</row>');
mergeCells.add('${_cellRef(1, currentRow)}:${_cellRef(totalCols, currentRow)}');
currentRow++;

sheetSb.writeln('<row r="$currentRow" ht="20" customHeight="1">');
sheetSb.writeln(_inlineStrCell(_cellRef(1, currentRow), 'Показатель / Число', 2));
for (int d = 1; d <= maxDays; d++) {
if (d <= daysInMonth) {
final styleIdx = isWeekendDay[d] ? 3 : 2;
sheetSb.writeln('<c r="${_cellRef(d + 1, currentRow)}" s="$styleIdx" t="n"><v>$d</v></c>');
} else {
sheetSb.writeln('<c r="${_cellRef(d + 1, currentRow)}" s="8"/>');
}
}
if (config.includeTotalsColumn) {
sheetSb.writeln(_inlineStrCell(_cellRef(maxDays + 2, currentRow), 'Итого', 2));
}
sheetSb.writeln('</row>');
currentRow++;

final regHours = List<double>.filled(daysInMonth + 1, 0);
final otHours = List<double>.filled(daysInMonth + 1, 0);
final regPay = List<double>.filled(daysInMonth + 1, 0);
final otPay = List<double>.filled(daysInMonth + 1, 0);

final payouts = List<double>.filled(daysInMonth + 1, 0);
final dayNoteLines = List.generate(daysInMonth + 1, (_) => <String>[]);
final List<WorkEntry> shiftedPayouts = [];

final Map<String, ({String title, bool exclude, List<double> values, List<List<String>> notes, List<WorkEntry> shifted})> sepGroups = {};

String? resolveCatLabel(WorkEntry p) {
final saved = p.payoutCategoryName?.trim();
if (saved != null && saved.isNotEmpty) return saved;
final cfg = settings.getPayoutCategory(p.payoutCategoryId);
final current = cfg?.name.trim();
if (current != null && current.isNotEmpty) return current;
if (p.payoutCategoryId == 'cat1') return 'Наличные';
if (p.payoutCategoryId == 'cat2') return 'Премия';
return null;
}

String formatPayoutComment(WorkEntry p, {bool includeCategoryName = true}) {
final catName = includeCategoryName ? resolveCatLabel(p) : null;
final parts = <String>[
if (catName != null) catName,
if (p.note.isNotEmpty) p.note,
];
final suffix = parts.isNotEmpty ? ' — ${parts.join(', ')}' : '';
return '${_fmtNum(p.amount)}$suffix';
}

String formatShiftedComment(WorkEntry p, {bool includeCategoryName = true}) {
final catName = includeCategoryName ? resolveCatLabel(p) : null;
final parts = <String>[
if (catName != null) catName,
if (p.note.isNotEmpty) p.note,
];
final notePart = parts.isNotEmpty ? ' (${parts.join(', ')})' : '';
return 'Выплачено ${_fmtDate(p.date)}: ${_fmtNum(p.amount)} ${settings.currencySymbol}$notePart';
}

  for (final e in entries) {
    if (e.isDisabled) continue;
    if (e.type == EntryType.payout) {
      final targetYear = e.accountingYear ?? e.date.year;
      final targetMonth = e.accountingMonth ?? e.date.month;
      if (targetYear == year && targetMonth == month) {
        final countsToMain = !e.payoutExcludeFromBalance;
        final isSep = e.payoutSeparateRow;
        String? sepKey;
        if (isSep) {
          final title = resolveCatLabel(e) ?? 'Категория';
          sepKey = '${title}_${e.payoutExcludeFromBalance}';
          sepGroups.putIfAbsent(
            sepKey,
                () => (
            title: title,
            exclude: e.payoutExcludeFromBalance,
            values: List<double>.filled(daysInMonth + 1, 0),
            notes: List.generate(daysInMonth + 1, (_) => <String>[]),
            shifted: <WorkEntry>[],
            ),
          );
        }

        if (e.date.year == year && e.date.month == month) {
          final d = e.date.day;
          if (countsToMain) {
            payouts[d] += e.amount;
            final cmt = formatPayoutComment(e);
            if (cmt != _fmtNum(e.amount)) {
              dayNoteLines[d].add(cmt);
            }
          }
          if (sepKey != null) {
            final grp = sepGroups[sepKey]!;
            grp.values[d] += e.amount;
            if (e.note.isNotEmpty) {
              grp.notes[d].add(formatPayoutComment(e, includeCategoryName: false));
            }
          }
        } else {
          if (countsToMain) shiftedPayouts.add(e);
          if (sepKey != null) sepGroups[sepKey]!.shifted.add(e);
        }
      }
    } else if (e.date.year == year && e.date.month == month) {
      final d = e.date.day;
      if (e.type == EntryType.regularShift) {
        regHours[d] += e.hours;
        regPay[d] += e.amount;
      } else if (e.type == EntryType.overtimeShift) {
        otHours[d] += e.hours;
        otPay[d] += e.amount;
      }
    }
  }

void applyShifted(
List<WorkEntry> shiftedList,
List<double> targetValues,
List<List<String>> targetComments, {
required bool includeCategoryName,
}) {
if (shiftedList.isEmpty) return;
shiftedList.sort((a, b) => b.date.compareTo(a.date));
for (int i = 0; i < shiftedList.length; i++) {
final p = shiftedList[i];
final targetDay = (daysInMonth - i).clamp(1, daysInMonth);
targetValues[targetDay] += p.amount;
targetComments[targetDay].add(
formatShiftedComment(p, includeCategoryName: includeCategoryName),
);
}
}

applyShifted(shiftedPayouts, payouts, dayNoteLines, includeCategoryName: true);
for (final grp in sepGroups.values) {
applyShifted(grp.shifted, grp.values, grp.notes, includeCategoryName: false);
}

void writeMetricRow(
String label,
List<double> values, {
List<List<String>>? cellComments,
}) {
sheetSb.writeln('<row r="$currentRow" ht="19" customHeight="1">');
sheetSb.writeln(_inlineStrCell(_cellRef(1, currentRow), label, 4));
double sum = 0;
for (int d = 1; d <= maxDays; d++) {
final col = d + 1;
final ref = _cellRef(col, currentRow);
if (d <= daysInMonth) {
sum += values[d];
final styleIdx = isWeekendDay[d] ? 5 : 8;
sheetSb.writeln(_numCell(ref, values[d], styleIdx));

if (cellComments != null && cellComments[d].isNotEmpty) {
comments.add(_XlsxComment(
cellRef: ref,
rowIndex: currentRow - 1,
colIndex: col - 1,
text: cellComments[d].join('\n'),
));
}
} else {
sheetSb.writeln('<c r="$ref" s="8"/>');
}
}
if (config.includeTotalsColumn) {
sheetSb.writeln(_numCell(_cellRef(maxDays + 2, currentRow), sum, 6));
}
sheetSb.writeln('</row>');
currentRow++;
}

if (config.hoursMode == ExportHoursMode.combined) {
final totalH = List.generate(daysInMonth + 1, (i) => regHours[i] + otHours[i]);
writeMetricRow('Часы (всего)', totalH);
} else if (config.hoursMode == ExportHoursMode.split) {
writeMetricRow('Часы (основные)', regHours);
writeMetricRow('Часы (переработка)', otHours);
}

final curr = settings.currencySymbol;
if (config.payMode == ExportPayMode.combined) {
final totalP = List.generate(daysInMonth + 1, (i) => regPay[i] + otPay[i]);
writeMetricRow('Начислено ($curr)', totalP);
} else if (config.payMode == ExportPayMode.split) {
writeMetricRow('Оплата основн. ($curr)', regPay);
writeMetricRow('Оплата перераб. ($curr)', otPay);
}

if (config.includePayouts) {
writeMetricRow('Выплачено ($curr)', payouts, cellComments: dayNoteLines);

for (final grp in sepGroups.values) {
final hasSum = grp.values.any((v) => v > 0);
if (!hasSum) continue;
final prefix = grp.exclude ? '' : '  в т.ч. ';
writeMetricRow('$prefix${grp.title} ($curr)', grp.values, cellComments: grp.notes);
}
}

if (!isLastMonth) {
sheetSb.writeln('<row r="$currentRow" ht="14" customHeight="1">');
for (int c = 1; c <= totalCols; c++) {
sheetSb.writeln('<c r="${_cellRef(c, currentRow)}" s="7"/>');
}
sheetSb.writeln('</row>');
mergeCells.add('${_cellRef(1, currentRow)}:${_cellRef(totalCols, currentRow)}');
currentRow++;
}
}

sheetSb.writeln('</sheetData>');

if (mergeCells.isNotEmpty) {
sheetSb.writeln('<mergeCells count="${mergeCells.length}">');
for (final m in mergeCells) {
sheetSb.writeln('<mergeCell ref="$m"/>');
}
sheetSb.writeln('</mergeCells>');
}

if (comments.isNotEmpty) {
sheetSb.writeln('<legacyDrawing r:id="rId1"/>');
}

sheetSb.writeln('</worksheet>');

final sheetTitle = sortedYears.length == 1
    ? 'Отчёт ${sortedYears.first}'
    : 'Отчёт ${sortedYears.first}-${sortedYears.last}';

final files = <String, String>{
  '[Content_Types].xml': _buildContentTypesXml(hasComments: comments.isNotEmpty),
  '_rels/.rels': _buildRootRelsXml(),
  'xl/workbook.xml': _buildWorkbookXml(sheetTitle),
  'xl/_rels/workbook.xml.rels': _buildWorkbookRelsXml(),
  'xl/styles.xml': _buildStylesXml(),
  'xl/worksheets/sheet1.xml': sheetSb.toString(),
};

if (comments.isNotEmpty) {
files['xl/worksheets/_rels/sheet1.xml.rels'] = _buildSheetRelsXml();
files['xl/comments1.xml'] = _buildCommentsXml(comments);
files['xl/drawings/vmlDrawing1.vml'] = _buildVmlDrawingXml(comments);
}

return files;
}


static String _buildContentTypesXml({required bool hasComments}) {
const nsTypes = '$_ooxmlHost/package/2006/content-types';
final extra = hasComments
? '<Default Extension="vml" ContentType="application/vnd.openxmlformats-officedocument.vmlDrawing"/>'
'<Override PartName="/xl/comments1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.comments+xml"/>'
: '';
return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
'<Types xmlns="$nsTypes">'
'<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
'<Default Extension="xml" ContentType="application/xml"/>'
'<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
'<Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
'<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>'
'$extra'
'</Types>';
}

static String _buildRootRelsXml() {
const nsPkgRel = '$_ooxmlHost/package/2006/relationships';
const relDoc = '$_ooxmlHost/officeDocument/2006/relationships/officeDocument';
return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
'<Relationships xmlns="$nsPkgRel">'
'<Relationship Id="rId1" Type="$relDoc" Target="xl/workbook.xml"/>'
'</Relationships>';
}

static String _buildWorkbookXml(String sheetName) {
const nsMain = '$_ooxmlHost/spreadsheetml/2006/main';
const nsRel = '$_ooxmlHost/officeDocument/2006/relationships';
return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
'<workbook xmlns="$nsMain" xmlns:r="$nsRel">'
'<sheets><sheet name="${_escXml(sheetName)}" sheetId="1" r:id="rId1"/></sheets>'
'</workbook>';
}

static String _buildWorkbookRelsXml() {
const nsPkgRel = '$_ooxmlHost/package/2006/relationships';
const relSheet = '$_ooxmlHost/officeDocument/2006/relationships/worksheet';
const relStyles = '$_ooxmlHost/officeDocument/2006/relationships/styles';
return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
'<Relationships xmlns="$nsPkgRel">'
'<Relationship Id="rId1" Type="$relSheet" Target="worksheets/sheet1.xml"/>'
'<Relationship Id="rId2" Type="$relStyles" Target="styles.xml"/>'
'</Relationships>';
}

static String _buildSheetRelsXml() {
const nsPkgRel = '$_ooxmlHost/package/2006/relationships';
const relVml = '$_ooxmlHost/officeDocument/2006/relationships/vmlDrawing';
const relComments = '$_ooxmlHost/officeDocument/2006/relationships/comments';
return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
'<Relationships xmlns="$nsPkgRel">'
'<Relationship Id="rId1" Type="$relVml" Target="../drawings/vmlDrawing1.vml"/>'
'<Relationship Id="rId2" Type="$relComments" Target="../comments1.xml"/>'
'</Relationships>';
}

static String _buildStylesXml() {
const nsMain = '$_ooxmlHost/spreadsheetml/2006/main';
const thinBorder = '<border>'
'<left style="thin"><color auto="1"/></left>'
'<right style="thin"><color auto="1"/></right>'
'<top style="thin"><color auto="1"/></top>'
'<bottom style="thin"><color auto="1"/></bottom>'
'<diagonal/>'
'</border>';

return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
'<styleSheet xmlns="$nsMain">'
'<fonts count="3">'
'<font><sz val="10"/><name val="Arial"/></font>'
'<font><b/><sz val="10"/><name val="Arial"/></font>'
'<font><b/><sz val="12"/><color rgb="FF1F2328"/><name val="Arial"/></font>'
'</fonts>'
'<fills count="8">'
'<fill><patternFill patternType="none"/></fill>'
'<fill><patternFill patternType="gray125"/></fill>'
'<fill><patternFill patternType="solid"><fgColor rgb="FFE6F0FF"/><bgColor indexed="64"/></patternFill></fill>'
'<fill><patternFill patternType="solid"><fgColor rgb="FFF3F4F6"/><bgColor indexed="64"/></patternFill></fill>'
'<fill><patternFill patternType="solid"><fgColor rgb="FFCBE2BD"/><bgColor indexed="64"/></patternFill></fill>'
'<fill><patternFill patternType="solid"><fgColor rgb="FFEBF5E5"/><bgColor indexed="64"/></patternFill></fill>'
'<fill><patternFill patternType="solid"><fgColor rgb="FFFEF9C3"/><bgColor indexed="64"/></patternFill></fill>'
'<fill><patternFill patternType="solid"><fgColor rgb="FFFFFFFF"/><bgColor indexed="64"/></patternFill></fill>'
'</fills>'
'<borders count="2">'
'<border><left/><right/><top/><bottom/><diagonal/></border>'
'$thinBorder'
'</borders>'
'<cellStyleXfs count="1">'
'<xf numFmtId="0" fontId="0" fillId="0" borderId="0"/>'
'</cellStyleXfs>'
'<cellXfs count="9">'
'<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>'
'<xf numFmtId="0" fontId="2" fillId="2" borderId="1" xfId="0" applyFont="1" applyFill="1" applyBorder="1" applyAlignment="1">'
'<alignment horizontal="left" vertical="center"/></xf>'
'<xf numFmtId="0" fontId="1" fillId="3" borderId="1" xfId="0" applyFont="1" applyFill="1" applyBorder="1" applyAlignment="1">'
'<alignment horizontal="center" vertical="center"/></xf>'
'<xf numFmtId="0" fontId="1" fillId="4" borderId="1" xfId="0" applyFont="1" applyFill="1" applyBorder="1" applyAlignment="1">'
'<alignment horizontal="center" vertical="center"/></xf>'
'<xf numFmtId="0" fontId="1" fillId="0" borderId="1" xfId="0" applyFont="1" applyBorder="1" applyAlignment="1">'
'<alignment horizontal="left" vertical="center"/></xf>'
'<xf numFmtId="0" fontId="0" fillId="5" borderId="1" xfId="0" applyFont="1" applyFill="1" applyBorder="1" applyAlignment="1">'
'<alignment horizontal="center" vertical="center"/></xf>'
'<xf numFmtId="0" fontId="1" fillId="6" borderId="1" xfId="0" applyFont="1" applyFill="1" applyBorder="1" applyAlignment="1">'
'<alignment horizontal="center" vertical="center"/></xf>'
'<xf numFmtId="0" fontId="0" fillId="7" borderId="0" xfId="0" applyFill="1" applyBorder="1"/>'
'<xf numFmtId="0" fontId="0" fillId="0" borderId="1" xfId="0" applyFont="1" applyBorder="1" applyAlignment="1">'
'<alignment horizontal="center" vertical="center"/></xf>'
'</cellXfs>'
'</styleSheet>';
}

static String _buildCommentsXml(List<_XlsxComment> comments) {
const nsMain = '$_ooxmlHost/spreadsheetml/2006/main';
final sb = StringBuffer();
sb.writeln('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>');
sb.writeln('<comments xmlns="$nsMain">');
sb.writeln('<authors><author>Учет смен</author></authors>');
sb.writeln('<commentList>');
for (final c in comments) {
sb.writeln('<comment ref="${c.cellRef}" authorId="0">');
sb.writeln('<text><r><rPr><sz val="9"/><name val="Arial"/></rPr>'
'<t xml:space="preserve">${_escXml(c.text)}</t></r></text>');
sb.writeln('</comment>');
}
sb.writeln('</commentList></comments>');
return sb.toString();
}

static String _buildVmlDrawingXml(List<_XlsxComment> comments) {
final sb = StringBuffer();
sb.writeln('<xml xmlns:v="urn:schemas-microsoft-com:vml" '
'xmlns:o="urn:schemas-microsoft-com:office:office" '
'xmlns:x="urn:schemas-microsoft-com:office:excel">');
sb.writeln('<o:shapelayout v:ext="edit"><o:idmap v:ext="edit" data="1"/></o:shapelayout>');
sb.writeln('<v:shapetype id="_x0000_t202" coordsize="21600,21600" o:spt="202" '
'path="m,l,21600r21600,l21600,xe">'
'<v:stroke joinstyle="miter"/><v:path gradientshapeok="t" o:connecttype="rect"/></v:shapetype>');

for (int i = 0; i < comments.length; i++) {
final c = comments[i];
final shapeId = 1025 + i;
sb.writeln('<v:shape id="_x0000_s$shapeId" type="#_x0000_t202" '
'style="position:absolute;width:140pt;height:48pt;z-index:${i + 1};visibility:hidden" '
'fillcolor="#ffffe1" o:insetmode="auto">');
sb.writeln('<v:fill color2="#ffffe1"/><v:shadow on="t" color="black" obscured="t"/>');
sb.writeln('<v:path o:connecttype="none"/><v:textbox style="mso-direction-alt:auto"/>');
sb.writeln('<x:ClientData ObjectType="Note">'
'<x:MoveWithCells/><x:SizeWithCells/>'
'<x:AutoFill>False</x:AutoFill>'
'<x:Row>${c.rowIndex}</x:Row>'
'<x:Column>${c.colIndex}</x:Column>'
'</x:ClientData>');
sb.writeln('</v:shape>');
}
sb.writeln('</xml>');
return sb.toString();
}

static String createBackupJson({
required List<WorkEntry> entries,
required AppSettings settings,
}) {
final payload = {
'app': 'shift_tracker',
'version': 1,
'createdAt': DateTime.now().toIso8601String(),
'settings': settings.toJson(),
'entries': entries.map((e) => e.toJson()).toList(),
};
return const JsonEncoder.withIndent('  ').convert(payload);
}

static Future<bool> shareTextFile({
required String fileName,
required String content,
required String mimeType,
}) async {
final ok = await _channel.invokeMethod<bool>('shareFile', {
'fileName': fileName,
'content': content,
'mimeType': mimeType,
});
return ok ?? false;
}

static Future<bool> shareZipFile({
required String fileName,
required Map<String, String> entries,
required String mimeType,
}) async {
final ok = await _channel.invokeMethod<bool>('shareZipFile', {
'fileName': fileName,
'entries': entries,
'mimeType': mimeType,
});
return ok ?? false;
}

static Future<String?> pickTextFile() async {
  return await _channel.invokeMethod<String>('pickFile');
}
}
