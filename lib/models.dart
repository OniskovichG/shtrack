import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum EntryType { regularShift, overtimeShift, payout }

enum CellDisplayMode { hoursAndAmount, amountOnly, hoursOnly, dotsOnly }

class ShiftTemplate {
  bool enabled;
  double hours;
  double rate;

  ShiftTemplate({
    required this.enabled,
    required this.hours,
    required this.rate,
  });

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'hours': hours,
    'rate': rate,
  };

  factory ShiftTemplate.fromJson(Map<String, dynamic> json, ShiftTemplate fallback) => ShiftTemplate(
    enabled: json['enabled'] as bool? ?? fallback.enabled,
    hours: (json['hours'] as num?)?.toDouble() ?? fallback.hours,
    rate: (json['rate'] as num?)?.toDouble() ?? fallback.rate,
  );
}

class WorkEntry {
  final String id;
  final DateTime date;
  final EntryType type;
  final double hours;
  final double rate;
  final double amount;
  final String note;
  final int? accountingYear;
  final int? accountingMonth;
  final bool isDisabled;

  WorkEntry({
    required this.id,
    required this.date,
    required this.type,
    this.hours = 0,
    this.rate = 0,
    required this.amount,
    this.note = '',
    this.accountingYear,
    this.accountingMonth,
    this.isDisabled = false,
  });

  WorkEntry copyWith({
    String? id,
    DateTime? date,
    EntryType? type,
    double? hours,
    double? rate,
    double? amount,
    String? note,
    int? accountingYear,
    int? accountingMonth,
    bool? isDisabled,
  }) {
    return WorkEntry(
      id: id ?? this.id,
      date: date ?? this.date,
      type: type ?? this.type,
      hours: hours ?? this.hours,
      rate: rate ?? this.rate,
      amount: amount ?? this.amount,
      note: note ?? this.note,
      accountingYear: accountingYear ?? this.accountingYear,
      accountingMonth: accountingMonth ?? this.accountingMonth,
      isDisabled: isDisabled ?? this.isDisabled,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date.toIso8601String(),
    'type': type.index,
    'hours': hours,
    'rate': rate,
    'amount': amount,
    'note': note,
    'accountingYear': accountingYear,
    'accountingMonth': accountingMonth,
    'isDisabled': isDisabled,
  };

  factory WorkEntry.fromJson(Map<String, dynamic> json) => WorkEntry(
    id: json['id'] as String,
    date: DateTime.parse(json['date'] as String),
    type: EntryType.values[json['type'] as int],
    hours: (json['hours'] as num).toDouble(),
    rate: (json['rate'] as num).toDouble(),
    amount: (json['amount'] as num).toDouble(),
    note: json['note'] as String? ?? '',
    accountingYear: json['accountingYear'] as int?,
    accountingMonth: json['accountingMonth'] as int?,
    isDisabled: json['isDisabled'] as bool? ?? false,
  );
}
class AppSettings {
  ThemeMode themeMode;
  String currencyType; // 'rub', 'usd', 'custom'
  String customSymbol;
  String customName;
  int firstDayOfWeek; // 1 = Пн ... 7 = Вс
  CellDisplayMode cellDisplayMode;

  double lastRegularHours;
  double lastRegularRate;
  double lastOvertimeHours;
  double lastOvertimeRate;
  double lastOvertimeMultiplier;

  double overtimePreset1;
  double overtimePreset2;

  ShiftTemplate regularTpl1;
  ShiftTemplate regularTpl2;
  ShiftTemplate overtimeTpl1;
  ShiftTemplate overtimeTpl2;

  AppSettings({
    this.themeMode = ThemeMode.system,
    this.currencyType = 'rub',
    this.customSymbol = '€',
    this.customName = 'Евро',
    this.firstDayOfWeek = 1,
    this.cellDisplayMode = CellDisplayMode.hoursAndAmount,
    this.lastRegularHours = 8.0,
    this.lastRegularRate = 500.0,
    this.lastOvertimeHours = 2.0,
    this.lastOvertimeRate = 500.0,
    this.lastOvertimeMultiplier = 1.5,
    this.overtimePreset1 = 1.5,
    this.overtimePreset2 = 2.0,
    ShiftTemplate? regularTpl1,
    ShiftTemplate? regularTpl2,
    ShiftTemplate? overtimeTpl1,
    ShiftTemplate? overtimeTpl2,
  })  : regularTpl1 = regularTpl1 ?? ShiftTemplate(enabled: true, hours: 8, rate: 500),
        regularTpl2 = regularTpl2 ?? ShiftTemplate(enabled: true, hours: 12, rate: 500),
        overtimeTpl1 = overtimeTpl1 ?? ShiftTemplate(enabled: true, hours: 2, rate: 750),
        overtimeTpl2 = overtimeTpl2 ?? ShiftTemplate(enabled: true, hours: 4, rate: 1000);

  String get currencySymbol {
    switch (currencyType) {
      case 'usd':
        return '\$';
      case 'custom':
        return customSymbol.isNotEmpty ? customSymbol : '¤';
      case 'rub':
      default:
        return '₽';
    }
  }

