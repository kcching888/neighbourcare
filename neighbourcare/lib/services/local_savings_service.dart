import 'package:flutter/material.dart';
import 'dart:convert';

import 'package:csv/csv.dart';
import 'package:http/http.dart' as http;

class LocalDeal {
  final String keyword;
  final String store;
  final String item;
  final double? salePrice;
  final String units;
  final double? regularPrice;
  final String offerDetails;
  final String productDescription;
  final DateTime? validFrom;
  final DateTime? validUntil;

  const LocalDeal({
    required this.keyword,
    required this.store,
    required this.item,
    required this.salePrice,
    required this.units,
    required this.regularPrice,
    required this.offerDetails,
    required this.productDescription,
    required this.validFrom,
    required this.validUntil,
  });

  static const List<String> categoryOrder = [
    'Chicken',
    'Beef',
    'Pork',
    'Fish',
    'Breakfast',
    'Dairy',
    'Bakery',
    'Produce',
    'Pantry',
    'Snacks',
    'Beverages',
    'Other',
  ];

  bool get hasPrice => salePrice != null;

  bool get isLiquorStore {
    final lower = store.toLowerCase();
    return RegExp(
      r'\b(liquor|wine|spirits|beer|brewery|winery|alcohol|lcbo)\b',
    ).hasMatch(lower);
  }

  bool get hasVerifiedSavings {
    return salePrice != null &&
        regularPrice != null &&
        regularPrice! > salePrice!;
  }

  double get dollarSaved {
    if (!hasVerifiedSavings) {
      return 0;
    }

    return regularPrice! - salePrice!;
  }

  int get percentSaved {
    if (!hasVerifiedSavings) {
      return 0;
    }

    return ((dollarSaved / regularPrice!) * 100).round();
  }

  bool get isActive {
    final now = DateTime.now();

    if (item.trim().isEmpty || store.trim().isEmpty) {
      return false;
    }

    if (validFrom != null && now.isBefore(validFrom!)) {
      return false;
    }

    if (validUntil != null && now.isAfter(validUntil!)) {
      return false;
    }

    return true;
  }

  String get category {
    final combined = '${keyword.toLowerCase()} ${item.toLowerCase()}';

    // Each entry is a regex fragment that must start at a word boundary,
    // so "tea" does not match "steak" and "egg" does not match "eggplant".
    bool has(List<String> words) {
      return RegExp('\\b(?:${words.join('|')})').hasMatch(combined);
    }

    if (has(['peanut butter', 'coconut milk'])) return 'Pantry';
    if (has(['chicken'])) return 'Chicken';
    if (has(['beef', 'steak', 'ground beef'])) return 'Beef';
    if (has(['pork'])) return 'Pork';
    if (has(['salmon', 'fish', 'tuna', 'shrimp', 'seafood', 'cod\\b'])) {
      return 'Fish';
    }
    if (has(['bacon', 'cereal', 'oatmeal', 'pancake', 'syrup', 'waffle'])) {
      return 'Breakfast';
    }
    if (has([
      'milk',
      'butter',
      'cheese',
      'cheddar',
      'yogurt',
      'yoghurt',
      'eggs?\\b',
      'cream',
    ])) {
      return 'Dairy';
    }
    if (has(['bread', 'bagel', 'buns?\\b', 'tortilla', 'muffin', 'bakery'])) {
      return 'Bakery';
    }
    if (has([
      'chips',
      'crackers',
      'cookies',
      'popcorn',
      'chocolate',
      'candy',
      'granola',
      'pretzel',
    ])) {
      return 'Snacks';
    }
    if (has([
      'coffee',
      'tea\\b',
      'juice',
      'pop\\b',
      'soda',
      'cola',
      'water\\b',
      'beverage',
      'drink',
    ])) {
      return 'Beverages';
    }
    if (has([
      'avocado',
      'banana',
      'potato',
      'apple',
      'orange',
      'grape',
      'berr',
      'tomato',
      'lettuce',
      'onion',
      'carrot',
      'broccoli',
      'cucumber',
      'melon',
      'fruit',
      'vegetable',
      'salad',
    ])) {
      return 'Produce';
    }
    if (has([
      'pasta',
      'rice\\b',
      'noodle',
      'olive oil',
      'oil\\b',
      'sauce',
      'flour',
      'sugar',
      'beans?\\b',
      'soup',
      'canned',
    ])) {
      return 'Pantry';
    }

    return 'Other';
  }

  Color get accentColor {
    switch (category) {
      case 'Chicken':
        return const Color(0xFF0C7A6C);
      case 'Beef':
        return const Color(0xFF8A3B12);
      case 'Pork':
        return const Color(0xFF8A5A00);
      case 'Fish':
        return const Color(0xFF176B87);
      case 'Breakfast':
        return const Color(0xFFB54708);
      case 'Dairy':
        return const Color(0xFF265AA6);
      case 'Bakery':
        return const Color(0xFF9A5B13);
      case 'Produce':
        return const Color(0xFF2E7D32);
      case 'Pantry':
        return const Color(0xFF6D4C41);
      case 'Snacks':
        return const Color(0xFFC2410C);
      case 'Beverages':
        return const Color(0xFF6A1B9A);
      default:
        return const Color(0xFF5B667A);
    }
  }

