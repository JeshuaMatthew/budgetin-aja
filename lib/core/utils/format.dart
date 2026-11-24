class Format {
  Format._();

  static const List<String> _monthsFull = <String>[
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  static const List<String> _monthsShort = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  static const List<String> _weekdays = <String>[
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];

  static String number(num value) {
    final int rounded = value.round();
    final bool neg = rounded < 0;
    final String digits = rounded.abs().toString();
    final StringBuffer sb = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      final int rev = digits.length - i;
      if (i > 0 && rev % 3 == 0) {
        sb.write('.');
      }
      sb.write(digits[i]);
    }
    return neg ? '-$sb' : sb.toString();
  }

  static String rupiah(num value) {
    final int rounded = value.round();
    if (rounded < 0) {
      return '-Rp${number(rounded.abs())}';
    }
    return 'Rp${number(rounded)}';
  }

  static String compact(num value) {
    final double absVal = value.abs().toDouble();
    final String prefix = value < 0 ? '-' : '';
    if (absVal >= 1000000000) {
      return '$prefix${_trimZero(absVal / 1000000000)}M';
    }
    if (absVal >= 1000000) {
      return '$prefix${_trimZero(absVal / 1000000)}jt';
    }
    if (absVal >= 1000) {
      return '$prefix${_trimZero(absVal / 1000)}rb';
    }
    return '${value.round()}';
  }

  static String _trimZero(double v) {
    final String s = v.toStringAsFixed(1);
    return s.endsWith('.0') ? s.substring(0, s.length - 2) : s.replaceAll('.', ',');
  }

  static String percent(num value, {int decimalDigits = 0}) {
    final String raw = value.toStringAsFixed(decimalDigits).replaceAll('.', ',');
    return '$raw%';
  }

  static String monthYear(DateTime d) {
    return '${_monthsFull[d.month - 1]} ${d.year}';
  }

  static String date(DateTime d) {
    return '${d.day} ${_monthsShort[d.month - 1]} ${d.year}';
  }

  static String shortDate(DateTime d) {
    return '${d.day} ${_monthsShort[d.month - 1]}';
  }

  static String dayHeading(DateTime d) {
    final DateTime now = DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);
    final DateTime target = DateTime(d.year, d.month, d.day);
    final int diff = today.difference(target).inDays;
    if (diff == 0) return 'Hari ini';
    if (diff == 1) return 'Kemarin';
    final String wd = _weekdays[d.weekday - 1];
    return '$wd, ${date(d)}';
  }

  static String time(DateTime d) {
    final String hh = d.hour.toString().padLeft(2, '0');
    final String mm = d.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }
}

class Month {
  Month._();

  static DateTime firstDay(DateTime d) => DateTime(d.year, d.month, 1);

  static int key(DateTime d) => d.year * 100 + d.month;
}
