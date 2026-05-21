import 'dart:convert';

import 'package:csv/csv.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'print_listener_stub.dart'
    if (dart.library.html) 'print_listener_web.dart'
    as print_listener;

void main() => runApp(const OfficerPortalApp());

class OfficerPortalApp extends StatelessWidget {
  const OfficerPortalApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title:
          'मु0आ0ना0पु0 विवरण जनपद बरेली',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFEAF1F8),
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0F172A)),
      ),
      home: const OfficerPortalScreen(),
    );
  }
}

class OfficerPortalScreen extends StatefulWidget {
  const OfficerPortalScreen({super.key});

  @override
  State<OfficerPortalScreen> createState() => _OfficerPortalScreenState();
}

class _OfficerPortalScreenState extends State<OfficerPortalScreen> {
  static const base =
      'https://docs.google.com/spreadsheets/d/1OMg30zFB-VIY9ceD93cvlY8QwIjQxyXf/export';

  static const allCsvUrl = '$base?format=csv';
  static const extraCsvUrl = '$base?format=csv&gid=1498691155';
  static const transferCsvUrl = '$base?format=csv&gid=2092410906';
  static const hob2025CsvUrl = '$base?format=csv&gid=2007446619';
  static const hob2026CsvUrl = '$base?format=csv&gid=765707211';
  static const basicPayCsvUrl = '$base?format=csv&gid=56265026';

  static const sourceKey = '__source__';
  static const hobYearKey = '__hob_year__';

  final TextEditingController searchController = TextEditingController();
  List<Map<String, String>> allRecords = [];
  List<Map<String, String>> searchResults = [];
  Map<String, String>? selectedRecord;
  bool loading = true;
  bool hasSearched = false;
  String? errorMessage;

  Map<String, List<Map<String, String>>> transferMap = {};
  Map<String, List<Map<String, String>>> hobMap = {};
  Map<String, Map<String, String>> basicPayMap = {};

  @override
  void initState() {
    super.initState();
    if (kIsWeb) {
      print_listener.registerPrintListeners(
        onBeforePrint: () {},
        onAfterPrint: () {},
        onCtrlPrint: _browserPrint,
        isCtrlPrintReady: () => selectedRecord != null,
      );
    }
    loadData();
  }