  String get imagePath {
    final combined = '${keyword.toLowerCase()} ${item.toLowerCase()}';

    if (combined.contains('chicken')) return 'assets/images/deals/chicken.png';
    if (combined.contains('ground beef') || combined.contains('beef'))
      return 'assets/images/deals/ground_beef.png';
    if (combined.contains('pork')) return 'assets/images/deals/pork_chops.png';
    if (combined.contains('salmon')) return 'assets/images/deals/salmon.png';
    if (combined.contains('bacon')) return 'assets/images/deals/bacon.png';
    if (combined.contains('butter')) return 'assets/images/deals/butter.png';
    if (combined.contains('milk')) return 'assets/images/deals/milk.png';
    if (combined.contains('eggs')) return 'assets/images/deals/eggs.png';
    if (combined.contains('cheddar cheese'))
      return 'assets/images/deals/cheddar_cheese.png';
    if (combined.contains('yogurt')) return 'assets/images/deals/yogurt.png';
    if (combined.contains('coffee')) return 'assets/images/deals/coffee.png';
    if (combined.contains('cereal')) return 'assets/images/deals/cereal.png';
    if (combined.contains('bread')) return 'assets/images/deals/bread.png';
    if (combined.contains('peanut butter'))
      return 'assets/images/deals/peanut_butter.png';
    if (combined.contains('olive oil'))
      return 'assets/images/deals/olive_oil.png';
    if (combined.contains('pasta')) return 'assets/images/deals/pasta.png';
    if (combined.contains('avocado')) return 'assets/images/deals/avocado.png';
    if (combined.contains('bananas')) return 'assets/images/deals/bananas.png';
    if (combined.contains('potatoes'))
      return 'assets/images/deals/potatoes.png';
    if (combined.contains('chips')) return 'assets/images/deals/chips.png';
    if (combined.contains('crackers'))
      return 'assets/images/deals/crackers.png';

    return 'assets/images/deals/grocery_default.png';
  }

  String get priceLabel {
    if (salePrice == null) {
      return 'See store for price';
    }

    return '\$${salePrice!.toStringAsFixed(2)}';
  }

  String get savingsLabel {
    if (hasVerifiedSavings) {
      return 'Save \$${dollarSaved.toStringAsFixed(2)} · $percentSaved% off';
    }

    return offerDetails.isEmpty ? 'Store offer' : offerDetails;
  }

  String get expiryLabel {
    if (validUntil == null) {
      return 'Expiry date unavailable';
    }

    return 'Expires ${_monthName(validUntil!.month)} ${validUntil!.day}';
  }

  static String _monthName(int month) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    return months[month - 1];
  }
}

class LocalSavingsService {
  static const _csvUrl =
      'https://docs.google.com/spreadsheets/d/e/2PACX-1vRGXos68kDArKCTMnBsppvgDh1Q0A4CMAL4vI7OYrebXw44Oq2DcyiHnVbTEXe7USa6lzGTLdyTPYCw/pub?gid=0&single=true&output=csv';

  Future<List<LocalDeal>> fetchDeals() async {
    final response = await http.get(Uri.parse(_csvUrl));

    if (response.statusCode != 200) {
      throw Exception('Could not load Local Savings deals.');
    }

    final decodedBody = utf8.decode(response.bodyBytes);

    final rows = const CsvToListConverter(
      shouldParseNumbers: false,
    ).convert(decodedBody);

    if (rows.length < 2) {
      return [];
    }

    final headers = rows.first
        .map((value) => value.toString().trim().toLowerCase())
        .toList();

    final deals = rows
        .skip(1)
        .map(
          (row) => _dealFromRow(
            headers: headers,
            row: row.map((value) => value.toString()).toList(),
          ),
        )
        .whereType<LocalDeal>()
        .where((deal) => deal.isActive)
        .toList();

    deals.sort((a, b) {
      if (a.hasVerifiedSavings && !b.hasVerifiedSavings) {
        return -1;
      }

      if (!a.hasVerifiedSavings && b.hasVerifiedSavings) {
        return 1;
      }

      return b.percentSaved.compareTo(a.percentSaved);
    });

    return deals;
  }

  LocalDeal? _dealFromRow({
    required List<String> headers,
    required List<String> row,
  }) {
    String valueFor(List<String> possibleKeys) {
      for (final key in possibleKeys) {
        final index = headers.indexOf(key.toLowerCase());
        if (index != -1 && index < row.length) {
          final val = _decodeHtml(row[index]).trim();
          if (val.isNotEmpty) return val;
        }
      }
      return '';
    }

    final keyword = valueFor(['Keyword Searched', 'Keyword', 'Search Term']);
    final store = valueFor(['Store', 'Store Name']);
    final item = valueFor(['Item Name', 'Item', 'Product']);

    if (store.isEmpty || item.isEmpty) {
      return null;
    }

    final validFromStr = valueFor(['Valid From', 'Start Date']);
    final validUntilStr = valueFor(['Valid Until', 'Expiry Date', 'End Date']);

    DateTime? parsedFrom = DateTime.tryParse(validFromStr);
    DateTime? parsedUntil = DateTime.tryParse(validUntilStr);

    if (parsedUntil != null) {
      parsedUntil = DateTime(
        parsedUntil.year,
        parsedUntil.month,
        parsedUntil.day,
        23,
        59,
        59,
      );
    }

    return LocalDeal(
      keyword: keyword,
      store: store,
      item: item,
      salePrice: _parsePrice(valueFor(['Sale Price', 'Price'])),
      units: valueFor(['Units', 'Unit', 'Size']),
      regularPrice: _parsePrice(valueFor(['Regular Price', 'Reg Price'])),
      offerDetails: valueFor([
        'Points / Offer Details',
        'Offer Details',
        'Points',
      ]),
      productDescription: valueFor(['Product Description', 'Description']),
      validFrom: parsedFrom,
      validUntil: parsedUntil,
    );
  }

  double? _parsePrice(String value) {
    final normalized = value.replaceAll('\$', '').replaceAll(',', '').trim();

    if (normalized.isEmpty || normalized.toLowerCase() == 'not listed') {
      return null;
    }

    return double.tryParse(normalized);
  }

  String _decodeHtml(String value) {
    return value
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'");
  }
}
