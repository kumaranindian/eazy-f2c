import 'dart:typed_data';

import 'package:archive/archive.dart';

/// One worksheet. Cells may be `String`, `num`, `DateTime` (written as a
/// date) or `null` (empty).
class XlsxSheet {
  XlsxSheet({
    required String name,
    required this.headers,
    required this.rows,
    this.footer,
    this.columnWidths,
  }) : name = _safeSheetName(name);

  final String name;
  final List<String> headers;
  final List<List<Object?>> rows;

  /// Optional bold totals row after [rows].
  final List<Object?>? footer;

  /// Width per column in characters; defaults to a width fitted to content.
  final List<double>? columnWidths;

  static String _safeSheetName(String name) {
    final cleaned = name.replaceAll(RegExp(r'[\[\]:*?/\\]'), ' ').trim();
    final safe = cleaned.isEmpty ? 'Sheet' : cleaned;
    return safe.length > 31 ? safe.substring(0, 31) : safe;
  }
}

/// Minimal Office Open XML (.xlsx) writer: inline strings, numbers, dates,
/// a bold header row frozen at the top, an auto-filter and column widths.
/// No external dependency beyond `archive`, which the app already uses.
class XlsxWriter {
  const XlsxWriter._();

  // Style indexes in styles.xml cellXfs.
  static const _styleHeader = 1;
  static const _styleDate = 2;
  static const _styleBold = 3;

  static Uint8List build(List<XlsxSheet> sheets) {
    if (sheets.isEmpty) {
      throw ArgumentError('An xlsx workbook needs at least one sheet.');
    }
    final names = <String>{};
    final uniqueSheets = <XlsxSheet>[];
    for (final sheet in sheets) {
      var name = sheet.name;
      var n = 2;
      while (!names.add(name.toLowerCase())) {
        final suffix = ' ($n)';
        final base = sheet.name.length + suffix.length > 31
            ? sheet.name.substring(0, 31 - suffix.length)
            : sheet.name;
        name = '$base$suffix';
        n++;
      }
      uniqueSheets.add(
        XlsxSheet(
          name: name,
          headers: sheet.headers,
          rows: sheet.rows,
          footer: sheet.footer,
          columnWidths: sheet.columnWidths,
        ),
      );
    }

    final archive = Archive()
      ..add(ArchiveFile.string('[Content_Types].xml', _contentTypes(uniqueSheets.length)))
      ..add(ArchiveFile.string('_rels/.rels', _rootRels))
      ..add(ArchiveFile.string('xl/workbook.xml', _workbook(uniqueSheets)))
      ..add(
        ArchiveFile.string(
          'xl/_rels/workbook.xml.rels',
          _workbookRels(uniqueSheets.length),
        ),
      )
      ..add(ArchiveFile.string('xl/styles.xml', _styles));
    for (var i = 0; i < uniqueSheets.length; i++) {
      archive.add(
        ArchiveFile.string(
          'xl/worksheets/sheet${i + 1}.xml',
          _sheet(uniqueSheets[i]),
        ),
      );
    }
    return ZipEncoder().encodeBytes(archive);
  }

  static String escape(String value) {
    final buffer = StringBuffer();
    for (final rune in value.runes) {
      // Control characters other than tab/newline/CR are invalid in XML.
      if (rune < 0x20 && rune != 0x09 && rune != 0x0A && rune != 0x0D) {
        continue;
      }
      switch (rune) {
        case 0x26:
          buffer.write('&amp;');
        case 0x3C:
          buffer.write('&lt;');
        case 0x3E:
          buffer.write('&gt;');
        case 0x22:
          buffer.write('&quot;');
        default:
          buffer.writeCharCode(rune);
      }
    }
    return buffer.toString();
  }

  /// 0 -> A, 25 -> Z, 26 -> AA.
  static String columnName(int index) {
    var n = index + 1;
    var name = '';
    while (n > 0) {
      final rem = (n - 1) % 26;
      name = String.fromCharCode(65 + rem) + name;
      n = (n - 1) ~/ 26;
    }
    return name;
  }

  /// Excel serial date (days since 1899-12-30), date part only.
  static int _excelDate(DateTime d) =>
      DateTime.utc(d.year, d.month, d.day)
          .difference(DateTime.utc(1899, 12, 30))
          .inDays;

  static String _cell(String ref, Object? value, {int? style}) {
    final s = style == null ? '' : ' s="$style"';
    if (value == null) return style == null ? '' : '<c r="$ref"$s/>';
    if (value is num) {
      if (value.isNaN || value.isInfinite) return '';
      return '<c r="$ref"$s><v>$value</v></c>';
    }
    if (value is DateTime) {
      return '<c r="$ref" s="$_styleDate"><v>${_excelDate(value)}</v></c>';
    }
    final text = escape(value.toString());
    return '<c r="$ref" t="inlineStr"$s><is><t xml:space="preserve">$text</t></is></c>';
  }

  static String _row(int rowNumber, List<Object?> values, {int? style}) {
    final cells = StringBuffer();
    for (var c = 0; c < values.length; c++) {
      cells.write(_cell('${columnName(c)}$rowNumber', values[c], style: style));
    }
    return '<row r="$rowNumber">$cells</row>';
  }

