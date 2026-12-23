import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum EntryType { regularShift, overtimeShift, payout }

enum CellDisplayMode { hoursAndAmount, amountOnly, hoursOnly, dotsOnly }

class PayoutCategoryConfig {
  String id;
  bool enabled;
  String name;
  bool showSeparateRow;
  bool excludeFromBalance;

  PayoutCategoryConfig({
    required this.id,
    required this.enabled,
    required this.name,
    this.showSeparateRow = false,
    this.excludeFromBalance = false,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'enabled': enabled,
    'name': name,
    'showSeparateRow': showSeparateRow,
    'excludeFromBalance': excludeFromBalance,
  };

  factory PayoutCategoryConfig.fromJson(
      Map<String, dynamic> json, {
        String defaultId = 'cat1',
        bool defaultEnabled = false,
        String defaultName = 'Наличные',
      }) {
    bool sep = json['showSeparateRow'] as bool? ?? false;
    bool excl = json['excludeFromBalance'] as bool? ?? false;
    if (json['showSeparateRow'] == null && json['mode'] is int) {
      final m = json['mode'] as int;
      sep = m != 0;
      excl = m == 2;
    }
    return PayoutCategoryConfig(
      id: json['id'] as String? ?? defaultId,
      enabled: json['enabled'] as bool? ?? defaultEnabled,
      name: json['name'] as String? ?? defaultName,
      showSeparateRow: sep,
      excludeFromBalance: excl,
    );
  }
}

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

  factory ShiftTemplate.fromJson(
      Map<String, dynamic> json,
      ShiftTemplate fallback,
      ) =>
      ShiftTemplate(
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
final String? payoutCategoryId;
final String? payoutCategoryName;
final bool payoutSeparateRow;
final bool payoutExcludeFromBalance;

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
this.payoutCategoryId,
this.payoutCategoryName,
this.payoutSeparateRow = false,
this.payoutExcludeFromBalance = false,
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
  String? payoutCategoryId,
  String? payoutCategoryName,
  bool? payoutSeparateRow,
  bool? payoutExcludeFromBalance,
  bool clearPayoutCategory = false,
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
    payoutCategoryId: clearPayoutCategory
        ? null
        : (payoutCategoryId ?? this.payoutCategoryId),
    payoutCategoryName: clearPayoutCategory
        ? null
        : (payoutCategoryName ?? this.payoutCategoryName),
    payoutSeparateRow: clearPayoutCategory
        ? false
        : (payoutSeparateRow ?? this.payoutSeparateRow),
    payoutExcludeFromBalance: clearPayoutCategory
        ? false
        : (payoutExcludeFromBalance ?? this.payoutExcludeFromBalance),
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
  if (payoutCategoryId != null) 'payoutCategoryId': payoutCategoryId,
  if (payoutCategoryName != null)
    'payoutCategoryName': payoutCategoryName,
  if (payoutSeparateRow) 'payoutSeparateRow': payoutSeparateRow,
  if (payoutExcludeFromBalance)
    'payoutExcludeFromBalance': payoutExcludeFromBalance,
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
  payoutCategoryId: json['payoutCategoryId'] as String?,
  payoutCategoryName: json['payoutCategoryName'] as String?,
  payoutSeparateRow: json['payoutSeparateRow'] as bool? ?? false,
  payoutExcludeFromBalance:
  json['payoutExcludeFromBalance'] as bool? ?? false,
);
}

class AppSettings {
  ThemeMode themeMode;
  String currencyType;
  String customSymbol;
  String customName;
  int firstDayOfWeek;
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

