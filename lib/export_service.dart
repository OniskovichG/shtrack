import 'dart:convert';
import 'package:flutter/services.dart';
import 'models.dart';

enum ExportHoursMode { none, combined, split }
enum ExportPayMode { none, combined, split }

class ExcelExportConfig {
  final int year;
  final List<int> months;
  final ExportHoursMode hoursMode;
  final ExportPayMode payMode;
  final bool includePayouts;
  final bool includeTotalsColumn;

  const ExcelExportConfig({
    required this.year,
    required this.months,
    this.hoursMode = ExportHoursMode.combined,
    this.payMode = ExportPayMode.combined,
    this.includePayouts = true,
    this.includeTotalsColumn = true,
  });
}

class ExportService {
static const MethodChannel _channel = MethodChannel('shift_tracker/files');

static const List<String> _monthNames = [
'Январь', 'Февраль', 'Март', 'Апрель', 'Май', 'Июнь',
'Июль', 'Август', 'Сентябрь', 'Октябрь', 'Ноябрь', 'Декабрь',
];

static String _fmtNum(double v) {
if (v == 0) return '';
return v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2);
}

static String _escXml(String text) {
return text
.replaceAll('&', '&amp;')
.replaceAll('<', '&lt;')
.replaceAll('>', '&gt;')
.replaceAll('"', '&quot;')
.replaceAll("'", '&apos;');
}

static String _cellStr(String value, {String styleId = 'Default'}) {
return '<Cell ss:StyleID="$styleId"><Data ss:Type="String">${_escXml(value)}</Data></Cell>';
}

static String _cellNum(double? value, {String styleId = 'Default'}) {
if (value == null || value == 0) {
return '<Cell ss:StyleID="$styleId"/>';
}
return '<Cell ss:StyleID="$styleId"><Data ss:Type="Number">${_fmtNum(value)}</Data></Cell>';
}

