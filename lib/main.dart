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
          'à¤®à¥0à¤†0à¤¨à¤¾0à¤ªà¥0 à¤µà¤¿à¤µà¤°à¤£ à¤œà¤¨à¤ªà¤¦ à¤¬à¤°à¥‡à¤²à¥€',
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

  /// Builds complete HTML string for printing â€” no Flutter canvas dependency.
  String _buildPrintHtml(Map<String, String> row) {
    final inactive = isInactive(row);
    final headerColor = inactive ? '#7F1D1D' : '#0F172A';
    final headerColor2 = inactive ? '#DC2626' : '#1D4ED8';
    final statusColor = inactive ? '#EF4444' : '#16A34A';
    final statusText = inactive ? 'INACTIVE' : 'ACTIVE';

    final pay = payForRow(row, forPdf: true);
    final jaati = getValue(row, 'à¤œà¤¾à¤¤à¤¿');
    final upjaati = getValue(row, 'à¤‰à¤ªà¤œà¤¾à¤¤à¤¿');
    final jaatiDisplay = [jaati, upjaati].where(hasValue).join(' / ');

    // Dashboard cards
    final cards = [
      ['à¤¬à¥ˆà¤œ à¤¨à¤‚0', getValue(row, 'à¤¬à¥ˆà¤œ à¤¨à¤‚0')],
      ['E.HRMS', getValue(row, 'E.HRMS')],
      [
        'à¤ªà¤¿à¤¤à¤¾ à¤•à¤¾ à¤¨à¤¾à¤®',
        getValue(row, 'à¤ªà¤¿à¤¤à¤¾ à¤•à¤¾ à¤¨à¤¾à¤®'),
      ],
      [
        'à¤œà¤¾à¤¤à¤¿ / à¤‰à¤ªà¤œà¤¾à¤¤à¤¿',
        jaatiDisplay.isNotEmpty ? jaatiDisplay : '-',
      ],
      ['à¤œà¤¨à¥à¤®à¤¤à¤¿à¤¥à¤¿', getValue(row, 'à¤œà¤¨à¥à¤®à¤¤à¤¿à¤¥à¤¿')],
      [
        'à¤­à¤°à¥à¤¤à¥€ à¤¤à¤¿à¤¥à¤¿',
        getValue(row, 'à¤­à¤°à¥à¤¤à¥€ à¤¤à¤¿à¤¥à¤¿'),
      ],
      [
        'à¤ªà¤¦à¥‹à¤¨à¥à¤¨à¤¤à¤¿ à¤¤à¤¿à¤¥à¤¿',
        getValue(row, 'à¤®à¥0à¤†0 à¤ªà¤¦à¥‹à¤¨à¥à¤¨à¤¤à¤¿'),
      ],
      [
        'à¤œà¤¨à¤ªà¤¦ à¤¨à¤¿à¤¯à¥à¤•à¥à¤¤à¤¿ à¤¤à¤¿à¤¥à¤¿',
        getJanpadNiyuktiDate(row),
      ],
      ['à¤—à¥ƒà¤¹ à¤œà¤¨à¤ªà¤¦', getValue(row, 'à¤—à¥ƒà¤¹ à¤œà¤¨à¤ªà¤¦')],
      ['à¤¯à¥‹à¤—à¥à¤¯à¤¤à¤¾', getValue(row, 'à¤¯à¥‹à¤—à¥à¤¯à¤¤à¤¾')],
      [
        'à¤…à¤¨à¥à¤¯ à¤µà¤¿à¤µà¤°à¤£',
        getValue(row, 'à¤…à¤¨à¥à¤¯ à¤µà¤¿à¤µà¤°à¤£'),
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

    // à¤ªà¤¤à¤¾ â€” full width card
    final pataHtml =
        '''
      <div class="card card-wide">
        <div class="card-label">à¤ªà¤¤à¤¾</div>
        <div class="card-value">${getValue(row, 'à¤ªà¤¤à¤¾')}</div>
      </div>''';

    // à¤µà¥‡à¤¤à¤¨ à¤µà¤¿à¤µà¤°à¤£
    final payHtml =
        '''
      <div class="section">
        <div class="section-title">ðŸ’° à¤µà¥‡à¤¤à¤¨ à¤µà¤¿à¤µà¤°à¤£</div>
        <table class="info-table"><tr>
          <td><span class="lbl">à¤®à¥‚à¤² à¤µà¥‡à¤¤à¤¨</span><br><b>${pay.basicPay}</b></td>
          <td><span class="lbl">à¤µà¤¾à¤°à¥à¤·à¤¿à¤• à¤µà¥‡à¤¤à¤¨ à¤µà¥ƒà¤¦à¥à¤§à¤¿ à¤®à¤¾à¤¹</span><br><b>${pay.incrementMonth}</b></td>
        </tr></table>
      </div>''';

    // à¤¸à¥‡à¤µà¤¾ à¤µà¤¿à¤µà¤°à¤£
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
        <div class="section-title">ðŸ† à¤¸à¥‡à¤µà¤¾ / à¤ªà¥à¤°à¤¸à¥à¤•à¤¾à¤° / à¤¦à¤£à¥à¤¡ à¤µà¤¿à¤µà¤°à¤£</div>
        <table class="info-table">$serviceRows</table>
      </div>''';

    // à¤ªà¥‚à¤°à¥à¤µ à¤¨à¤¿à¤¯à¥à¤•à¥à¤¤à¤¿
    final postings = splitLines(
      getValue(row, 'à¤ªà¥‚à¤°à¥à¤µ à¤¨à¤¿à¤¯à¥à¤•à¥à¤¤à¤¿à¤¯à¤¾à¤'),
    );
    final fromDates = splitLines(getValue(row, 'à¤•à¤¬ à¤¸à¥‡'));
    final toDates = splitLines(getValue(row, 'à¤•à¤¬ à¤¤à¤•'));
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
          <div class="section-title">ðŸ“‹ à¤ªà¥‚à¤°à¥à¤µ à¤¨à¤¿à¤¯à¥à¤•à¥à¤¤à¤¿ à¤µà¤¿à¤µà¤°à¤£</div>
          <table class="data-table">
            <thead><tr><th>à¤ªà¥‚à¤°à¥à¤µ à¤¨à¤¿à¤¯à¥à¤•à¥à¤¤à¤¿à¤¯à¤¾à¤</th><th>à¤•à¤¬ à¤¸à¥‡</th><th>à¤•à¤¬ à¤¤à¤•</th></tr></thead>
            <tbody>$rows</tbody>
          </table>
        </div>''';
    }

    // à¤¸à¥à¤¥à¤¾à¤¨à¤¾à¤¨à¥à¤¤à¤°à¤£
    final transfers = matchingTransfers(row);
    String transferHtml = '';
    if (transfers.isNotEmpty) {
      final tRows = transfers
          .map(
            (t) =>
                '''
        <tr>
          <td>${getValue(t, 'à¤†à¤¦à¥‡à¤¶ à¤¸à¤‚à¤–à¥à¤¯à¤¾ à¤µ à¤¦à¤¿à¤¨à¤¾à¤‚à¤•')}</td>
          <td>${getValue(t, 'à¤ªà¤¤à¥à¤°à¤¾à¤µà¤²à¥€ à¤¸à¤‚à¤–à¥à¤¯à¤¾')}</td>
          <td>${getValue(t, 'à¤•à¤¹à¤¾à¤ à¤¸à¥‡')}</td>
          <td>${getValue(t, 'à¤•à¤¹à¤¾à¤ à¤•à¥‹')}</td>
          <td>${getValue(t, 'à¤…à¤¨à¥à¤¯ à¤µà¤¿à¤µà¤°à¤£')}</td>
        </tr>''',
          )
          .join('');
      transferHtml =
          '''
        <div class="section">
          <div class="section-title">ðŸ”„ à¤¸à¥à¤¥à¤¾à¤¨à¤¾à¤¨à¥à¤¤à¤°à¤£ à¤µà¤¿à¤µà¤°à¤£</div>
          <table class="data-table">
            <thead><tr><th>à¤†à¤¦à¥‡à¤¶ à¤¸à¤‚à¤–à¥à¤¯à¤¾ à¤µ à¤¦à¤¿à¤¨à¤¾à¤‚à¤•</th><th>à¤ªà¤¤à¥à¤°à¤¾à¤µà¤²à¥€ à¤¸à¤‚à¤–à¥à¤¯à¤¾</th><th>à¤•à¤¹à¤¾à¤ à¤¸à¥‡</th><th>à¤•à¤¹à¤¾à¤ à¤•à¥‹</th><th>à¤…à¤¨à¥à¤¯ à¤µà¤¿à¤µà¤°à¤£</th></tr></thead>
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
            final mark = ok ? 'âœ”' : 'âœ˜';
            final rowColor = ok ? '#E8FFF3' : '#FFF1F2';
            return '''
          <tr style="background:$rowColor">
            <td style="color:${ok ? '#16A34A' : '#DC2626'};font-weight:900">$mark</td>
            <td>${h[hobYearKey] ?? '-'}</td>
            <td>${getValue(h, 'à¤à¤šà¤“à¤¬à¥€ à¤¸à¤‚à¤–à¥à¤¯à¤¾')}</td>
            <td>${getValue(h, 'à¤¦à¤¿à¤¨à¤¾à¤‚à¤•')}</td>
            <td>${getValue(h, 'à¤µà¤¿à¤µà¤°à¤£')}</td>
          </tr>''';
          })
          .join('');
      hobHtml =
          '''
        <div class="section">
          <div class="section-title">âœ… HOB 2025 / HOB 2026 à¤µà¤¿à¤µà¤°à¤£</div>
          <table class="data-table">
            <thead><tr><th>à¤®à¤¾à¤°à¥à¤•</th><th>à¤¶à¥€à¤Ÿ</th><th>à¤à¤šà¤“à¤¬à¥€ à¤¸à¤‚à¤–à¥à¤¯à¤¾</th><th>à¤¦à¤¿à¤¨à¤¾à¤‚à¤•</th><th>à¤µà¤¿à¤µà¤°à¤£</th></tr></thead>
            <tbody>$hRows</tbody>
          </table>
        </div>''';
    }

    return '''<!DOCTYPE html>
<html>
<head>
<meta charset="UTF-8">
<title>à¤®à¥0à¤†0à¤¨à¤¾0à¤ªà¥0 à¤µà¤¿à¤µà¤°à¤£</title>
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
        <div class="name">${getValue(row, 'à¤¨à¤¾à¤®')}</div>
        <div class="sub">${getValue(row, 'à¤ªà¤¦')} &nbsp;|&nbsp; PNO: ${getValue(row, 'à¤ªà¥€à¤à¤¨à¤“')}</div>
        <div class="badge">$statusText</div>
      </div>
      <div style="font-size:10px;color:#E0E7FF;text-align:right">à¤®à¥0à¤†0à¤¨à¤¾0à¤ªà¥0 à¤µà¤¿à¤µà¤°à¤£<br>à¤œà¤¨à¤ªà¤¦ à¤¬à¤°à¥‡à¤²à¥€</div>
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
      'à¤ªà¥€à¤à¤¨à¤“': [
        'à¤ªà¥€à¤à¤¨à¤“',
        'à¤ªà¥€0à¤à¤¨0à¤“',
        'PNO',
        'à¤ªà¥€.à¤à¤¨.à¤“.',
      ],
      'à¤¬à¥ˆà¤œ à¤¨à¤‚0': [
        'à¤¬à¥ˆà¤œ à¤¨à¤‚0',
        'à¤¬à¥ˆà¤œ',
        'à¤¬à¥ˆà¤œ à¤¨à¤‚à¥¦',
        'à¤¬à¥ˆà¤œ à¤¸à¤‚à¤–à¥à¤¯à¤¾',
      ],
      'E.HRMS': ['E.HRMS', 'EHRMS', 'à¤ˆ-à¤à¤šà¤†à¤°à¤à¤®à¤à¤¸'],
      'à¤­à¤°à¥à¤¤à¥€ à¤¤à¤¿à¤¥à¤¿': [
        'à¤­à¤°à¥à¤¤à¥€ à¤¤à¤¿à¤¥à¤¿',
        'à¤­à¤°à¥à¤¤à¥€ à¤¤à¤¿à¤¥à¥€',
      ],
      'à¤œà¤¨à¥à¤®à¤¤à¤¿à¤¥à¤¿': [
        'à¤œà¤¨à¥à¤®à¤¤à¤¿à¤¥à¤¿',
        'à¤œà¤¨à¥à¤®à¤¤à¤¿à¤¤à¤¿à¤¥à¤¿',
        'à¤œà¤¨à¥à¤® à¤¤à¤¿à¤¥à¤¿',
        'DOB',
        'dob',
      ],
      'à¤œà¤¨à¤ªà¤¦ à¤®à¥‡à¤‚ à¤¨à¤¿à¤¯à¥à¤•à¥à¤¤à¤¿': [
        'à¤œà¤¨à¤ªà¤¦ à¤®à¥‡à¤‚ à¤¨à¤¿à¤¯à¥à¤•à¥à¤¤à¤¿',
        'à¤œà¤¨à¤ªà¤¦ à¤®à¥‡à¤‚ à¤¨à¤¿à¤¯à¥à¤•à¥à¤¤à¤¿ à¤¤à¤¿à¤¥à¤¿',
        'à¤œà¤¨à¤ªà¤¦ à¤®à¥‡à¤‚ à¤¨à¤¿à¤¯à¥à¤•à¥à¤¤à¤¿ à¤•à¥€ à¤¤à¤¿à¤¥à¤¿',
        'à¤œà¤¨à¤ªà¤¦ à¤®à¥‡ à¤¨à¤¿à¤¯à¥à¤•à¥à¤¤à¤¿',
        'à¤œà¤¨à¤ªà¤¦ à¤¨à¤¿à¤¯à¥à¤•à¥à¤¤à¤¿',
        'à¤œà¤¨à¤ªà¤¦ à¤®à¥‡à¤‚ à¤¨à¤¿à¤¯à¥à¤•à¥à¤¤à¤¿ à¤¦à¤¿à¤¨à¤¾à¤‚à¤•',
      ],
      'à¤¨à¤—à¤¦ à¤ªà¥à¤°à¥‚à¤·à¥à¤•à¤¾à¤°': [
        'à¤¨à¤—à¤¦ à¤ªà¥à¤°à¥‚à¤·à¥à¤•à¤¾à¤°',
        'à¤¨à¤—à¤¦ à¤ªà¥à¤°à¤¸à¥à¤•à¤¾à¤°',
      ],
      'à¤ªà¤¦à¤•/à¤ªà¥à¤°à¥‚à¤·à¥à¤•à¤¾à¤°': [
        'à¤ªà¤¦à¤•/à¤ªà¥à¤°à¥‚à¤·à¥à¤•à¤¾à¤°',
        'à¤ªà¤¦à¤•/à¤ªà¥à¤°à¤¸à¥à¤•à¤¾à¤°',
      ],
      'à¤›à¥à¤¦à¥à¤° à¤¦à¤£à¥à¤¡': [
        'à¤›à¥à¤¦à¥à¤° à¤¦à¤£à¥à¤¡',
        'à¤•à¥à¤·à¥à¤¦à¥à¤° à¤¦à¤£à¥à¤¡',
      ],
      'à¤®0à¤†0 à¤•à¤¾ à¤¨à¤¾à¤®': [
        'à¤®0à¤†0 à¤•à¤¾ à¤¨à¤¾à¤®',
        'à¤®0à¤†0  à¤•à¤¾ à¤¨à¤¾à¤®',
        'à¤¨à¤¾à¤®',
      ],
      'à¤†à¤¦à¥‡à¤¶ à¤¸à¤‚à¤–à¥à¤¯à¤¾ à¤µ à¤¦à¤¿à¤¨à¤¾à¤‚à¤•': [
        'à¤†à¤¦à¥‡à¤¶ à¤¸à¤‚à¤–à¥à¤¯à¤¾ à¤µ à¤¦à¤¿à¤¨à¤¾à¤‚à¤•',
      ],
      'à¤ªà¤¤à¥à¤°à¤¾à¤µà¤²à¥€ à¤¸à¤‚à¤–à¥à¤¯à¤¾': [
        'à¤ªà¤¤à¥à¤°à¤¾à¤µà¤²à¥€ à¤¸à¤‚à¤–à¥à¤¯à¤¾',
      ],
      'à¤•à¤¹à¤¾à¤ à¤¸à¥‡': ['à¤•à¤¹à¤¾à¤ à¤¸à¥‡', 'à¤•à¤¹à¤¾à¤‚ à¤¸à¥‡'],
      'à¤•à¤¹à¤¾à¤ à¤•à¥‹': ['à¤•à¤¹à¤¾à¤ à¤•à¥‹', 'à¤•à¤¹à¤¾à¤‚ à¤•à¥‹'],
      'à¤à¤šà¤“à¤¬à¥€ à¤¸à¤‚à¤–à¥à¤¯à¤¾': [
        'à¤à¤šà¤“à¤¬à¥€ à¤¸à¤‚à¤–à¥à¤¯à¤¾',
        'à¤à¤š0à¤“0à¤¬à¥€0 à¤¸à¤‚à¤–à¥à¤¯à¤¾',
      ],
      'à¤…à¤¨à¥à¤¯ à¤µà¤¿à¤µà¤°à¤£': ['à¤…à¤¨à¥à¤¯ à¤µà¤¿à¤µà¤°à¤£'],
      'à¤®à¤¾à¤°à¥à¤•': [
        'à¤®à¤¾à¤°à¥à¤•',
        'Mark',
        'mark',
        'à¤¸à¥à¤¥à¤¿à¤¤à¤¿',
      ],
      'à¤®à¥‚à¤² à¤µà¥‡à¤¤à¤¨': [
        'à¤®à¥‚à¤² à¤µà¥‡à¤¤à¤¨',
        'à¤®à¥‚à¤²à¤µà¥‡à¤¤à¤¨',
        'Basic Pay',
        'basic pay',
      ],
      'à¤µà¤¾à¤°à¥à¤·à¤¿à¤• à¤µà¥‡à¤¤à¤¨ à¤µà¥ƒà¤¦à¥à¤§à¤¿ à¤®à¤¾à¤¹': [
        'à¤µà¤¾à¤°à¥à¤·à¤¿à¤• à¤µà¥‡à¤¤à¤¨ à¤µà¥ƒà¤¦à¥à¤§à¤¿ à¤®à¤¾à¤¹',
        'à¤µà¥‡à¤¤à¤¨ à¤µà¥ƒà¤¦à¥à¤§à¤¿ à¤®à¤¾à¤¹',
        'à¤µà¤¾à¤°à¥à¤·à¤¿à¤• à¤µà¥‡à¤¤à¤¨ à¤µà¥ƒà¤¦à¥à¤§à¤¿',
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
    if (val != '-' && val != 'à¤¨à¤¿à¤²') return val;
    final fallbackVal = bpRow['__index_$fallbackIndex'];
    if (fallbackVal != null && fallbackVal != '-') return fallbackVal;
    return '-';
  }

  ({String basicPay, String incrementMonth}) payForRow(
    Map<String, String> row, {
    required bool forPdf,
  }) {
    final pno = normalizeId(getValue(row, 'à¤ªà¥€à¤à¤¨à¤“'));
    var bpRecord = basicPayMap[pno];
    if (bpRecord == null && pno.length > 6) {
      bpRecord = basicPayMap[pno.substring(pno.length - 8)];
    }
    final empty = forPdf ? '-' : 'à¤¨à¤¿à¤²';
    if (bpRecord == null) {
      return (basicPay: empty, incrementMonth: empty);
    }
    var basic = getBasicPayValue(bpRecord, 'à¤®à¥‚à¤² à¤µà¥‡à¤¤à¤¨', 5);
    var inc = getBasicPayValue(
      bpRecord,
      'à¤µà¤¾à¤°à¥à¤·à¤¿à¤• à¤µà¥‡à¤¤à¤¨ à¤µà¥ƒà¤¦à¥à¤§à¤¿ à¤®à¤¾à¤¹',
      6,
    );
    if (forPdf) {
      if (basic == 'à¤¨à¤¿à¤²') basic = '-';
      if (inc == 'à¤¨à¤¿à¤²') inc = '-';
    }
    return (basicPay: basic, incrementMonth: inc);
  }

  String getJanpadNiyuktiDate(Map<String, String> row) {
    final direct = getValue(
      row,
      'à¤œà¤¨à¤ªà¤¦ à¤®à¥‡à¤‚ à¤¨à¤¿à¤¯à¥à¤•à¥à¤¤à¤¿',
    );
    if (hasValue(direct)) return direct;

    for (final entry in row.entries) {
      final key = normalizeKey(entry.key);
      final value = entry.value.trim();

      if (value.isEmpty || value == '-') continue;
      if (key.contains('à¤œà¤¨à¤ªà¤¦') &&
          key.contains('à¤¨à¤¿à¤¯à¥à¤•à¥à¤¤')) {
        return value;
      }
    }
    return '-';
  }

  bool hasValue(String value) => value.trim().isNotEmpty && value.trim() != '-';

  bool isHobMarkedOk(Map<String, String> hob) {
    final mark = getValue(hob, 'à¤®à¤¾à¤°à¥à¤•').trim().toLowerCase();
    return mark == '1' ||
        mark == 'true' ||
        mark == 'yes' ||
        mark == 'y' ||
        mark == 'âœ“' ||
        mark == 'âœ”';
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
        result.add(MapEntry(key, hasValue(value) ? value : 'à¤¨à¤¿à¤²'));
      }
    }
    return result;
  }

  List<MapEntry<String, String>> personalEntriesFor(Map<String, String> row) =>
      entriesForKeys(row, [
        'à¤ªà¤¿à¤¤à¤¾ à¤•à¤¾ à¤¨à¤¾à¤®',
        'à¤¨à¤¾à¤®à¤¿à¤¨à¥€ à¤•à¤¾ à¤¨à¤¾à¤®/à¤¸à¤®à¥à¤¬à¤¨à¥à¤§',
        'à¤œà¤¾à¤¤à¤¿',
        'à¤‰à¤ªà¤œà¤¾à¤¤à¤¿',
        'à¤—à¥ƒà¤¹ à¤œà¤¨à¤ªà¤¦',
        'à¤ªà¤¤à¤¾',
        'à¤¯à¥‹à¤—à¥à¤¯à¤¤à¤¾',
        'à¤®à¥‹à¤¬à¤¾à¤ˆà¤² à¤¨à¤‚0',
      ]);

  List<MapEntry<String, String>> payEntriesFor(
    Map<String, String> row, {
    required bool forPdf,
  }) {
    final pay = payForRow(row, forPdf: forPdf);
    return [
      MapEntry('à¤®à¥‚à¤² à¤µà¥‡à¤¤à¤¨', pay.basicPay),
      MapEntry(
        'à¤µà¤¾à¤°à¥à¤·à¤¿à¤• à¤µà¥‡à¤¤à¤¨ à¤µà¥ƒà¤¦à¥à¤§à¤¿ à¤®à¤¾à¤¹',
        pay.incrementMonth,
      ),
    ];
  }

  List<MapEntry<String, String>> serviceEntriesFor(Map<String, String> row) =>
      entriesForKeys(row, [
        'à¤…à¤­à¤¿à¤¯à¥‹à¤—',
        'à¤œà¤¨à¤ªà¤¦ à¤®à¥‡à¤‚ à¤¨à¤¿à¤¯à¥à¤•à¥à¤¤à¤¿',
        'à¤°à¤¿à¤®à¤¾à¤°à¥à¤•',
        'à¤²à¤˜à¥ à¤¦à¤£à¥à¤¡',
        'à¤›à¥à¤¦à¥à¤° à¤¦à¤£à¥à¤¡',
        'à¤¸à¤¤à¥à¤¯à¤¨à¤¿à¤·à¥à¤ à¤¾',
        'à¤¨à¤—à¤¦ à¤ªà¥à¤°à¥‚à¤·à¥à¤•à¤¾à¤°',
        'à¤—à¥à¤¡ à¤à¤¨à¥à¤Ÿà¥à¤°à¥€',
        'à¤ªà¤¦à¤•/à¤ªà¥à¤°à¥‚à¤·à¥à¤•à¤¾à¤°',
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

    final csvRows = const CsvToListConverter(
      shouldParseNumbers: false,
    ).convert(utf8.decode(response.bodyBytes));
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
        final pno = normalizeId(getValue(t, 'à¤ªà¥€à¤à¤¨à¤“'));
        if (pno.isNotEmpty) {
          tempTransferMap.putIfAbsent(pno, () => []).add(t);
        }
      }

      final tempHobMap = <String, List<Map<String, String>>>{};
      for (final h in tempHobs) {
        final pno = normalizeId(getValue(h, 'à¤ªà¥€à¤à¤¨à¤“'));
        if (pno.isNotEmpty) {
          tempHobMap.putIfAbsent(pno, () => []).add(h);
        }
      }

      final tempBasicPayMap = <String, Map<String, String>>{};
      for (final bp in basicPay) {
        String pno = normalizeId(getValue(bp, 'à¤ªà¥€à¤à¤¨à¤“'));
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
        'à¤ªà¥€à¤à¤¨à¤“',
      ).replaceAll(RegExp(r'\s+'), '').toLowerCase();
      final batch = getValue(
        record,
        'à¤¬à¥ˆà¤œ à¤¨à¤‚0',
      ).replaceAll(RegExp(r'\s+'), '').toLowerCase();
      final name = getValue(record, 'à¤¨à¤¾à¤®').toLowerCase();
      final post = getValue(record, 'à¤ªà¤¦').toLowerCase();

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
    final pno = normalizeId(getValue(row, 'à¤ªà¥€à¤à¤¨à¤“'));
    return transferMap[pno] ?? [];
  }

  List<Map<String, String>> matchingHobRows(Map<String, String> row) {
    final pno = normalizeId(getValue(row, 'à¤ªà¥€à¤à¤¨à¤“'));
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
                'à¤²à¥‹à¤¡ à¤•à¤°à¤¨à¥‡ à¤®à¥‡à¤‚ à¤¤à¥à¤°à¥à¤Ÿà¤¿: $errorMessage',
                style: const TextStyle(color: Colors.red),
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: loadData,
                icon: const Icon(Icons.refresh),
                label: const Text(
                  'à¤ªà¥à¤¨à¤ƒ à¤ªà¥à¤°à¤¯à¤¾à¤¸ à¤•à¤°à¥‡à¤‚',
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
                            ? 'à¤¦à¤°à¥à¤œ à¤µà¤¿à¤µà¤°à¤£ à¤¸à¥‡ à¤•à¥‹à¤ˆ à¤°à¤¿à¤•à¥‰à¤°à¥à¤¡ à¤¨à¤¹à¥€à¤‚ à¤®à¤¿à¤²à¤¾'
                            : 'à¤¸à¤°à¥à¤š à¤¬à¥‰à¤•à¥à¤¸ à¤®à¥‡à¤‚ à¤¨à¤¾à¤®, PNO à¤¯à¤¾ à¤¬à¥ˆà¤œ à¤¨à¤‚à¤¬à¤° à¤¡à¤¾à¤²à¥‡à¤‚',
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
        'à¤®à¥0à¤†0à¤¨à¤¾0à¤ªà¥0 à¤µà¤¿à¤µà¤°à¤£ à¤œà¤¨à¤ªà¤¦ à¤¬à¤°à¥‡à¤²à¥€',
        style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 0.8),
      ),
      actions: [
        TextButton.icon(
          onPressed: selectedRecord == null ? null : _browserPrint,
          icon: const Icon(Icons.local_printshop_outlined, size: 20),
          label: const Text('à¤ªà¥à¤°à¤¿à¤‚à¤Ÿ'),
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
                  'PNO, à¤¬à¥ˆà¤œ à¤¨à¤‚0 à¤¯à¤¾ à¤¨à¤¾à¤® à¤¦à¤°à¥à¤œ à¤•à¤°à¥‡à¤‚ (à¤œà¥ˆà¤¸à¥‡: 1095 à¤¯à¤¾ à¤…à¤®à¤¿à¤¤)...',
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
                'à¤–à¥‹à¤œà¥‡à¤‚',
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
              'à¤®à¤¿à¤²à¥‡-à¤œà¥à¤²à¤¤à¥‡ à¤ªà¤°à¤¿à¤£à¤¾à¤® (${searchResults.length}) - à¤•à¤¿à¤¸à¥€ à¤à¤• à¤•à¥‹ à¤šà¥à¤¨à¥‡à¤‚:',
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
                final pnoStr = getValue(record, 'à¤ªà¥€à¤à¤¨à¤“');
                final badgeStr = getValue(record, 'à¤¬à¥ˆà¤œ à¤¨à¤‚0');
                final displayText =
                    '${getValue(record, 'à¤¨à¤¾à¤®')} (PNO: $pnoStr | à¤¬à¥ˆà¤œ: $badgeStr)';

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
        title: 'à¤µà¥‡à¤¤à¤¨ à¤µà¤¿à¤µà¤°à¤£',
        icon: Icons.account_balance_wallet,
        color: const Color(0xFFE11D48),
        entries: payEntries,
        forPrint: forPrint,
      ),
      SizedBox(height: gap),
      buildInfoGrid(
        title:
            'à¤¸à¥‡à¤µà¤¾ / à¤ªà¥à¤°à¤¸à¥à¤•à¤¾à¤° / à¤¦à¤£à¥à¤¡ à¤µà¤¿à¤µà¤°à¤£',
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
                'à¤ªà¥à¤°à¤¿à¤‚à¤Ÿ à¤•à¤°à¥‡à¤‚',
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
    final jaati = getValue(row, 'à¤œà¤¾à¤¤à¤¿');
    final upjaati = getValue(row, 'à¤‰à¤ªà¤œà¤¾à¤¤à¤¿');
    final jaatiDisplay = [jaati, upjaati].where((v) => hasValue(v)).join(' / ');

    return [
      dashboardMiniCard(
        'à¤¬à¥ˆà¤œ à¤¨à¤‚0',
        getValue(row, 'à¤¬à¥ˆà¤œ à¤¨à¤‚0'),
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
        'à¤ªà¤¿à¤¤à¤¾ à¤•à¤¾ à¤¨à¤¾à¤®',
        getValue(row, 'à¤ªà¤¿à¤¤à¤¾ à¤•à¤¾ à¤¨à¤¾à¤®'),
        Icons.family_restroom,
        const Color(0xFF0369A1),
        forPrint: forPrint,
      ),
      dashboardMiniCard(
        'à¤œà¤¾à¤¤à¤¿ / à¤‰à¤ªà¤œà¤¾à¤¤à¤¿',
        jaatiDisplay.isNotEmpty ? jaatiDisplay : '-',
        Icons.groups,
        const Color(0xFF7C3AED),
        forPrint: forPrint,
      ),
      dashboardMiniCard(
        'à¤œà¤¨à¥à¤®à¤¤à¤¿à¤¥à¤¿',
        getValue(row, 'à¤œà¤¨à¥à¤®à¤¤à¤¿à¤¥à¤¿'),
        Icons.cake,
        const Color(0xFFF59E0B),
        forPrint: forPrint,
      ),
      dashboardMiniCard(
        'à¤­à¤°à¥à¤¤à¥€ à¤¤à¤¿à¤¥à¤¿',
        getValue(row, 'à¤­à¤°à¥à¤¤à¥€ à¤¤à¤¿à¤¥à¤¿'),
        Icons.event_available,
        const Color(0xFF06B6D4),
        forPrint: forPrint,
      ),
      dashboardMiniCard(
        'à¤ªà¤¦à¥‹à¤¨à¥à¤¨à¤¤à¤¿ à¤¤à¤¿à¤¥à¤¿',
        getValue(row, 'à¤®à¥0à¤†0 à¤ªà¤¦à¥‹à¤¨à¥à¤¨à¤¤à¤¿'),
        Icons.trending_up,
        const Color(0xFFEC4899),
        forPrint: forPrint,
      ),
      dashboardMiniCard(
        'à¤œà¤¨à¤ªà¤¦ à¤¨à¤¿à¤¯à¥à¤•à¥à¤¤à¤¿ à¤¤à¤¿à¤¥à¤¿',
        getJanpadNiyuktiDate(row),
        Icons.location_city,
        const Color(0xFF14B8A6),
        forPrint: forPrint,
      ),
      dashboardMiniCard(
        'à¤—à¥ƒà¤¹ à¤œà¤¨à¤ªà¤¦',
        getValue(row, 'à¤—à¥ƒà¤¹ à¤œà¤¨à¤ªà¤¦'),
        Icons.location_on,
        const Color(0xFFEF4444),
        forPrint: forPrint,
      ),
      dashboardMiniCard(
        'à¤ªà¤¤à¤¾',
        getValue(row, 'à¤ªà¤¤à¤¾'),
        Icons.home,
        const Color(0xFF92400E),
        forPrint: forPrint,
        wide: true,
      ),
      dashboardMiniCard(
        'à¤¯à¥‹à¤—à¥à¤¯à¤¤à¤¾',
        getValue(row, 'à¤¯à¥‹à¤—à¥à¤¯à¤¤à¤¾'),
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
                      getValue(row, 'à¤¨à¤¾à¤®'),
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
                      '${getValue(row, 'à¤ªà¤¦')}  |  PNO: ${getValue(row, 'à¤ªà¥€à¤à¤¨à¤“')}',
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
      getValue(row, 'à¤ªà¥‚à¤°à¥à¤µ à¤¨à¤¿à¤¯à¥à¤•à¥à¤¤à¤¿à¤¯à¤¾à¤'),
    );
    final fromDates = splitLines(getValue(row, 'à¤•à¤¬ à¤¸à¥‡'));
    final toDates = splitLines(getValue(row, 'à¤•à¤¬ à¤¤à¤•'));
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
            'à¤ªà¥‚à¤°à¥à¤µ à¤¨à¤¿à¤¯à¥à¤•à¥à¤¤à¤¿ à¤µà¤¿à¤µà¤°à¤£',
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
                    'à¤ªà¥‚à¤°à¥à¤µ à¤¨à¤¿à¤¯à¥à¤•à¥à¤¤à¤¿à¤¯à¤¾à¤',
                  ),
                ),
                DataColumn(label: Text('à¤•à¤¬ à¤¸à¥‡')),
                DataColumn(label: Text('à¤•à¤¬ à¤¤à¤•')),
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
            'à¤¸à¥à¤¥à¤¾à¤¨à¤¾à¤¨à¥à¤¤à¤°à¤£ à¤µà¤¿à¤µà¤°à¤£',
            Icons.swap_horiz,
            const Color(0xFFEA580C),
            forPrint: forPrint,
          ),
          SizedBox(height: forPrint ? 5 : 10),
          if (transfers.isEmpty)
            Text(
              'à¤‡à¤¸ PNO à¤ªà¤° à¤•à¥‹à¤ˆ à¤¸à¥à¤¥à¤¾à¤¨à¤¾à¤¨à¥à¤¤à¤°à¤£ à¤µà¤¿à¤µà¤°à¤£ à¤¨à¤¹à¥€à¤‚ à¤®à¤¿à¤²à¤¾',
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
                      'à¤†à¤¦à¥‡à¤¶ à¤¸à¤‚à¤–à¥à¤¯à¤¾ à¤µ à¤¦à¤¿à¤¨à¤¾à¤‚à¤•',
                    ),
                  ),
                  DataColumn(
                    label: Text('à¤ªà¤¤à¥à¤°à¤¾à¤µà¤²à¥€ à¤¸à¤‚à¤–à¥à¤¯à¤¾'),
                  ),
                  DataColumn(label: Text('à¤•à¤¹à¤¾à¤ à¤¸à¥‡')),
                  DataColumn(label: Text('à¤•à¤¹à¤¾à¤ à¤•à¥‹')),
                  DataColumn(label: Text('à¤…à¤¨à¥à¤¯ à¤µà¤¿à¤µà¤°à¤£')),
                ],
                rows: [
                  for (final transfer in transfers)
                    DataRow(
                      cells: [
                        oneLineCell(
                          getValue(
                            transfer,
                            'à¤†à¤¦à¥‡à¤¶ à¤¸à¤‚à¤–à¥à¤¯à¤¾ à¤µ à¤¦à¤¿à¤¨à¤¾à¤‚à¤•',
                          ),
                          360,
                        ),
                        oneLineCell(
                          getValue(
                            transfer,
                            'à¤ªà¤¤à¥à¤°à¤¾à¤µà¤²à¥€ à¤¸à¤‚à¤–à¥à¤¯à¤¾',
                          ),
                          110,
                        ),
                        oneLineCell(
                          getValue(transfer, 'à¤•à¤¹à¤¾à¤ à¤¸à¥‡'),
                          130,
                        ),
                        oneLineCell(
                          getValue(transfer, 'à¤•à¤¹à¤¾à¤ à¤•à¥‹'),
                          170,
                        ),
                        oneLineCell(
                          getValue(transfer, 'à¤…à¤¨à¥à¤¯ à¤µà¤¿à¤µà¤°à¤£'),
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
            'HOB 2025 / HOB 2026 à¤µà¤¿à¤µà¤°à¤£',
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
                DataColumn(label: Text('à¤®à¤¾à¤°à¥à¤•')),
                DataColumn(label: Text('à¤¶à¥€à¤Ÿ')),
                DataColumn(label: Text('à¤à¤šà¤“à¤¬à¥€ à¤¸à¤‚à¤–à¥à¤¯à¤¾')),
                DataColumn(label: Text('à¤¦à¤¿à¤¨à¤¾à¤‚à¤•')),
                DataColumn(label: Text('à¤µà¤¿à¤µà¤°à¤£')),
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
                        getValue(hob, 'à¤à¤šà¤“à¤¬à¥€ à¤¸à¤‚à¤–à¥à¤¯à¤¾'),
                        95,
                      ),
                      oneLineCell(getValue(hob, 'à¤¦à¤¿à¤¨à¤¾à¤‚à¤•'), 95),
                      oneLineCell(getValue(hob, 'à¤µà¤¿à¤µà¤°à¤£'), 610),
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
            'HOB 2025 / HOB 2026 à¤µà¤¿à¤µà¤°à¤£',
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
                'à¤‡à¤¸ PNO à¤ªà¤° à¤•à¥‹à¤ˆ HOB à¤µà¤¿à¤µà¤°à¤£ à¤¨à¤¹à¥€à¤‚ à¤®à¤¿à¤²à¤¾',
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