  /// Builds complete HTML string for printing — no Flutter canvas dependency.
  String _buildPrintHtml(Map<String, String> row) {
    final inactive = isInactive(row);
    final headerColor = inactive ? '#7F1D1D' : '#0F172A';
    final headerColor2 = inactive ? '#DC2626' : '#1D4ED8';
    final statusColor = inactive ? '#EF4444' : '#16A34A';
    final statusText = inactive ? 'INACTIVE' : 'ACTIVE';

    final pay = payForRow(row, forPdf: true);
    final jaati = getValue(row, 'जाति');
    final upjaati = getValue(row, 'उपजाति');
    final jaatiDisplay = [jaati, upjaati].where(hasValue).join(' / ');

    // Dashboard cards
    final cards = [
      ['बैज नं0', getValue(row, 'बैज नं0')],
      ['E.HRMS', getValue(row, 'E.HRMS')],
      [
        'पिता का नाम',
        getValue(row, 'पिता का नाम'),
      ],
      [
        'जाति / उपजाति',
        jaatiDisplay.isNotEmpty ? jaatiDisplay : '-',
      ],
      ['जन्मतिथि', getValue(row, 'जन्मतिथि')],
      [
        'भर्ती तिथि',
        getValue(row, 'भर्ती तिथि'),
      ],
      [
        'पदोन्नति तिथि',
        getValue(row, 'मु0आ0 पदोन्नति'),
      ],
      [
        'जनपद नियुक्ति तिथि',
        getJanpadNiyuktiDate(row),
      ],
      ['गृह जनपद', getValue(row, 'गृह जनपद')],
      ['योग्यता', getValue(row, 'योग्यता')],
      [
        'अन्य विवरण',
        getValue(row, 'अन्य विवरण'),
      ],
    ];

    final cardHtml = cards
        .map(
          (c) =>
              '''
      <div class="card">
        <div class="card-label">${c[0]}</div>
        <div class="card-value">${c[1]}</div>
      </div>''',
        )
        .join('');

    // पता — full width card
    final pataHtml =
        '''
      <div class="card card-wide">
        <div class="card-label">पता</div>
        <div class="card-value">${getValue(row, 'पता')}</div>
      </div>''';

    // वेतन विवरण
    final payHtml =
        '''
      <div class="section">
        <div class="section-title">💰 वेतन विवरण</div>
        <table class="info-table"><tr>
          <td><span class="lbl">मूल वेतन</span><br><b>${pay.basicPay}</b></td>
          <td><span class="lbl">वार्षिक वेतन वृद्धि माह</span><br><b>${pay.incrementMonth}</b></td>
        </tr></table>
      </div>''';

    // सेवा विवरण
    final serviceEntries = serviceEntriesFor(row);
    final serviceRows = serviceEntries
        .map(
          (e) =>
              '<tr><td class="lbl">${e.key}</td><td><b>${e.value}</b></td></tr>',
        )
        .join('');
    final serviceHtml =
        '''
      <div class="section">
        <div class="section-title">🏆 सेवा / पुरस्कार / दण्ड विवरण</div>
        <table class="info-table">$serviceRows</table>
      </div>''';

    // पूर्व नियुक्ति
    final postings = splitLines(
      getValue(row, 'पूर्व नियुक्तियाँ'),
    );
    final fromDates = splitLines(getValue(row, 'कब से'));
    final toDates = splitLines(getValue(row, 'कब तक'));
    final maxRows = [
      postings.length,
      fromDates.length,
      toDates.length,
    ].fold(0, (a, b) => a > b ? a : b);
    String postingHtml = '';
    if (maxRows > 0) {
      final rows = List.generate(
        maxRows,
        (i) =>
            '''
        <tr>
          <td>${i < postings.length ? postings[i] : '-'}</td>
          <td>${i < fromDates.length ? fromDates[i] : '-'}</td>
          <td>${i < toDates.length ? toDates[i] : '-'}</td>
        </tr>''',
      ).join('');
      postingHtml =
          '''
        <div class="section">
          <div class="section-title">📋 पूर्व नियुक्ति विवरण</div>
          <table class="data-table">
            <thead><tr><th>पूर्व नियुक्तियाँ</th><th>कब से</th><th>कब तक</th></tr></thead>
            <tbody>$rows</tbody>
          </table>
        </div>''';
    }

    // स्थानान्तरण
    final transfers = matchingTransfers(row);
    String transferHtml = '';
    if (transfers.isNotEmpty) {
      final tRows = transfers
          .map(
            (t) =>
                '''
        <tr>
          <td>${getValue(t, 'आदेश संख्या व दिनांक')}</td>
          <td>${getValue(t, 'पत्रावली संख्या')}</td>
          <td>${getValue(t, 'कहाँ से')}</td>
          <td>${getValue(t, 'कहाँ को')}</td>
          <td>${getValue(t, 'अन्य विवरण')}</td>
        </tr>''',
          )
          .join('');
      transferHtml =
          '''
        <div class="section">
          <div class="section-title">🔄 स्थानान्तरण विवरण</div>
          <table class="data-table">
            <thead><tr><th>आदेश संख्या व दिनांक</th><th>पत्रावली संख्या</th><th>कहाँ से</th><th>कहाँ को</th><th>अन्य विवरण</th></tr></thead>
            <tbody>$tRows</tbody>
          </table>
        </div>''';
    }

    // HOB
    final hobs = matchingHobRows(row);
    String hobHtml = '';
    if (hobs.isNotEmpty) {
      final hRows = hobs
          .map((h) {
            final ok = isHobMarkedOk(h);
            final mark = ok ? '✔' : '✘';
            final rowColor = ok ? '#E8FFF3' : '#FFF1F2';
            return '''
          <tr style="background:$rowColor">
            <td style="color:${ok ? '#16A34A' : '#DC2626'};font-weight:900">$mark</td>
            <td>${h[hobYearKey] ?? '-'}</td>
            <td>${getValue(h, 'एचओबी संख्या')}</td>
            <td>${getValue(h, 'दिनांक')}</td>
            <td>${getValue(h, 'विवरण')}</td>
          </tr>''';
          })
          .join('');
      hobHtml =
          '''
        <div class="section">
          <div class="section-title">✅ HOB 2025 / HOB 2026 विवरण</div>
          <table class="data-table">
            <thead><tr><th>मार्क</th><th>शीट</th><th>एचओबी संख्या</th><th>दिनांक</th><th>विवरण</th></tr></thead>
            <tbody>$hRows</tbody>
          </table>
        </div>''';
    }

    return '''<!DOCTYPE html>
<html>
<head>
<meta charset="UTF-8">
<title>मु0आ0ना0पु0 विवरण</title>
<style>
  @page { size: A4 portrait; margin: 10mm; }
  * { box-sizing: border-box; margin: 0; padding: 0; }
  body { font-family: Arial, sans-serif; font-size: 11px; background: #EAF1F8;
         -webkit-print-color-adjust: exact; print-color-adjust: exact; }
  .header { background: linear-gradient(135deg, $headerColor, $headerColor2);
            color: white; padding: 12px 16px; border-radius: 12px; margin-bottom: 8px; }
  .name { font-size: 18px; font-weight: 900; }
  .sub { font-size: 11px; color: #E0E7FF; margin-top: 2px; }
  .badge { background: $statusColor; color: white; padding: 3px 10px;
           border-radius: 999px; font-size: 11px; font-weight: 900; display: inline-block; margin-top: 4px; }
  .cards { display: flex; flex-wrap: wrap; gap: 6px; margin-top: 10px; }
  .card { background: rgba(255,255,255,0.15); border: 1px solid rgba(255,255,255,0.25);
          border-radius: 8px; padding: 6px 10px; min-width: 160px; max-width: 220px; flex: 1; }
  .card-wide { min-width: 340px; max-width: 100%; flex: 2; }
  .card-label { font-size: 9px; color: #E0E7FF; font-weight: 800; }
  .card-value { font-size: 12px; color: white; font-weight: 900; margin-top: 2px; word-break: break-word; }
  .section { background: white; border-radius: 8px; border: 1px solid #D3E0F2;
             padding: 8px 10px; margin-bottom: 7px; }
  .section-title { font-size: 12px; font-weight: 900; color: #102033; margin-bottom: 6px; }
  .info-table { width: 100%; border-collapse: collapse; }
  .info-table td { padding: 4px 8px; vertical-align: top; width: 50%; }
  .lbl { font-size: 9px; color: #486581; font-weight: 800; }
  .data-table { width: 100%; border-collapse: collapse; font-size: 10px; }
  .data-table th { background: #EAF2FF; padding: 4px 6px; text-align: left;
                   font-weight: 900; border: 1px solid #DCE7F5; }
  .data-table td { padding: 3px 6px; border: 1px solid #DCE7F5; }
  @media print {
    body { background: #EAF1F8; }
    .section { page-break-inside: avoid; }
  }
</style>
</head>
<body>
  <div class="header">
    <div style="display:flex;justify-content:space-between;align-items:flex-start">
      <div>
        <div class="name">${getValue(row, 'नाम')}</div>
        <div class="sub">${getValue(row, 'पद')} &nbsp;|&nbsp; PNO: ${getValue(row, 'पीएनओ')}</div>
        <div class="badge">$statusText</div>
      </div>
      <div style="font-size:10px;color:#E0E7FF;text-align:right">मु0आ0ना0पु0 विवरण<br>जनपद बरेली</div>
    </div>
    <div class="cards">
      $cardHtml
      $pataHtml
    </div>
  </div>
  $payHtml
  $serviceHtml
  $postingHtml
  $transferHtml
  $hobHtml
  <div style="text-align:center;font-size:9px;color:#666;margin-top:8px">
    Managed By Rachit Chauhan | Mobile: 8273212381
  </div>
</body>
</html>''';
  }

  /// Ctrl+P / app-bar Print: generate HTML and print in popup window.
  void _browserPrint() {
    if (selectedRecord == null || !mounted) return;
    if (kIsWeb) {
      print_listener.printHtmlContent(_buildPrintHtml(selectedRecord!));
    }
  }