static String generateExcelXml({
required List<WorkEntry> entries,
required AppSettings settings,
required ExcelExportConfig config,
}) {
final sb = StringBuffer();
sb.writeln('<?xml version="1.0" encoding="UTF-8"?>');
sb.writeln('<?mso-application progid="Excel.Sheet"?>');
sb.writeln('<Workbook xmlns="urn:schemas-microsoft-com:office:spreadsheet" '
'xmlns:ss="urn:schemas-microsoft-com:office:spreadsheet">');

sb.writeln('<Styles>');
sb.writeln('<Style ss:ID="Default" ss:Name="Normal">'
'<Alignment ss:Horizontal="Center" ss:Vertical="Center"/>'
'<Font ss:FontName="Arial" ss:Size="10"/>'
'<Borders>'
'<Border ss:Position="Bottom" ss:LineStyle="Continuous" ss:Weight="1" ss:Color="#D0D7DE"/>'
'<Border ss:Position="Left" ss:LineStyle="Continuous" ss:Weight="1" ss:Color="#D0D7DE"/>'
'<Border ss:Position="Right" ss:LineStyle="Continuous" ss:Weight="1" ss:Color="#D0D7DE"/>'
'<Border ss:Position="Top" ss:LineStyle="Continuous" ss:Weight="1" ss:Color="#D0D7DE"/>'
'</Borders></Style>');
sb.writeln('<Style ss:ID="MonthTitle">'
'<Alignment ss:Horizontal="Left" ss:Vertical="Center"/>'
'<Font ss:FontName="Arial" ss:Size="12" ss:Bold="1" ss:Color="#1F2328"/>'
'<Interior ss:Color="#E6F0FF" ss:Pattern="Solid"/>'
'</Style>');
sb.writeln('<Style ss:ID="HeaderDay">'
'<Alignment ss:Horizontal="Center" ss:Vertical="Center"/>'
'<Font ss:FontName="Arial" ss:Size="10" ss:Bold="1"/>'
'<Interior ss:Color="#F3F4F6" ss:Pattern="Solid"/>'
'<Borders>'
'<Border ss:Position="Bottom" ss:LineStyle="Continuous" ss:Weight="1" ss:Color="#9CA3AF"/>'
'<Border ss:Position="Left" ss:LineStyle="Continuous" ss:Weight="1" ss:Color="#D0D7DE"/>'
'<Border ss:Position="Right" ss:LineStyle="Continuous" ss:Weight="1" ss:Color="#D0D7DE"/>'
'<Border ss:Position="Top" ss:LineStyle="Continuous" ss:Weight="1" ss:Color="#9CA3AF"/>'
'</Borders></Style>');
sb.writeln('<Style ss:ID="RowLabel">'
'<Alignment ss:Horizontal="Left" ss:Vertical="Center"/>'
'<Font ss:FontName="Arial" ss:Size="10" ss:Bold="1"/>'
'<Borders>'
'<Border ss:Position="Bottom" ss:LineStyle="Continuous" ss:Weight="1" ss:Color="#D0D7DE"/>'
'<Border ss:Position="Left" ss:LineStyle="Continuous" ss:Weight="1" ss:Color="#D0D7DE"/>'
'<Border ss:Position="Right" ss:LineStyle="Continuous" ss:Weight="1" ss:Color="#D0D7DE"/>'
'<Border ss:Position="Top" ss:LineStyle="Continuous" ss:Weight="1" ss:Color="#D0D7DE"/>'
'</Borders></Style>');
sb.writeln('<Style ss:ID="TotalCell">'
'<Alignment ss:Horizontal="Center" ss:Vertical="Center"/>'
'<Font ss:FontName="Arial" ss:Size="10" ss:Bold="1"/>'
'<Interior ss:Color="#FEF9C3" ss:Pattern="Solid"/>'
'<Borders>'
'<Border ss:Position="Bottom" ss:LineStyle="Continuous" ss:Weight="1" ss:Color="#D0D7DE"/>'
'<Border ss:Position="Left" ss:LineStyle="Continuous" ss:Weight="1" ss:Color="#D0D7DE"/>'
'<Border ss:Position="Right" ss:LineStyle="Continuous" ss:Weight="1" ss:Color="#D0D7DE"/>'
'<Border ss:Position="Top" ss:LineStyle="Continuous" ss:Weight="1" ss:Color="#D0D7DE"/>'
'</Borders></Style>');
sb.writeln('</Styles>');

sb.writeln('<Worksheet ss:Name="Отчёт ${config.year}">');
sb.writeln('<Table>');
sb.writeln('<Column ss:Width="145"/>');
for (int i = 0; i < 31; i++) {
sb.writeln('<Column ss:Width="42"/>');
}
if (config.includeTotalsColumn) {
sb.writeln('<Column ss:Width="75"/>');
}
final sortedMonths = [...config.months]..sort();

for (final month in sortedMonths) {
  final daysInMonth = DateTime(config.year, month + 1, 0).day;
  final mergeAcross = daysInMonth + (config.includeTotalsColumn ? 1 : 0);

  // Строка 1: Название месяца
  sb.writeln('<Row ss:Height="24">');
  sb.writeln('<Cell ss:MergeAcross="$mergeAcross" ss:StyleID="MonthTitle">'
      '<Data ss:Type="String">${_monthNames[month - 1]} ${config.year}</Data></Cell>');
  sb.writeln('</Row>');

  // Строка 2: Числа месяца (1 .. 31)
  sb.writeln('<Row ss:Height="20">');
  sb.writeln(_cellStr('Показатель / Число', styleId: 'HeaderDay'));
  for (int d = 1; d <= daysInMonth; d++) {
    sb.writeln('<Cell ss:StyleID="HeaderDay"><Data ss:Type="Number">$d</Data></Cell>');
  }
  if (config.includeTotalsColumn) {
    sb.writeln(_cellStr('Итого', styleId: 'HeaderDay'));
  }
  sb.writeln('</Row>');

  // Сбор данных по каждому дню месяца
  final regHours = List<double>.filled(daysInMonth + 1, 0);
  final otHours = List<double>.filled(daysInMonth + 1, 0);
  final regPay = List<double>.filled(daysInMonth + 1, 0);
  final otPay = List<double>.filled(daysInMonth + 1, 0);
  final payouts = List<double>.filled(daysInMonth + 1, 0);

  for (final e in entries) {
    if (e.isDisabled) continue;
    if (e.date.year == config.year && e.date.month == month) {
      final d = e.date.day;
      if (e.type == EntryType.regularShift) {
        regHours[d] += e.hours;
        regPay[d] += e.amount;
      } else if (e.type == EntryType.overtimeShift) {
        otHours[d] += e.hours;
        otPay[d] += e.amount;
      } else if (e.type == EntryType.payout) {
        payouts[d] += e.amount;
      }
    }
  }

  void writeMetricRow(String label, List<double> values) {
    sb.writeln('<Row ss:Height="19">');
    sb.writeln(_cellStr(label, styleId: 'RowLabel'));
    double sum = 0;
    for (int d = 1; d <= daysInMonth; d++) {
      sum += values[d];
      sb.writeln(_cellNum(values[d]));
    }
    if (config.includeTotalsColumn) {
      sb.writeln(_cellNum(sum, styleId: 'TotalCell'));
    }
    sb.writeln('</Row>');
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
    writeMetricRow('Выплачено ($curr)', payouts);
  }

  sb.writeln('<Row ss:Height="12"/>');
}

sb.writeln('</Table></Worksheet></Workbook>');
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

static Future<String?> pickTextFile() async {
  return await _channel.invokeMethod<String>('pickFile');
}
}