  String get currencyName {
    switch (currencyType) {
      case 'usd':
        return 'Доллар';
      case 'custom':
        return customName.isNotEmpty ? customName : 'Своя валюта';
      case 'rub':
      default:
        return 'Рубль';
    }
  }

  Map<String, dynamic> toJson() => {
    'themeMode': themeMode.index,
    'currencyType': currencyType,
    'customSymbol': customSymbol,
    'customName': customName,
    'firstDayOfWeek': firstDayOfWeek,
    'cellDisplayMode': cellDisplayMode.index,
    'lastRegularHours': lastRegularHours,
    'lastRegularRate': lastRegularRate,
    'lastOvertimeHours': lastOvertimeHours,
    'lastOvertimeRate': lastOvertimeRate,
    'lastOvertimeMultiplier': lastOvertimeMultiplier,
    'overtimePreset1': overtimePreset1,
    'overtimePreset2': overtimePreset2,
    'regularTpl1': regularTpl1.toJson(),
    'regularTpl2': regularTpl2.toJson(),
    'overtimeTpl1': overtimeTpl1.toJson(),
    'overtimeTpl2': overtimeTpl2.toJson(),
  };

  factory AppSettings.fromJson(Map<String, dynamic> json) => AppSettings(
    themeMode: ThemeMode.values[json['themeMode'] as int? ?? 0],
    currencyType: json['currencyType'] as String? ?? 'rub',
    customSymbol: json['customSymbol'] as String? ?? '€',
    customName: json['customName'] as String? ?? 'Евро',
    firstDayOfWeek: json['firstDayOfWeek'] as int? ?? 1,
    cellDisplayMode: CellDisplayMode.values[json['cellDisplayMode'] as int? ?? 0],
    lastRegularHours: (json['lastRegularHours'] as num?)?.toDouble() ?? 8.0,
    lastRegularRate: (json['lastRegularRate'] as num?)?.toDouble() ?? 500.0,
    lastOvertimeHours: (json['lastOvertimeHours'] as num?)?.toDouble() ?? 2.0,
    lastOvertimeRate: (json['lastOvertimeRate'] as num?)?.toDouble() ?? 500.0,
    lastOvertimeMultiplier: (json['lastOvertimeMultiplier'] as num?)?.toDouble() ?? 1.5,
    overtimePreset1: (json['overtimePreset1'] as num?)?.toDouble() ?? 1.5,
    overtimePreset2: (json['overtimePreset2'] as num?)?.toDouble() ?? 2.0,
    regularTpl1: json['regularTpl1'] != null
        ? ShiftTemplate.fromJson(json['regularTpl1'], ShiftTemplate(enabled: true, hours: 8, rate: 500))
        : null,
    regularTpl2: json['regularTpl2'] != null
        ? ShiftTemplate.fromJson(json['regularTpl2'], ShiftTemplate(enabled: true, hours: 12, rate: 500))
        : null,
    overtimeTpl1: json['overtimeTpl1'] != null
        ? ShiftTemplate.fromJson(json['overtimeTpl1'], ShiftTemplate(enabled: true, hours: 2, rate: 750))
        : null,
    overtimeTpl2: json['overtimeTpl2'] != null
        ? ShiftTemplate.fromJson(json['overtimeTpl2'], ShiftTemplate(enabled: true, hours: 4, rate: 1000))
        : null,
  );
}

class StorageService {
  static const _entriesKey = 'shift_tracker_entries_v1';
  static const _settingsKey = 'shift_tracker_settings_v1';

  static Future<List<WorkEntry>> loadEntries() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_entriesKey);
    if (raw == null || raw.isEmpty) return [];
    final List<dynamic> decoded = jsonDecode(raw);
    return decoded.map((e) => WorkEntry.fromJson(e as Map<String, dynamic>)).toList();
  }

  static Future<void> saveEntries(List<WorkEntry> entries) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(entries.map((e) => e.toJson()).toList());
    await prefs.setString(_entriesKey, encoded);
  }

  static Future<AppSettings> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_settingsKey);
    if (raw == null || raw.isEmpty) return AppSettings();
    return AppSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  static Future<void> saveSettings(AppSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_settingsKey, jsonEncode(settings.toJson()));
  }
}

String formatNumber(double val) {
  if (val % 1 == 0) return val.toStringAsFixed(0);
  final s = val.toStringAsFixed(2);
  return s.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
}

int compareDayEntries(WorkEntry a, WorkEntry b) {
  if (a.isDisabled != b.isDisabled) {
    return a.isDisabled ? 1 : -1;
  }
  return a.type.index.compareTo(b.type.index);
}

class ClearFilterResult {
  final Set<DateTime> dates;
  final bool clearRegular;
  final bool clearOvertime;
  final bool clearPayouts;

  ClearFilterResult({
    required this.dates,
    required this.clearRegular,
    required this.clearOvertime,
    required this.clearPayouts,
  });
}