  @override
  void dispose() {
    if (kIsWeb) {
      print_listener.unregisterPrintListeners();
    }
    searchController.dispose();
    super.dispose();
  }

  String normalizeKey(String value) =>
      value.replaceAll(RegExp(r'\s+'), '').trim().toLowerCase();
  String normalizeId(String value) =>
      value.replaceAll(RegExp(r'[^0-9]'), '').trim();
  String cleanHeader(String value) =>
      value.replaceAll(RegExp(r'\s+'), ' ').trim();
  bool keyEquals(String a, String b) => normalizeKey(a) == normalizeKey(b);

  String getValue(Map<String, String> row, String key) {
    final aliases = {
      'पीएनओ': [
        'पीएनओ',
        'पी0एन0ओ',
        'PNO',
        'पी.एन.ओ.',
      ],
      'बैज नं0': [
        'बैज नं0',
        'बैज',
        'बैज नं०',
        'बैज संख्या',
      ],
      'E.HRMS': ['E.HRMS', 'EHRMS', 'ई-एचआरएमएस'],
      'भर्ती तिथि': [
        'भर्ती तिथि',
        'भर्ती तिथी',
      ],
      'जन्मतिथि': [
        'जन्मतिथि',
        'जन्मतितिथि',
        'जन्म तिथि',
        'DOB',
        'dob',
      ],
      'जनपद में नियुक्ति': [
        'जनपद में नियुक्ति',
        'जनपद में नियुक्ति तिथि',
        'जनपद में नियुक्ति की तिथि',
        'जनपद मे नियुक्ति',
        'जनपद नियुक्ति',
        'जनपद में नियुक्ति दिनांक',
      ],
      'नगद पुरूष्कार': [
        'नगद पुरूष्कार',
        'नगद पुरस्कार',
      ],
      'पदक/पुरूष्कार': [
        'पदक/पुरूष्कार',
        'पदक/पुरस्कार',
      ],
      'छुद्र दण्ड': [
        'छुद्र दण्ड',
        'क्षुद्र दण्ड',
      ],
      'म0आ0 का नाम': [
        'म0आ0 का नाम',
        'म0आ0  का नाम',
        'नाम',
      ],
      'आदेश संख्या व दिनांक': [
        'आदेश संख्या व दिनांक',
      ],
      'पत्रावली संख्या': [
        'पत्रावली संख्या',
      ],
      'कहाँ से': ['कहाँ से', 'कहां से'],
      'कहाँ को': ['कहाँ को', 'कहां को'],
      'एचओबी संख्या': [
        'एचओबी संख्या',
        'एच0ओ0बी0 संख्या',
      ],
      'अन्य विवरण': ['अन्य विवरण'],
      'मार्क': [
        'मार्क',
        'Mark',
        'mark',
        'स्थिति',
      ],
      'मूल वेतन': [
        'मूल वेतन',
        'मूलवेतन',
        'Basic Pay',
        'basic pay',
      ],
      'वार्षिक वेतन वृद्धि माह': [
        'वार्षिक वेतन वृद्धि माह',
        'वेतन वृद्धि माह',
        'वार्षिक वेतन वृद्धि',
        'increment month',
        'Increment Month',
      ],
    };

    for (final possibleKey in aliases[key] ?? [key]) {
      for (final entry in row.entries) {
        if (keyEquals(entry.key, possibleKey)) {
          final value = entry.value.trim();
          return value.isEmpty ? '-' : value;
        }
      }
    }
    return '-';
  }

  String getBasicPayValue(
    Map<String, String> bpRow,
    String key,
    int fallbackIndex,
  ) {
    final val = getValue(bpRow, key);
    if (val != '-' && val != 'निल') return val;
    final fallbackVal = bpRow['__index_$fallbackIndex'];
    if (fallbackVal != null && fallbackVal != '-') return fallbackVal;
    return '-';
  }

  ({String basicPay, String incrementMonth}) payForRow(
    Map<String, String> row, {
    required bool forPdf,
  }) {
    final pno = normalizeId(getValue(row, 'पीएनओ'));
    var bpRecord = basicPayMap[pno];
    if (bpRecord == null && pno.length > 6) {
      bpRecord = basicPayMap[pno.substring(pno.length - 8)];
    }
    final empty = forPdf ? '-' : 'निल';
    if (bpRecord == null) {
      return (basicPay: empty, incrementMonth: empty);
    }
    var basic = getBasicPayValue(bpRecord, 'मूल वेतन', 5);
    var inc = getBasicPayValue(
      bpRecord,
      'वार्षिक वेतन वृद्धि माह',
      6,
    );
    if (forPdf) {
      if (basic == 'निल') basic = '-';
      if (inc == 'निल') inc = '-';
    }
    return (basicPay: basic, incrementMonth: inc);
  }

  String getJanpadNiyuktiDate(Map<String, String> row) {
    final direct = getValue(
      row,
      'जनपद में नियुक्ति',
    );
    if (hasValue(direct)) return direct;

    for (final entry in row.entries) {
      final key = normalizeKey(entry.key);
      final value = entry.value.trim();

      if (value.isEmpty || value == '-') continue;
      if (key.contains('जनपद') &&
          key.contains('नियुक्त')) {
        return value;
      }
    }
    return '-';
  }

  bool hasValue(String value) => value.trim().isNotEmpty && value.trim() != '-';

  bool isHobMarkedOk(Map<String, String> hob) {
    final mark = getValue(hob, 'मार्क').trim().toLowerCase();
    return mark == '1' ||
        mark == 'true' ||
        mark == 'yes' ||
        mark == 'y' ||
        mark == '✓' ||
        mark == '✔';
  }

