class ParsedDecimal {
  const ParsedDecimal(this.value, {required this.isAmbiguous});

  final String value;
  final bool isAmbiguous;
}

class BrazilianNumberParser {
  static final _numberPattern = RegExp(r'[+-]?\d[\d.,]*');

  static ParsedDecimal? parseMoney(String raw) {
    final match = _numberPattern.firstMatch(raw);
    if (match == null) return null;

    final token = match.group(0)!;
    final normalized = _normalizeToken(token, currency: true);
    if (normalized == null) return null;

    final normalizedParts = normalized.value.split('.');
    final fractionLength = normalizedParts.length == 1
        ? 0
        : normalizedParts[1].length;
    if (fractionLength > 2) {
      return ParsedDecimal(normalized.value, isAmbiguous: true);
    }

    final fraction = (normalizedParts.length == 1 ? '' : normalizedParts[1])
        .padRight(2, '0');
    return ParsedDecimal(
      '${normalizedParts.first}.$fraction',
      isAmbiguous: normalized.isAmbiguous,
    );
  }

  static ParsedDecimal? parseQuantity(String raw) {
    final match = _numberPattern.firstMatch(raw);
    if (match == null) return null;
    return _normalizeToken(match.group(0)!, quantity: true);
  }

  static ParsedDecimal? _normalizeToken(
    String token, {
    bool currency = false,
    bool quantity = false,
  }) {
    var value = token;
    final negative = value.startsWith('-');
    value = value.replaceFirst(RegExp(r'^[+-]'), '');
    if (value.isEmpty || !RegExp(r'^[\d.,]+$').hasMatch(value)) return null;

    final comma = value.lastIndexOf(',');
    final dot = value.lastIndexOf('.');
    var ambiguous = false;
    String whole;
    String fraction = '';

    if (comma >= 0 && dot >= 0) {
      final decimalSeparator = comma > dot ? ',' : '.';
      final separatorIndex = decimalSeparator == ',' ? comma : dot;
      whole = value
          .substring(0, separatorIndex)
          .replaceAll(RegExp(r'[,.]'), '');
      fraction = value.substring(separatorIndex + 1);
      if (fraction.isEmpty || fraction.length > 3) return null;
    } else if (comma >= 0) {
      if (value.indexOf(',') != comma) return null;
      whole = value.substring(0, comma);
      fraction = value.substring(comma + 1);
      if (whole.isEmpty || fraction.isEmpty || fraction.length > 3) return null;
    } else if (dot >= 0) {
      if (value.indexOf('.') != dot) {
        final groups = value.split('.');
        if (groups.skip(1).every((group) => group.length == 3)) {
          whole = groups.join();
        } else {
          whole = groups.take(groups.length - 1).join();
          fraction = groups.last;
          if (fraction.isEmpty || fraction.length > 3) return null;
          ambiguous = true;
        }
      } else {
        final before = value.substring(0, dot);
        final after = value.substring(dot + 1);
        if (before.isEmpty || after.isEmpty || after.length > 3) return null;
        if (after.length == 3 && before.length <= 3) {
          if (currency) {
            whole = '$before$after';
          } else {
            whole = before;
            fraction = after;
            ambiguous = quantity;
          }
        } else {
          whole = before;
          fraction = after;
        }
      }
    } else {
      whole = value;
    }

    if (whole.isEmpty || !RegExp(r'^\d+$').hasMatch(whole)) return null;
    whole = whole.replaceFirst(RegExp(r'^0+(?=\d)'), '');
    fraction = fraction.replaceFirst(RegExp(r'0+$'), '');
    final sign = negative && (whole != '0' || fraction.isNotEmpty) ? '-' : '';
    final normalized = fraction.isEmpty
        ? '$sign$whole'
        : '$sign$whole.$fraction';
    return ParsedDecimal(normalized, isAmbiguous: ambiguous);
  }
}

class BrazilianDateParser {
  static String? normalize(String raw) {
    final value = raw.trim();
    final iso = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})$').firstMatch(value);
    final brazilian = RegExp(
      r'^(\d{1,2})[./-](\d{1,2})[./-](\d{4})$',
    ).firstMatch(value);

    final match = iso ?? brazilian;
    if (match == null) return null;

    final year = int.parse(iso == null ? match.group(3)! : match.group(1)!);
    final month = int.parse(match.group(2)!);
    final day = int.parse(iso == null ? match.group(1)! : match.group(3)!);
    final date = DateTime.utc(year, month, day);
    if (date.year != year || date.month != month || date.day != day) {
      return null;
    }

    String twoDigits(int number) => number.toString().padLeft(2, '0');
    return '$year-${twoDigits(date.month)}-${twoDigits(date.day)}';
  }
}

String normalizeOcrText(String value) {
  return value
      .toLowerCase()
      .replaceAll('á', 'a')
      .replaceAll('à', 'a')
      .replaceAll('â', 'a')
      .replaceAll('ã', 'a')
      .replaceAll('ä', 'a')
      .replaceAll('é', 'e')
      .replaceAll('ê', 'e')
      .replaceAll('è', 'e')
      .replaceAll('ë', 'e')
      .replaceAll('í', 'i')
      .replaceAll('ì', 'i')
      .replaceAll('î', 'i')
      .replaceAll('ï', 'i')
      .replaceAll('ó', 'o')
      .replaceAll('ô', 'o')
      .replaceAll('õ', 'o')
      .replaceAll('ò', 'o')
      .replaceAll('ö', 'o')
      .replaceAll('ú', 'u')
      .replaceAll('ù', 'u')
      .replaceAll('û', 'u')
      .replaceAll('ü', 'u')
      .replaceAll('ç', 'c')
      .replaceAll('º', 'o')
      .replaceAll('ª', 'a')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}