  List<PayoutCategoryConfig> payoutCategories;
  bool includeExtraIncomeInStats;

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
    this.includeExtraIncomeInStats = false,
    ShiftTemplate? regularTpl1,
    ShiftTemplate? regularTpl2,
    ShiftTemplate? overtimeTpl1,
    ShiftTemplate? overtimeTpl2,
    List<PayoutCategoryConfig>? payoutCategories,
  })  : regularTpl1 =
      regularTpl1 ?? ShiftTemplate(enabled: true, hours: 8, rate: 500),
        regularTpl2 =
            regularTpl2 ?? ShiftTemplate(enabled: true, hours: 12, rate: 500),
        overtimeTpl1 =
            overtimeTpl1 ?? ShiftTemplate(enabled: true, hours: 2, rate: 750),
        overtimeTpl2 =
            overtimeTpl2 ?? ShiftTemplate(enabled: true, hours: 4, rate: 1000),
        payoutCategories = payoutCategories ??
            [
              PayoutCategoryConfig(
                id: 'cat1',
                enabled: false,
                name: 'Наличные',
              ),
              PayoutCategoryConfig(
                id: 'cat2',
                enabled: false,
                name: 'Премия',
              ),
            ];

  PayoutCategoryConfig? getPayoutCategory(String? id) {
    if (id == null) return null;
    for (final c in payoutCategories) {
      if (c.id == id) return c;
    }
    return null;
  }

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
    'payoutCategories': payoutCategories.map((c) => c.toJson()).toList(),
    'includeExtraIncomeInStats': includeExtraIncomeInStats,
  };


  factory AppSettings.fromJson(Map<String, dynamic> json) => AppSettings(
    themeMode: ThemeMode.values[json['themeMode'] as int? ?? 0],
    currencyType: json['currencyType'] as String? ?? 'rub',
    customSymbol: json['customSymbol'] as String? ?? '€',
    customName: json['customName'] as String? ?? 'Евро',
    firstDayOfWeek: json['firstDayOfWeek'] as int? ?? 1,
    cellDisplayMode:
    CellDisplayMode.values[json['cellDisplayMode'] as int? ?? 0],
    lastRegularHours:
    (json['lastRegularHours'] as num?)?.toDouble() ?? 8.0,
    lastRegularRate:
    (json['lastRegularRate'] as num?)?.toDouble() ?? 500.0,
    lastOvertimeHours:
    (json['lastOvertimeHours'] as num?)?.toDouble() ?? 2.0,
    lastOvertimeRate:
    (json['lastOvertimeRate'] as num?)?.toDouble() ?? 500.0,
    lastOvertimeMultiplier:
    (json['lastOvertimeMultiplier'] as num?)?.toDouble() ?? 1.5,
    overtimePreset1:
    (json['overtimePreset1'] as num?)?.toDouble() ?? 1.5,
    overtimePreset2:
    (json['overtimePreset2'] as num?)?.toDouble() ?? 2.0,
    includeExtraIncomeInStats:
    json['includeExtraIncomeInStats'] as bool? ?? false,
    regularTpl1: json['regularTpl1'] != null
        ? ShiftTemplate.fromJson(json['regularTpl1'],
        ShiftTemplate(enabled: true, hours: 8, rate: 500))
        : null,
    regularTpl2: json['regularTpl2'] != null
        ? ShiftTemplate.fromJson(json['regularTpl2'],
        ShiftTemplate(enabled: true, hours: 12, rate: 500))
        : null,
    overtimeTpl1: json['overtimeTpl1'] != null
        ? ShiftTemplate.fromJson(json['overtimeTpl1'],
        ShiftTemplate(enabled: true, hours: 2, rate: 750))
        : null,
    overtimeTpl2: json['overtimeTpl2'] != null
        ? ShiftTemplate.fromJson(json['overtimeTpl2'],
        ShiftTemplate(enabled: true, hours: 4, rate: 1000))
        : null,
    payoutCategories: _parseCategories(json),
  );

  static List<PayoutCategoryConfig>? _parseCategories(Map<String, dynamic> json) {
    if (json['payoutCategories'] is List) {
      final list = <PayoutCategoryConfig>[];
      int idx = 1;
      for (final item in (json['payoutCategories'] as List)) {
        if (item is Map<String, dynamic>) {
          list.add(PayoutCategoryConfig.fromJson(
            item,
            defaultId: 'cat$idx',
            defaultName: 'Категория $idx',
          ));
          idx++;
        }
      }
      return list;
    }
    if (json['payoutCat1'] != null || json['payoutCat2'] != null) {
      return [
        json['payoutCat1'] is Map<String, dynamic>
            ? PayoutCategoryConfig.fromJson(
          json['payoutCat1'] as Map<String, dynamic>,
          defaultId: 'cat1',
          defaultName: 'Наличные',
        )
            : PayoutCategoryConfig(id: 'cat1', enabled: false, name: 'Наличные'),
        json['payoutCat2'] is Map<String, dynamic>
            ? PayoutCategoryConfig.fromJson(
          json['payoutCat2'] as Map<String, dynamic>,
          defaultId: 'cat2',
          defaultName: 'Премия',
        )
            : PayoutCategoryConfig(id: 'cat2', enabled: false, name: 'Премия'),
      ];
    }
    return null;
  }
}

class StorageService {
static const _entriesKey = 'shift_tracker_entries_v1';
static const _settingsKey = 'shift_tracker_settings_v1';

static Future<List<WorkEntry>> loadEntries() async {
final prefs = await SharedPreferences.getInstance();
final raw = prefs.getString(_entriesKey);
if (raw == null || raw.isEmpty) return [];
final List<dynamic> decoded = jsonDecode(raw);
return decoded
.map((e) => WorkEntry.fromJson(e as Map<String, dynamic>))
.toList();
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