  List<String> splitLines(String value) {
    if (!hasValue(value)) return [];
    return value
        .split(RegExp(r'\r?\n'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty && e != '-')
        .toList();
  }

  List<MapEntry<String, String>> entriesForKeys(
    Map<String, String> row,
    List<String> keys, {
    bool showEmpty = false,
  }) {
    final result = <MapEntry<String, String>>[];
    for (final key in keys) {
      final value = getValue(row, key);
      if (showEmpty || hasValue(value)) {
        result.add(MapEntry(key, hasValue(value) ? value : 'निल'));
      }
    }
    return result;
  }

  List<MapEntry<String, String>> personalEntriesFor(Map<String, String> row) =>
      entriesForKeys(row, [
        'पिता का नाम',
        'नामिनी का नाम/सम्बन्ध',
        'जाति',
        'उपजाति',
        'गृह जनपद',
        'पता',
        'योग्यता',
        'मोबाईल नं0',
      ]);

  List<MapEntry<String, String>> payEntriesFor(
    Map<String, String> row, {
    required bool forPdf,
  }) {
    final pay = payForRow(row, forPdf: forPdf);
    return [
      MapEntry('मूल वेतन', pay.basicPay),
      MapEntry(
        'वार्षिक वेतन वृद्धि माह',
        pay.incrementMonth,
      ),
    ];
  }

  List<MapEntry<String, String>> serviceEntriesFor(Map<String, String> row) =>
      entriesForKeys(row, [
        'अभियोग',
        'जनपद में नियुक्ति',
        'रिमार्क',
        'लघु दण्ड',
        'छुद्र दण्ड',
        'सत्यनिष्ठा',
        'नगद पुरूष्कार',
        'गुड एन्ट्री',
        'पदक/पुरूष्कार',
      ], showEmpty: true);

  Future<List<Map<String, String>>> fetchSheetRecords({
    required String url,
    String? source,
    String? hobYear,
  }) async {
    final response = await http.get(Uri.parse(url));
    if (response.statusCode != 200) {
      throw Exception('Sheet load nahi ho payi: ${response.statusCode}');
    }

    final csvRows = const CsvDecoder(
      dynamicTyping: false,
    ).convert(utf8.decode(response.bodyBytes, allowMalformed: true));
    if (csvRows.isEmpty) return [];

    final headers = csvRows.first
        .map((cell) => cleanHeader(cell.toString()))
        .where((cell) => cell.isNotEmpty)
        .toList();
    final records = <Map<String, String>>[];

    for (int i = 1; i < csvRows.length; i++) {
      final row = csvRows[i];
      final record = <String, String>{};
      bool hasData = false;

      for (int j = 0; j < headers.length; j++) {
        final value = j < row.length ? row[j].toString().trim() : '';
        record[headers[j]] = value.isEmpty ? '-' : value;
        record['__index_$j'] = value.isEmpty ? '-' : value;
        if (value.isNotEmpty) hasData = true;
      }

      if (hasData) {
        if (source != null) record[sourceKey] = source;
        if (hobYear != null) record[hobYearKey] = hobYear;
        records.add(record);
      }
    }
    return records;
  }

  Future<void> loadData() async {
    setState(() {
      loading = true;
      errorMessage = null;
    });
    try {
      final results = await Future.wait([
        fetchSheetRecords(url: allCsvUrl, source: 'ALL'),
        fetchSheetRecords(url: extraCsvUrl, source: 'EXTRA'),
        fetchSheetRecords(url: transferCsvUrl),
        fetchSheetRecords(url: hob2025CsvUrl, hobYear: 'HOB 2025'),
        fetchSheetRecords(url: hob2026CsvUrl, hobYear: 'HOB 2026'),
        fetchSheetRecords(url: basicPayCsvUrl),
      ]);

      final active = results[0];
      final inactive = results[1];
      final transfers = results[2];
      final hob2025 = results[3];
      final hob2026 = results[4];
      final basicPay = results[5];

      final tempAll = [...active, ...inactive];
      final tempHobs = [...hob2025, ...hob2026];

      final tempTransferMap = <String, List<Map<String, String>>>{};
      for (final t in transfers) {
        final pno = normalizeId(getValue(t, 'पीएनओ'));
        if (pno.isNotEmpty) {
          tempTransferMap.putIfAbsent(pno, () => []).add(t);
        }
      }

      final tempHobMap = <String, List<Map<String, String>>>{};
      for (final h in tempHobs) {
        final pno = normalizeId(getValue(h, 'पीएनओ'));
        if (pno.isNotEmpty) {
          tempHobMap.putIfAbsent(pno, () => []).add(h);
        }
      }

      final tempBasicPayMap = <String, Map<String, String>>{};
      for (final bp in basicPay) {
        String pno = normalizeId(getValue(bp, 'पीएनओ'));
        if (pno.isEmpty || pno == '-') {
          pno = normalizeId(bp['__index_1'] ?? '');
        }
        if (pno.isNotEmpty) {
          tempBasicPayMap[pno] = bp;
          if (pno.length > 6) {
            tempBasicPayMap[pno.substring(pno.length - 8)] = bp;
          }
        }
      }

      setState(() {
        allRecords = tempAll;
        transferMap = tempTransferMap;
        hobMap = tempHobMap;
        basicPayMap = tempBasicPayMap;
        selectedRecord = allRecords.isNotEmpty ? allRecords.first : null;
        searchResults = [];
        hasSearched = false;
      });
    } catch (e) {
      setState(() => errorMessage = e.toString());
    } finally {
      setState(() => loading = false);
    }
  }

  void searchRecord(String query) {
    final q = query.replaceAll(RegExp(r'\s+'), '').toLowerCase();
    if (q.isEmpty) {
      setState(() {
        searchResults = [];
        hasSearched = false;
        selectedRecord = allRecords.isNotEmpty ? allRecords.first : null;
      });
      return;
    }

    final matches = allRecords.where((record) {
      final pno = getValue(
        record,
        'पीएनओ',
      ).replaceAll(RegExp(r'\s+'), '').toLowerCase();
      final batch = getValue(
        record,
        'बैज नं0',
      ).replaceAll(RegExp(r'\s+'), '').toLowerCase();
      final name = getValue(record, 'नाम').toLowerCase();
      final post = getValue(record, 'पद').toLowerCase();

      if (pno.contains(q)) return true;
      if (batch.contains(q)) return true;
      if (name.contains(q) || post.contains(q)) return true;

      return false;
    }).toList();

    setState(() {
      searchResults = matches;
      hasSearched = true;
      selectedRecord = matches.isNotEmpty ? matches.first : null;
    });
  }

  bool isInactive(Map<String, String> row) => row[sourceKey] == 'EXTRA';

  List<Map<String, String>> matchingTransfers(Map<String, String> row) {
    final pno = normalizeId(getValue(row, 'पीएनओ'));
    return transferMap[pno] ?? [];
  }

  List<Map<String, String>> matchingHobRows(Map<String, String> row) {
    final pno = normalizeId(getValue(row, 'पीएनओ'));
    return hobMap[pno] ?? [];
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (errorMessage != null) {
      return Scaffold(
        appBar: buildAppBar(),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'लोड करने में त्रुटि: $errorMessage',
                style: const TextStyle(color: Colors.red),
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: loadData,
                icon: const Icon(Icons.refresh),
                label: const Text(
                  'पुनः प्रयास करें',
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: buildFooter(),
      );
    }

    return Scaffold(
      appBar: buildAppBar(),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFFEAF1F8), Color(0xFFDCEBFF), Color(0xFFF4F7FB)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Column(
          children: [
            buildSearchBox(),
            buildSearchResultsDropdown(),
            Expanded(
              child: selectedRecord == null
                  ? Center(
                      child: Text(
                        hasSearched
                            ? 'दर्ज विवरण से कोई रिकॉर्ड नहीं मिला'
                            : 'सर्च बॉक्स में नाम, PNO या बैज नंबर डालें',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    )
                  : buildOfficerDetails(selectedRecord!),
            ),
          ],
        ),
      ),
      bottomNavigationBar: buildFooter(),
    );
  }

  /// A4 portrait width at 96 DPI = 794px; at 80% zoom effective ~992px
  static const double _a4LandscapeW = 794;

  /// Ctrl+P: full content rendered without scroll so browser captures everything.
  Widget buildPrintOnlyScaffold(Map<String, String> row) {
    final mq = MediaQuery.of(context);
    return MediaQuery(
      data: mq.copyWith(
        size: const Size(_a4LandscapeW, 8000),
        devicePixelRatio: 1.0,
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFFEAF1F8),
        body: OverflowBox(
          alignment: Alignment.topCenter,
          minHeight: 0,
          maxHeight: double.infinity,
          child: Center(
            child: Container(
              width: _a4LandscapeW,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Color(0xFFEAF1F8),
                    Color(0xFFDCEBFF),
                    Color(0xFFF4F7FB),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              padding: const EdgeInsets.fromLTRB(10, 4, 10, 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: _officerDetailSections(row, forPrint: true),
              ),
            ),
          ),
        ),
      ),
    );
  }

