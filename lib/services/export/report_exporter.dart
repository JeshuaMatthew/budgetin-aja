import 'dart:convert';
import 'dart:typed_data';
import '../../core/utils/format.dart';
import '../../data/app_database.dart';

class ReportExporter {
  ReportExporter._();

  static String _csvCell(String raw) {
    final needsQuote = raw.contains(',') || raw.contains('"') || raw.contains('\n');
    if (!needsQuote) return raw;
    return '"${raw.replaceAll('"', '""')}"';
  }

  static String _pdfEscape(String raw) {
    // Strip non-Latin1 characters cleanly for Type1 Helvetica PDF strings
    final ascii = raw.runes.map((r) => (r >= 32 && r <= 126) ? String.fromCharCode(r) : ' ').join();
    return ascii
        .replaceAll(r'\', r'\\')
        .replaceAll('(', r'\(')
        .replaceAll(')', r'\)');
  }

  static String _truncate(String s, int maxLen) {
    if (s.length <= maxLen) return s;
    return '${s.substring(0, maxLen - 3)}...';
  }

  static String toCsv({
    required List<TransactionModel> transactions,
    required Map<int, CategoryModel> categoryById,
    required Map<int, String> accountNames,
  }) {
    final lines = <String>['Tanggal,Tipe,Kategori,Akun,Nominal,Catatan'];
    final sorted = [...transactions]
      ..sort((a, b) => b.transactionDate.compareTo(a.transactionDate));

    for (final t in sorted) {
      final date = Format.date(t.transactionDate);
      final type = t.type == TxType.income ? 'Pemasukan' : 'Pengeluaran';
      final category = categoryById[t.categoryId]?.name ?? 'Lainnya';
      final account = accountNames[t.accountId] ?? 'Akun';
      final note = (t.description ?? '').replaceAll('\n', ' ').trim();
      lines.add(
        '${_csvCell(date)},${_csvCell(type)},${_csvCell(category)},${_csvCell(account)},${t.amount},${_csvCell(note)}',
      );
    }
    return '${lines.join('\n')}\n';
  }

  static String toJson({
    required String userName,
    required List<TransactionModel> transactions,
    required Map<int, CategoryModel> categoryById,
    required Map<int, String> accountNames,
    DateTime? exportedAt,
  }) {
    final now = exportedAt ?? DateTime.now();
    var totalIncome = 0;
    var totalExpense = 0;
    final sorted = [...transactions]
      ..sort((a, b) => b.transactionDate.compareTo(a.transactionDate));

    final rows = sorted.map((t) {
      if (t.type == TxType.income) {
        totalIncome += t.amount;
      } else {
        totalExpense += t.amount;
      }
      return {
        'id': t.id,
        'date': t.transactionDate.toIso8601String(),
        'type': t.type,
        'category': categoryById[t.categoryId]?.name ?? 'Lainnya',
        'account': accountNames[t.accountId] ?? 'Akun',
        'amount': t.amount,
        'description': t.description,
      };
    }).toList();

    return const JsonEncoder.withIndent('  ').convert({
      'app': 'Budgetin Aja',
      'user': userName,
      'exportedAt': now.toIso8601String(),
      'summary': {
        'totalIncome': totalIncome,
        'totalExpense': totalExpense,
        'netCashFlow': totalIncome - totalExpense,
        'transactionCount': sorted.length,
      },
      'transactions': rows,
    });
  }

  /// Generates a valid multi-page A4 PDF-1.4 report in pure Dart.
  static Uint8List toPdfBytes({
    required String userName,
    required List<TransactionModel> transactions,
    required Map<int, CategoryModel> categoryById,
    required Map<int, String> accountNames,
    DateTime? exportedAt,
  }) {
    final now = exportedAt ?? DateTime.now();
    final sorted = [...transactions]
      ..sort((a, b) => b.transactionDate.compareTo(a.transactionDate));

    var totalIncome = 0;
    var totalExpense = 0;
    for (final t in sorted) {
      if (t.type == TxType.income) {
        totalIncome += t.amount;
      } else {
        totalExpense += t.amount;
      }
    }
    final netCashFlow = totalIncome - totalExpense;

    final pageStreams = <String>[];
    const int firstPageRows = 22;
    const int nextPageRows = 32;

    final chunks = <List<TransactionModel>>[];
    if (sorted.isEmpty) {
      chunks.add(const []);
    } else {
      chunks.add(sorted.take(firstPageRows).toList());
      var offset = firstPageRows;
      while (offset < sorted.length) {
        chunks.add(sorted.skip(offset).take(nextPageRows).toList());
        offset += nextPageRows;
      }
    }

    for (var p = 0; p < chunks.length; p++) {
      final buf = StringBuffer();
      void textLine(double x, double y, int size, String text, {bool bold = false}) {
        buf.writeln('BT');
        buf.writeln('${bold ? '/F2' : '/F1'} $size Tf');
        buf.writeln('1 0 0 1 ${x.toStringAsFixed(1)} ${y.toStringAsFixed(1)} Tm');
        buf.writeln('(${_pdfEscape(text)}) Tj');
        buf.writeln('ET');
      }

      if (p == 0) {
        // Header banner
        buf.writeln('0.12 0.44 0.92 rg');
        buf.writeln('36 748 523 64 re f');
        buf.writeln('1 1 1 rg');
        textLine(50, 788, 18, 'Budgetin Aja - Laporan Keuangan', bold: true);
        textLine(
          50,
          766,
          10,
          'Pengguna: ${_truncate(userName, 40)}  |  Diekspor: ${Format.date(now)} ${Format.time(now)}',
        );

        // Summary panel
        buf.writeln('0.96 0.97 0.99 rg');
        buf.writeln('36 664 523 72 re f');
        buf.writeln('0.85 0.88 0.93 RG 0.8 w');
        buf.writeln('36 664 523 72 re S');
        buf.writeln('0.08 0.11 0.16 rg');
        textLine(50, 716, 11, 'Ringkasan Arus Kas', bold: true);
        textLine(50, 696, 10, 'Total Pemasukan : ${Format.rupiah(totalIncome)}');
        textLine(310, 696, 10, 'Total Pengeluaran : ${Format.rupiah(totalExpense)}');
        textLine(50, 678, 10, 'Arus Kas Bersih : ${Format.rupiah(netCashFlow)}', bold: true);
        textLine(310, 678, 10, 'Jumlah Transaksi  : ${sorted.length}');

        // Table header
        var y = 636.0;
        buf.writeln('0.92 0.94 0.97 rg');
        buf.writeln('36 ${y - 6} 523 22 re f');
        buf.writeln('0.12 0.16 0.22 rg');
        textLine(42, y, 9, 'Tanggal', bold: true);
        textLine(112, y, 9, 'Tipe', bold: true);
        textLine(178, y, 9, 'Kategori', bold: true);
        textLine(258, y, 9, 'Akun', bold: true);
        textLine(326, y, 9, 'Nominal', bold: true);
        textLine(416, y, 9, 'Catatan', bold: true);

        y -= 24;
        for (final t in chunks[p]) {
          final cat = categoryById[t.categoryId]?.name ?? 'Lainnya';
          final acc = accountNames[t.accountId] ?? 'Akun';
          final typeLabel = t.type == TxType.income ? 'Masuk' : 'Keluar';
          final note = (t.description ?? '-').replaceAll('\n', ' ').trim();
          textLine(42, y, 8, _truncate(Format.date(t.transactionDate), 12));
          textLine(112, y, 8, typeLabel);
          textLine(178, y, 8, _truncate(cat, 14));
          textLine(258, y, 8, _truncate(acc, 11));
          textLine(326, y, 8, _truncate(Format.rupiah(t.amount), 15), bold: true);
          textLine(416, y, 8, _truncate(note.isEmpty ? '-' : note, 24));
          buf.writeln('0.90 0.92 0.95 RG 0.4 w 36 ${y - 6} m 559 ${y - 6} l S');
          y -= 21;
        }
      } else {
        buf.writeln('0.08 0.11 0.16 rg');
        textLine(42, 798, 12, 'Budgetin Aja - Lanjutan Transaksi (Hal ${p + 1})', bold: true);
        var y = 768.0;
        buf.writeln('0.92 0.94 0.97 rg');
        buf.writeln('36 ${y - 6} 523 22 re f');
        buf.writeln('0.12 0.16 0.22 rg');
        textLine(42, y, 9, 'Tanggal', bold: true);
        textLine(112, y, 9, 'Tipe', bold: true);
        textLine(178, y, 9, 'Kategori', bold: true);
        textLine(258, y, 9, 'Akun', bold: true);
        textLine(326, y, 9, 'Nominal', bold: true);
        textLine(416, y, 9, 'Catatan', bold: true);
        y -= 24;
        for (final t in chunks[p]) {
          final cat = categoryById[t.categoryId]?.name ?? 'Lainnya';
          final acc = accountNames[t.accountId] ?? 'Akun';
          final typeLabel = t.type == TxType.income ? 'Masuk' : 'Keluar';
          final note = (t.description ?? '-').replaceAll('\n', ' ').trim();
          textLine(42, y, 8, _truncate(Format.date(t.transactionDate), 12));
          textLine(112, y, 8, typeLabel);
          textLine(178, y, 8, _truncate(cat, 14));
          textLine(258, y, 8, _truncate(acc, 11));
          textLine(326, y, 8, _truncate(Format.rupiah(t.amount), 15), bold: true);
          textLine(416, y, 8, _truncate(note.isEmpty ? '-' : note, 24));
          buf.writeln('0.90 0.92 0.95 RG 0.4 w 36 ${y - 6} m 559 ${y - 6} l S');
          y -= 21;
        }
      }

      buf.writeln('0.45 0.50 0.58 rg');
      textLine(
        36,
        28,
        8,
        'Budgetin Aja · Halaman ${p + 1} dari ${chunks.length}',
      );
      pageStreams.add(buf.toString());
    }

    return _buildPdfDocument(pageStreams);
  }

  static Uint8List _buildPdfDocument(List<String> pageContents) {
    // Object layout:
    // 1: Catalog
    // 2: Pages
    // 3: Font F1 (Helvetica)
    // 4: Font F2 (Helvetica-Bold)
    // Then pairs for each page i: (5 + 2*i) = Page, (6 + 2*i) = Contents stream
    final objects = <String>[];
    final pageObjIds = <int>[];
    for (var i = 0; i < pageContents.length; i++) {
      pageObjIds.add(5 + i * 2);
    }

    objects.add('1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n');
    objects.add(
      '2 0 obj\n<< /Type /Pages /Kids [${pageObjIds.map((id) => '$id 0 R').join(' ')}] /Count ${pageObjIds.length} >>\nendobj\n',
    );
    objects.add(
      '3 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>\nendobj\n',
    );
    objects.add(
      '4 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold >>\nendobj\n',
    );

    for (var i = 0; i < pageContents.length; i++) {
      final pageId = 5 + i * 2;
      final contentId = 6 + i * 2;
      final streamBytes = latin1.encode(pageContents[i]);
      objects.add(
        '$pageId 0 obj\n<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Resources << /Font << /F1 3 0 R /F2 4 0 R >> >> /Contents $contentId 0 R >>\nendobj\n',
      );
      objects.add(
        '$contentId 0 obj\n<< /Length ${streamBytes.length} >>\nstream\n${pageContents[i]}endstream\nendobj\n',
      );
    }

    final out = BytesBuilder();
    out.add(latin1.encode('%PDF-1.4\n'));
    final offsets = <int>[0];
    for (final obj in objects) {
      offsets.add(out.length);
      out.add(latin1.encode(obj));
    }

    final xrefOffset = out.length;
    out.add(latin1.encode('xref\n0 ${objects.length + 1}\n'));
    out.add(latin1.encode('0000000000 65535 f \n'));
    for (var i = 1; i < offsets.length; i++) {
      final off = offsets[i].toString().padLeft(10, '0');
      out.add(latin1.encode('$off 00000 n \n'));
    }
    out.add(
      latin1.encode(
        'trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\nstartxref\n$xrefOffset\n%%EOF\n',
      ),
    );
    return out.toBytes();
  }
}