  static List<double> _widths(XlsxSheet sheet) {
    if (sheet.columnWidths != null) return sheet.columnWidths!;
    final widths = [for (final h in sheet.headers) h.length.toDouble()];
    for (final row in sheet.rows.take(500)) {
      for (var c = 0; c < row.length && c < widths.length; c++) {
        final v = row[c];
        final len = v is DateTime ? 11 : (v?.toString().length ?? 0);
        if (len > widths[c]) widths[c] = len.toDouble();
      }
    }
    return [for (final w in widths) (w + 2).clamp(8, 50).toDouble()];
  }

  static String _sheet(XlsxSheet sheet) {
    final widths = _widths(sheet);
    final cols = StringBuffer('<cols>');
    for (var c = 0; c < widths.length; c++) {
      cols.write('<col min="${c + 1}" max="${c + 1}" width="${widths[c]}" customWidth="1"/>');
    }
    cols.write('</cols>');

    final data = StringBuffer()
      ..write(_row(1, sheet.headers, style: _styleHeader));
    var r = 2;
    for (final row in sheet.rows) {
      data.write(_row(r++, row));
    }
    if (sheet.footer != null) {
      data.write(_row(r++, sheet.footer!, style: _styleBold));
    }
    final lastCol = columnName(
      (sheet.headers.isEmpty ? 1 : sheet.headers.length) - 1,
    );
    final filterRef = 'A1:$lastCol${sheet.rows.length + 1}';

    return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
        '<sheetViews><sheetView workbookViewId="0">'
        '<pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" state="frozen"/>'
        '</sheetView></sheetViews>'
        '$cols'
        '<sheetData>$data</sheetData>'
        '${sheet.headers.isEmpty ? '' : '<autoFilter ref="$filterRef"/>'}'
        '</worksheet>';
  }

  static String _contentTypes(int sheetCount) {
    final sheets = StringBuffer();
    for (var i = 1; i <= sheetCount; i++) {
      sheets.write(
        '<Override PartName="/xl/worksheets/sheet$i.xml" '
        'ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>',
      );
    }
    return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
        '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
        '<Default Extension="xml" ContentType="application/xml"/>'
        '<Override PartName="/xl/workbook.xml" '
        'ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
        '<Override PartName="/xl/styles.xml" '
        'ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>'
        '$sheets'
        '</Types>';
  }

  static const _rootRels =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" '
      'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" '
      'Target="xl/workbook.xml"/>'
      '</Relationships>';

  static String _workbook(List<XlsxSheet> sheets) {
    final entries = StringBuffer();
    for (var i = 0; i < sheets.length; i++) {
      entries.write(
        '<sheet name="${escape(sheets[i].name)}" sheetId="${i + 1}" r:id="rId${i + 1}"/>',
      );
    }
    final filters = StringBuffer();
    for (var i = 0; i < sheets.length; i++) {
      final s = sheets[i];
      if (s.headers.isEmpty) continue;
      final lastCol = columnName(s.headers.length - 1);
      final quoted = "'${s.name.replaceAll("'", "''")}'";
      filters.write(
        '<definedName name="_xlnm._FilterDatabase" localSheetId="$i" hidden="1">'
        '${escape(quoted)}!\$A\$1:\$$lastCol\$${s.rows.length + 1}</definedName>',
      );
    }
    return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
        'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
        '<sheets>$entries</sheets>'
        '${filters.isEmpty ? '' : '<definedNames>$filters</definedNames>'}'
        '</workbook>';
  }

  static String _workbookRels(int sheetCount) {
    final rels = StringBuffer();
    for (var i = 1; i <= sheetCount; i++) {
      rels.write(
        '<Relationship Id="rId$i" '
        'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" '
        'Target="worksheets/sheet$i.xml"/>',
      );
    }
    rels.write(
      '<Relationship Id="rId${sheetCount + 1}" '
      'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" '
      'Target="styles.xml"/>',
    );
    return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '$rels</Relationships>';
  }

  static const _styles =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
      '<numFmts count="1"><numFmt numFmtId="164" formatCode="dd-mmm-yyyy"/></numFmts>'
      '<fonts count="2">'
      '<font><sz val="11"/><name val="Calibri"/></font>'
      '<font><b/><sz val="11"/><name val="Calibri"/></font>'
      '</fonts>'
      '<fills count="3">'
      '<fill><patternFill patternType="none"/></fill>'
      '<fill><patternFill patternType="gray125"/></fill>'
      '<fill><patternFill patternType="solid"><fgColor rgb="FFE8F0FE"/><bgColor indexed="64"/></patternFill></fill>'
      '</fills>'
      '<borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>'
      '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
      '<cellXfs count="4">'
      '<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>'
      '<xf numFmtId="0" fontId="1" fillId="2" borderId="0" xfId="0" applyFont="1" applyFill="1"/>'
      '<xf numFmtId="164" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>'
      '<xf numFmtId="0" fontId="1" fillId="0" borderId="0" xfId="0" applyFont="1"/>'
      '</cellXfs>'
      '<cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles>'
      '</styleSheet>';
}