  AppBar buildAppBar() {
    return AppBar(
      centerTitle: true,
      elevation: 0,
      backgroundColor: const Color(0xFF0B1220),
      foregroundColor: Colors.white,
      title: const Text(
        'मु0आ0ना0पु0 विवरण जनपद बरेली',
        style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 0.8),
      ),
      actions: [
        TextButton.icon(
          onPressed: selectedRecord == null ? null : _browserPrint,
          icon: const Icon(Icons.local_printshop_outlined, size: 20),
          label: const Text('प्रिंट'),
          style: TextButton.styleFrom(foregroundColor: Colors.white),
        ),
        IconButton(onPressed: loadData, icon: const Icon(Icons.refresh)),
      ],
    );
  }

  Widget buildFooter() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      color: const Color(0xFF0B1220),
      child: const Text(
        'Managed By Rachit Chauhan | Mobile: 8273212381',
        textAlign: TextAlign.center,
        style: TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.2,
        ),
      ),
    );
  }

  Widget buildSearchBox() {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 6),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 650;

          final searchField = TextField(
            controller: searchController,
            keyboardType: TextInputType.text,
            onSubmitted: searchRecord,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
            ),
            decoration: InputDecoration(
              hintText:
                  'PNO, बैज नं0 या नाम दर्ज करें (जैसे: 1095 या अमित)...',
              hintStyle: const TextStyle(color: Color(0xFF64748B)),
              prefixIcon: const Icon(Icons.search, color: Color(0xFF2563EB)),
              suffixIcon: searchController.text.isEmpty
                  ? null
                  : IconButton(
                      onPressed: () {
                        searchController.clear();
                        searchRecord('');
                      },
                      icon: const Icon(Icons.close),
                    ),
              filled: true,
              fillColor: Colors.white.withAlpha(235),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: Color(0xFFD7E3F5)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: Color(0xFFD7E3F5)),
              ),
            ),
          );

          final searchButton = SizedBox(
            height: 56,
            width: compact ? double.infinity : 135,
            child: FilledButton.icon(
              onPressed: () => searchRecord(searchController.text),
              icon: const Icon(Icons.manage_search),
              label: const Text(
                'खोजें',
                style: TextStyle(fontWeight: FontWeight.w900),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF2563EB),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          );

          if (compact) {
            return Column(
              children: [searchField, const SizedBox(height: 10), searchButton],
            );
          }

          return Row(
            children: [
              Expanded(child: searchField),
              const SizedBox(width: 12),
              searchButton,
            ],
          );
        },
      ),
    );
  }

  Widget buildSearchResultsDropdown() {
    if (searchResults.length <= 1) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blue.shade100),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 6),
            child: Text(
              'मिले-जुलते परिणाम (${searchResults.length}) - किसी एक को चुनें:',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 12,
                color: Color(0xFF1E3A8A),
              ),
            ),
          ),
          SizedBox(
            height: 46,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: searchResults.length,
              itemBuilder: (context, index) {
                final record = searchResults[index];
                final isSelected = selectedRecord == record;
                final pnoStr = getValue(record, 'पीएनओ');
                final badgeStr = getValue(record, 'बैज नं0');
                final displayText =
                    '${getValue(record, 'नाम')} (PNO: $pnoStr | बैज: $badgeStr)';

                return GestureDetector(
                  onTap: () {
                    setState(() {
                      selectedRecord = record;
                    });
                  },
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? const Color(0xFF2563EB)
                          : const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isSelected
                            ? const Color(0xFF1D4ED8)
                            : const Color(0xFFBFDBFE),
                      ),
                    ),
                    child: Center(
                      child: Text(
                        displayText,
                        style: TextStyle(
                          color: isSelected
                              ? Colors.white
                              : const Color(0xFF1E3A8A),
                          fontSize: 12,
                          fontWeight: isSelected
                              ? FontWeight.bold
                              : FontWeight.normal,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _officerDetailSections(
    Map<String, String> row, {
    bool forPrint = false,
  }) {
    final payEntries = payEntriesFor(row, forPdf: false);
    final serviceEntries = serviceEntriesFor(row);
    final gap = forPrint ? 5.0 : 14.0;

    return [
      buildProfileDashboard(row, forPrint: forPrint),
      SizedBox(height: gap),
      buildInfoGrid(
        title: 'वेतन विवरण',
        icon: Icons.account_balance_wallet,
        color: const Color(0xFFE11D48),
        entries: payEntries,
        forPrint: forPrint,
      ),
      SizedBox(height: gap),
      buildInfoGrid(
        title:
            'सेवा / पुरस्कार / दण्ड विवरण',
        icon: Icons.workspace_premium,
        color: const Color(0xFF16A34A),
        entries: serviceEntries,
        forPrint: forPrint,
      ),
      SizedBox(height: gap),
      buildPostingHistoryTable(row, forPrint: forPrint),
      SizedBox(height: gap),
      buildTransferDetailsTable(row, forPrint: forPrint),
      SizedBox(height: gap),
      buildHobDetailsTable(row, forPrint: forPrint),
    ];
  }

  Widget buildOfficerDetails(Map<String, String> row) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: FilledButton.icon(
              onPressed: _browserPrint,
              icon: const Icon(Icons.print, size: 18),
              label: const Text(
                'प्रिंट करें',
                style: TextStyle(fontWeight: FontWeight.w900),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF0F172A),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ),
        ..._officerDetailSections(row),
      ],
    );
  }

  List<Widget> _profileDashboardMiniCards(
    Map<String, String> row, {
    required bool forPrint,
  }) {
    final jaati = getValue(row, 'जाति');
    final upjaati = getValue(row, 'उपजाति');
    final jaatiDisplay = [jaati, upjaati].where((v) => hasValue(v)).join(' / ');

    return [
      dashboardMiniCard(
        'बैज नं0',
        getValue(row, 'बैज नं0'),
        Icons.badge,
        const Color(0xFF22C55E),
        forPrint: forPrint,
      ),
      dashboardMiniCard(
        'E.HRMS',
        getValue(row, 'E.HRMS'),
        Icons.fingerprint,
        const Color(0xFF8B5CF6),
        forPrint: forPrint,
      ),
      dashboardMiniCard(
        'पिता का नाम',
        getValue(row, 'पिता का नाम'),
        Icons.family_restroom,
        const Color(0xFF0369A1),
        forPrint: forPrint,
      ),
      dashboardMiniCard(
        'जाति / उपजाति',
        jaatiDisplay.isNotEmpty ? jaatiDisplay : '-',
        Icons.groups,
        const Color(0xFF7C3AED),
        forPrint: forPrint,
      ),
      dashboardMiniCard(
        'जन्मतिथि',
        getValue(row, 'जन्मतिथि'),
        Icons.cake,
        const Color(0xFFF59E0B),
        forPrint: forPrint,
      ),
      dashboardMiniCard(
        'भर्ती तिथि',
        getValue(row, 'भर्ती तिथि'),
        Icons.event_available,
        const Color(0xFF06B6D4),
        forPrint: forPrint,
      ),
      dashboardMiniCard(
        'पदोन्नति तिथि',
        getValue(row, 'मु0आ0 पदोन्नति'),
        Icons.trending_up,
        const Color(0xFFEC4899),
        forPrint: forPrint,
      ),
      dashboardMiniCard(
        'जनपद नियुक्ति तिथि',
        getJanpadNiyuktiDate(row),
        Icons.location_city,
        const Color(0xFF14B8A6),
        forPrint: forPrint,
      ),
      dashboardMiniCard(
        'गृह जनपद',
        getValue(row, 'गृह जनपद'),
        Icons.location_on,
        const Color(0xFFEF4444),
        forPrint: forPrint,
      ),
      dashboardMiniCard(
        'पता',
        getValue(row, 'पता'),
        Icons.home,
        const Color(0xFF92400E),
        forPrint: forPrint,
        wide: true,
      ),
      dashboardMiniCard(
        'योग्यता',
        getValue(row, 'योग्यता'),
        Icons.school,
        const Color(0xFF065F46),
        forPrint: forPrint,
      ),
      dashboardMiniCard(
        'अन्य विवरण',
        getValue(row, 'अन्य विवरण'),
        Icons.info_outline,
        const Color(0xFF0891B2),
        forPrint: forPrint,
      ),
    ];
  }

  Widget buildProfileDashboard(
    Map<String, String> row, {
    bool forPrint = false,
  }) {
    final inactive = isInactive(row);
    final miniCards = _profileDashboardMiniCards(row, forPrint: forPrint);

    return Container(
      padding: EdgeInsets.all(forPrint ? 10 : 18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: inactive
              ? const [Color(0xFF7F1D1D), Color(0xFFDC2626)]
              : const [Color(0xFF0F172A), Color(0xFF1D4ED8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(forPrint ? 12 : 18),
        boxShadow: forPrint
            ? null
            : [
                BoxShadow(
                  color: (inactive ? Colors.red : const Color(0xFF1D4ED8))
                      .withAlpha(56),
                  blurRadius: 22,
                  offset: const Offset(0, 9),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: forPrint ? 10 : 16,
            runSpacing: forPrint ? 8 : 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              CircleAvatar(
                radius: forPrint ? 26 : 34,
                backgroundColor: Colors.white,
                child: Icon(
                  Icons.person,
                  color: const Color(0xFF0F172A),
                  size: forPrint ? 32 : 42,
                ),
              ),
              SizedBox(
                width: forPrint ? 220 : 250,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      getValue(row, 'नाम'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: forPrint ? 18 : 22,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    SizedBox(height: forPrint ? 2 : 4),
                    Text(
                      '${getValue(row, 'पद')}  |  PNO: ${getValue(row, 'पीएनओ')}',
                      style: TextStyle(
                        color: const Color(0xFFE0E7FF),
                        fontSize: forPrint ? 11 : 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              statusBadge(inactive, forPrint: forPrint),
            ],
          ),
          SizedBox(height: forPrint ? 8 : 18),
          Wrap(
            spacing: forPrint ? 6 : 10,
            runSpacing: forPrint ? 6 : 10,
            children: miniCards,
          ),
        ],
      ),
    );
  }

  Widget dashboardMiniCard(
    String title,
    String value,
    IconData icon,
    Color color, {
    bool forPrint = false,
    bool wide = false,
  }) {
    return Container(
      width: forPrint ? (wide ? 400 : 258) : (wide ? 390 : 190),
      padding: EdgeInsets.all(forPrint ? 8 : 12),
      decoration: BoxDecoration(
        color: Colors.white.withAlpha(38),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withAlpha(56)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: forPrint ? 14 : 17,
            backgroundColor: color,
            child: Icon(icon, color: Colors.white, size: forPrint ? 16 : 19),
          ),
          SizedBox(width: forPrint ? 6 : 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: const Color(0xFFEAF2FF),
                    fontSize: forPrint ? 10 : 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: forPrint ? 1 : 2),
                Text(
                  value,
                  softWrap: true,
                  maxLines: wide ? 4 : 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: forPrint ? 12 : 14,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget statusBadge(bool inactive, {bool forPrint = false}) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: forPrint ? 10 : 14,
        vertical: forPrint ? 5 : 8,
      ),
      decoration: BoxDecoration(
        color: inactive ? const Color(0xFFEF4444) : const Color(0xFF16A34A),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        inactive ? 'INACTIVE' : 'ACTIVE',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.6,
        ),
      ),
    );
  }

  Widget buildInfoGrid({
    required String title,
    required IconData icon,
    required Color color,
    required List<MapEntry<String, String>> entries,
    bool forPrint = false,
  }) {
    if (entries.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: EdgeInsets.all(forPrint ? 8 : 14),
      decoration: panelDecoration(forPrint: forPrint),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          sectionHeader(title, icon, color, forPrint: forPrint),
          SizedBox(height: forPrint ? 5 : 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final twoColumn = constraints.maxWidth >= (forPrint ? 700 : 850);
              final gap = forPrint ? 6.0 : 10.0;
              final width = twoColumn
                  ? (constraints.maxWidth - gap) / 2
                  : constraints.maxWidth;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final entry in entries)
                    infoCard(width, entry.key, entry.value, forPrint: forPrint),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  BoxDecoration panelDecoration({bool forPrint = false}) {
    return BoxDecoration(
      color: Colors.white.withAlpha(240),
      borderRadius: BorderRadius.circular(forPrint ? 10 : 16),
      border: Border.all(color: const Color(0xFFD3E0F2)),
      boxShadow: forPrint
          ? null
          : [
              BoxShadow(
                color: const Color(0xFF0F172A).withAlpha(12),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
    );
  }

  Widget sectionHeader(
    String title,
    IconData icon,
    Color color, {
    bool forPrint = false,
  }) {
    return Row(
      children: [
        CircleAvatar(
          radius: forPrint ? 12 : 15,
          backgroundColor: color,
          child: Icon(icon, color: Colors.white, size: forPrint ? 14 : 17),
        ),
        SizedBox(width: forPrint ? 6 : 10),
        Text(
          title,
          style: TextStyle(
            color: const Color(0xFF102033),
            fontSize: forPrint ? 13 : 16,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }

  Widget infoCard(
    double width,
    String title,
    String value, {
    bool forPrint = false,
  }) {
    return SizedBox(
      width: width,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: forPrint ? 8 : 12,
          vertical: forPrint ? 6 : 10,
        ),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FBFF),
          borderRadius: BorderRadius.circular(forPrint ? 8 : 12),
          border: Border.all(color: const Color(0xFFDCE7F5)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                color: const Color(0xFF486581),
                fontSize: forPrint ? 10 : 11,
                fontWeight: FontWeight.w900,
              ),
            ),
            SizedBox(height: forPrint ? 2 : 5),
            SelectableText(
              value,
              style: TextStyle(
                color: const Color(0xFF102033),
                fontSize: forPrint ? 11 : 13,
                height: forPrint ? 1.08 : 1.12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildPostingHistoryTable(
    Map<String, String> row, {
    bool forPrint = false,
  }) {
    final postings = splitLines(
      getValue(row, 'पूर्व नियुक्तियाँ'),
    );
    final fromDates = splitLines(getValue(row, 'कब से'));
    final toDates = splitLines(getValue(row, 'कब तक'));
    final maxRows = [
      postings.length,
      fromDates.length,
      toDates.length,
    ].reduce((a, b) => a > b ? a : b);
    if (maxRows == 0) return const SizedBox.shrink();
    return Container(
      padding: EdgeInsets.all(forPrint ? 8 : 14),
      decoration: panelDecoration(forPrint: forPrint),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          sectionHeader(
            'पूर्व नियुक्ति विवरण',
            Icons.account_tree,
            const Color(0xFF2563EB),
            forPrint: forPrint,
          ),
          SizedBox(height: forPrint ? 5 : 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowColor: WidgetStateProperty.all(const Color(0xFFEAF2FF)),
              headingRowHeight: forPrint ? 28 : 38,
              dataRowMinHeight: forPrint ? 26 : 34,
              dataRowMaxHeight: forPrint ? 32 : 38,
              columnSpacing: 34,
              horizontalMargin: 12,
              border: TableBorder.all(color: const Color(0xFFDCE7F5)),
              columns: const [
                DataColumn(
                  label: Text(
                    'पूर्व नियुक्तियाँ',
                  ),
                ),
                DataColumn(label: Text('कब से')),
                DataColumn(label: Text('कब तक')),
              ],
              rows: [
                for (int i = 0; i < maxRows; i++)
                  DataRow(
                    cells: [
                      compactCell(i < postings.length ? postings[i] : '-', 230),
                      compactCell(
                        i < fromDates.length ? fromDates[i] : '-',
                        140,
                      ),
                      compactCell(i < toDates.length ? toDates[i] : '-', 140),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget buildTransferDetailsTable(
    Map<String, String> row, {
    bool forPrint = false,
  }) {
    final transfers = matchingTransfers(row);
    return Container(
      padding: EdgeInsets.all(forPrint ? 8 : 14),
      decoration: panelDecoration(forPrint: forPrint),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          sectionHeader(
            'स्थानान्तरण विवरण',
            Icons.swap_horiz,
            const Color(0xFFEA580C),
            forPrint: forPrint,
          ),
          SizedBox(height: forPrint ? 5 : 10),
          if (transfers.isEmpty)
            Text(
              'इस PNO पर कोई स्थानान्तरण विवरण नहीं मिला',
              style: TextStyle(
                color: const Color(0xFF9A3412),
                fontSize: forPrint ? 11 : 13,
                fontWeight: FontWeight.w900,
              ),
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowColor: WidgetStateProperty.all(
                  const Color(0xFFFFF1E8),
                ),
                headingRowHeight: forPrint ? 28 : 34,
                dataRowMinHeight: forPrint ? 26 : 30,
                dataRowMaxHeight: forPrint ? 30 : 32,
                columnSpacing: 18,
                horizontalMargin: 10,
                border: TableBorder.all(color: const Color(0xFFDCE7F5)),
                columns: const [
                  DataColumn(
                    label: Text(
                      'आदेश संख्या व दिनांक',
                    ),
                  ),
                  DataColumn(
                    label: Text('पत्रावली संख्या'),
                  ),
                  DataColumn(label: Text('कहाँ से')),
                  DataColumn(label: Text('कहाँ को')),
                  DataColumn(label: Text('अन्य विवरण')),
                ],
                rows: [
                  for (final transfer in transfers)
                    DataRow(
                      cells: [
                        oneLineCell(
                          getValue(
                            transfer,
                            'आदेश संख्या व दिनांक',
                          ),
                          360,
                        ),
                        oneLineCell(
                          getValue(
                            transfer,
                            'पत्रावली संख्या',
                          ),
                          110,
                        ),
                        oneLineCell(
                          getValue(transfer, 'कहाँ से'),
                          130,
                        ),
                        oneLineCell(
                          getValue(transfer, 'कहाँ को'),
                          170,
                        ),
                        oneLineCell(
                          getValue(transfer, 'अन्य विवरण'),
                          220,
                        ),
                      ],
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget buildHobDetailsTable(
    Map<String, String> row, {
    bool forPrint = false,
  }) {
    final hobs = matchingHobRows(row);
    if (hobs.isEmpty) return buildEmptyMarkPanel(forPrint: forPrint);
    return Container(
      padding: EdgeInsets.all(forPrint ? 8 : 14),
      decoration: panelDecoration(forPrint: forPrint),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          sectionHeader(
            'HOB 2025 / HOB 2026 विवरण',
            Icons.fact_check,
            const Color(0xFF059669),
            forPrint: forPrint,
          ),
          SizedBox(height: forPrint ? 5 : 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowColor: WidgetStateProperty.all(const Color(0xFFE8FFF3)),
              headingRowHeight: forPrint ? 28 : 34,
              dataRowMinHeight: forPrint ? 26 : 30,
              dataRowMaxHeight: forPrint ? 30 : 32,
              columnSpacing: 18,
              horizontalMargin: 10,
              border: TableBorder.all(color: const Color(0xFFDCE7F5)),
              columns: const [
                DataColumn(label: Text('मार्क')),
                DataColumn(label: Text('शीट')),
                DataColumn(label: Text('एचओबी संख्या')),
                DataColumn(label: Text('दिनांक')),
                DataColumn(label: Text('विवरण')),
              ],
              rows: [
                for (final hob in hobs)
                  DataRow(
                    color: WidgetStateProperty.all(
                      isHobMarkedOk(hob)
                          ? const Color(0xFFE8FFF3)
                          : const Color(0xFFFFF1F2),
                    ),
                    cells: [
                      markCell(isHobMarkedOk(hob)),
                      oneLineCell(hob[hobYearKey] ?? '-', 78),
                      oneLineCell(
                        getValue(hob, 'एचओबी संख्या'),
                        95,
                      ),
                      oneLineCell(getValue(hob, 'दिनांक'), 95),
                      oneLineCell(getValue(hob, 'विवरण'), 610),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget buildEmptyMarkPanel({bool forPrint = false}) {
    return Container(
      padding: EdgeInsets.all(forPrint ? 8 : 14),
      decoration: panelDecoration(forPrint: forPrint),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          sectionHeader(
            'HOB 2025 / HOB 2026 विवरण',
            Icons.fact_check,
            const Color(0xFFDC2626),
            forPrint: forPrint,
          ),
          SizedBox(height: forPrint ? 5 : 10),
          const Row(
            children: [
              CircleAvatar(
                radius: 14,
                backgroundColor: Color(0xFFDC2626),
                child: Icon(Icons.close, color: Colors.white, size: 18),
              ),
              SizedBox(width: 10),
              Text(
                'इस PNO पर कोई HOB विवरण नहीं मिला',
                style: TextStyle(
                  color: Color(0xFF991B1B),
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  DataCell markCell(bool ok) => DataCell(
    CircleAvatar(
      radius: 12,
      backgroundColor: ok ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
      child: Icon(
        ok ? Icons.check : Icons.close,
        color: Colors.white,
        size: 15,
      ),
    ),
  );

  DataCell oneLineCell(String value, double width) {
    return DataCell(
      Tooltip(
        message: value,
        child: SizedBox(
          width: width,
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            softWrap: false,
            style: const TextStyle(
              fontSize: 12,
              height: 1,
              fontWeight: FontWeight.w800,
              color: Color(0xFF102033),
            ),
          ),
        ),
      ),
    );
  }

  DataCell compactCell(String value, double width) {
    return DataCell(
      SizedBox(
        width: width,
        child: SelectableText(
          value,
          style: const TextStyle(
            fontSize: 13,
            height: 1.08,
            fontWeight: FontWeight.w800,
            color: Color(0xFF102033),
          ),
        ),
      ),
    );
  }
}
