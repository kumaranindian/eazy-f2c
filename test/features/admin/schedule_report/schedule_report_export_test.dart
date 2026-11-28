import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:f2c/core/shared/utils/xlsx_writer.dart';
import 'package:f2c/features/admin/services/schedule_report_calculator.dart';
import 'package:f2c/features/admin/services/schedule_report_export.dart';
import 'package:f2c/features/customer/models/order_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xml/xml.dart';

import 'schedule_report_test_helpers.dart';

ScheduleReportView _view() {
  final orders = [
    reportOrder(
      'o1',
      [reportItem('p1', quantity: 1.8, packedQuantity: 1.8)],
      status: OrderStatus.delivered,
      customerName: 'Ravi, "R" & Co',
    ),
    reportOrder('o2', [reportItem('p2', quantity: 3, unit: '250g')]),
  ];
  final lines = ScheduleReportCalculator.buildLines(orders, {
    'o1': reportBill('o1', [
      billLine('p1', ordered: 2, reason: '=HYPERLINK("x")'),
    ]),
  });
  return ScheduleReportView(lines);
}

String _part(Archive archive, String name) =>
    utf8.decode(archive.findFile(name)!.content as List<int>);

void main() {
  group('CSV', () {
    test('item-wise CSV has BOM, header, rows and a totals row', () {
      final bytes = ScheduleReportExport.csv(ScheduleReportTab.items, _view());
      expect(bytes.sublist(0, 3), [0xEF, 0xBB, 0xBF]); // UTF-8 BOM
      final text = utf8.decode(bytes.sublist(3));
      final rows = text.trim().split('\n');
      expect(rows.first, startsWith('Delivery Date,Schedule,Product'));
      expect(rows, hasLength(4)); // header + 2 items + total
      expect(rows.last, startsWith('Total'));
      final p1 = rows.firstWhere((r) => r.contains('Product p1'));
      // ordered 2, packed 1.8, out 0, delivered 1.8, short 0.2, balance 0.2
      expect(p1, contains(',1,2,1.8,0,1.8,0.2,0.2,90,0,200,180'));
      expect(p1, startsWith('10-Nov-2026,Morning Veg,Product p1'));
    });

    test('order lines CSV quotes text and neutralises formulas', () {
      final text = utf8.decode(
        ScheduleReportExport.csv(ScheduleReportTab.orderLines, _view()),
      );
      expect(text, contains('"Ravi, ""R"" & Co"'));
      expect(text, contains('"\'=HYPERLINK(""x"")"'));
      expect(text, isNot(contains(',=HYPERLINK')));
    });

    test('every tab exports', () {
      for (final tab in ScheduleReportTab.values) {
        expect(
          ScheduleReportExport.csv(tab, _view()).length,
          greaterThan(10),
          reason: tab.name,
        );
      }
    });
  });

  group('Excel', () {
    test('workbook is a valid xlsx with a sheet per view plus info', () {
      final bytes = ScheduleReportExport.workbook(
        _view(),
        filterSummary: const [MapEntry('Hub', 'All')],
        generatedAt: DateTime(2026, 11, 28, 9),
      );
      final archive = ZipDecoder().decodeBytes(bytes);
      for (final name in [
        '[Content_Types].xml',
        '_rels/.rels',
        'xl/workbook.xml',
        'xl/_rels/workbook.xml.rels',
        'xl/styles.xml',
        for (var i = 1; i <= 5; i++) 'xl/worksheets/sheet$i.xml',
      ]) {
        expect(archive.findFile(name), isNotNull, reason: name);
        // Every part must be well-formed XML or Excel refuses the file.
        XmlDocument.parse(_part(archive, name));
      }
      final workbook = XmlDocument.parse(_part(archive, 'xl/workbook.xml'));
      expect(
        workbook.findAllElements('sheet').map((e) => e.getAttribute('name')),
        [
          'Schedule Summary',
          'Item-wise',
          'Farmer-wise',
          'Order Lines',
          'Report Info',
        ],
      );
      final orderLines = _part(archive, 'xl/worksheets/sheet4.xml');
      expect(orderLines, contains('Ravi, &quot;R&quot; &amp; Co'));
      // Dates are real Excel dates (serial 46336 = 10 Nov 2026).
      expect(orderLines, contains('<c r="A2" s="2"><v>46336</v></c>'));
    });
  });

  group('XlsxWriter', () {
    test('column names', () {
      expect(XlsxWriter.columnName(0), 'A');
      expect(XlsxWriter.columnName(25), 'Z');
      expect(XlsxWriter.columnName(26), 'AA');
      expect(XlsxWriter.columnName(701), 'ZZ');
    });

    test('sheet names are sanitised and de-duplicated', () {
      final bytes = XlsxWriter.build([
        XlsxSheet(name: 'A/B', headers: const ['x'], rows: const []),
        XlsxSheet(name: 'a b', headers: const ['x'], rows: const []),
        XlsxSheet(name: 'x' * 40, headers: const ['x'], rows: const []),
      ]);
      final workbook = XmlDocument.parse(
        _part(ZipDecoder().decodeBytes(bytes), 'xl/workbook.xml'),
      );
      final names = workbook
          .findAllElements('sheet')
          .map((e) => e.getAttribute('name'))
          .toList();
      expect(names, ['A B', 'a b (2)', 'x' * 31]);
    });

    test('control characters are dropped from text', () {
      expect(XlsxWriter.escape('a\u0001b<c>'), 'ab&lt;c&gt;');
    });
  });
}
