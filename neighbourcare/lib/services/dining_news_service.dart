import 'dart:convert';

import 'package:csv/csv.dart';
import 'package:http/http.dart' as http;
import 'package:xml/xml.dart' as xml;

class DiningNewsItem {
  final String title;
  final String link;
  final String source;
  final DateTime? publishedAt;

  const DiningNewsItem({
    required this.title,
    required this.link,
    required this.source,
    this.publishedAt,
  });
}

class DiningNewsService {
  static final Uri _defaultFeed = Uri.parse(
    'https://curiocity.com/feed/calgary',
  );

  // Cached Google Sheet endpoint (either Apps Script Web App JSON `/exec` URL
  // or a published Google Sheet CSV URL), supplied via --dart-define-from-file=env.json.
  static const String _sheetUrl = String.fromEnvironment(
    'DINING_NEWS_SHEET_URL',
  );

  // Optional CORS proxy URL for direct RSS fallback on web builds.
  static const String _proxyUrl = String.fromEnvironment(
    'DINING_NEWS_PROXY_URL',
  );

  static final RegExp _foodKeywords = RegExp(
    r'\b(food|eat|eats|eating|dining|dine|restaurant|restaurants|cafe|cafes|'
    r'coffee|bakery|bakeries|brunch|lunch|dinner|menu|pizza|ramen|sushi|taco|'
    r'tacos|burger|burgers|cheese|chef|kitchen|patio|cocktail|cocktails|wine|'
    r'brewery|breweries|beer|dessert|desserts|ice cream|matcha|noodle|noodles|'
    r'bbq|steak|culinary|tasting|bistro|eatery)\b',
    caseSensitive: false,
  );

  Future<List<DiningNewsItem>> fetchDiningNews({int maxItems = 3}) async {
    List<DiningNewsItem> items = const [];
    if (_sheetUrl.isNotEmpty) {
      items = await _fetchFromSheet(_sheetUrl);
    }

    if (items.isEmpty) {
      items = await _fetchFromRssFallback(maxItems: maxItems);
    }

    final sorted = List<DiningNewsItem>.of(items)
      ..sort((a, b) {
        final tA = a.publishedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final tB = b.publishedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return tB.compareTo(tA);
      });

    return sorted.take(maxItems).toList();
  }

  Future<List<DiningNewsItem>> _fetchFromSheet(String url) async {
    try {
      final parsed = Uri.parse(url);
      final requestUri = parsed.host.contains('script.google.com')
          ? parsed.replace(
              queryParameters: {...parsed.queryParameters, 'feed': 'dining'},
            )
          : parsed;
      final response = await http
          .get(requestUri)
          .timeout(const Duration(seconds: 12));

      if (response.statusCode != 200) {
        return const [];
      }

      final body = response.body.trim();
      if (body.isEmpty) return const [];

      // Support Apps Script JSON Web App output (`[...]`).
      if (body.startsWith('[') || body.startsWith('{')) {
        final decoded = jsonDecode(body);
        final list = decoded is List
            ? decoded
            : (decoded is Map<String, dynamic> && decoded['items'] is List
                  ? decoded['items'] as List
                  : const []);

        return list
            .whereType<Map<String, dynamic>>()
            .map((entry) {
              final title = (entry['title'] ?? '').toString().trim();
              final link = (entry['link'] ?? '').toString().trim();
              final source = (entry['source'] ?? 'Calgary News')
                  .toString()
                  .trim();
              final pubRaw = (entry['publishedAt'] ?? '').toString().trim();
              return DiningNewsItem(
                title: title,
                link: link,
                source: source.isEmpty ? 'Calgary News' : source,
                publishedAt: _parseDate(pubRaw),
              );
            })
            .where((item) => item.title.isNotEmpty && item.link.isNotEmpty)
            .toList();
      }

      // Support published Google Sheet CSV output.
      final rows = const CsvToListConverter(eol: '\n').convert(body);
      if (rows.length <= 1) return const [];

      final items = <DiningNewsItem>[];
      for (var i = 1; i < rows.length; i++) {
        final row = rows[i];
        if (row.length < 2) continue;
        final title = row[0].toString().trim();
        final link = row[1].toString().trim();
        final source = row.length >= 3 ? row[2].toString().trim() : '';
        final pubRaw = row.length >= 4 ? row[3].toString().trim() : '';
        if (title.isEmpty || link.isEmpty) continue;

        items.add(
          DiningNewsItem(
            title: title,
            link: link,
            source: source.isEmpty ? 'Calgary News' : source,
            publishedAt: _parseDate(pubRaw),
          ),
        );
      }

      return items;
    } catch (_) {
      return const [];
    }
  }

  Future<List<DiningNewsItem>> _fetchFromRssFallback({
    required int maxItems,
  }) async {
    final uri = _proxyUrl.isNotEmpty ? Uri.parse(_proxyUrl) : _defaultFeed;

    try {
      final response = await http.get(uri).timeout(const Duration(seconds: 10));

      if (response.statusCode != 200) {
        return const [];
      }

      final document = xml.XmlDocument.parse(response.body);
      final allItems = <DiningNewsItem>[];

      for (final item in document.findAllElements('item')) {
        final title = _cleanText(
          item.findElements('title').firstOrNull?.innerText ?? '',
        );
        final link = (item.findElements('link').firstOrNull?.innerText ?? '')
            .trim();
        final pubDateText =
            (item.findElements('pubDate').firstOrNull?.innerText ?? '').trim();

        if (title.isEmpty || link.isEmpty) continue;

        allItems.add(
          DiningNewsItem(
            title: title,
            link: link,
            source: 'Curiocity Calgary',
            publishedAt: _parseDate(pubDateText),
          ),
        );
      }

      final foodItems = allItems
          .where((item) => _foodKeywords.hasMatch(item.title))
          .toList();

      final selected = foodItems.isNotEmpty ? foodItems : allItems;
      return selected.take(maxItems).toList();
    } catch (_) {
      return const [];
    }
  }

  static String _cleanText(String raw) {
    return raw
        .replaceAll('&#8217;', "'")
        .replaceAll('&#8216;', "'")
        .replaceAll('&#8220;', '"')
        .replaceAll('&#8221;', '"')
        .replaceAll('&#038;', '&')
        .replaceAll('&amp;', '&')
        .replaceAll('&nbsp;', ' ')
        .trim();
  }

  static DateTime? _parseDate(String value) {
    if (value.isEmpty) return null;
    final isoAttempt = DateTime.tryParse(value);
    if (isoAttempt != null) return isoAttempt;

    const months = <String, int>{
      'jan': 1,
      'feb': 2,
      'mar': 3,
      'apr': 4,
      'may': 5,
      'jun': 6,
      'jul': 7,
      'aug': 8,
      'sep': 9,
      'oct': 10,
      'nov': 11,
      'dec': 12,
    };

    // Example: "Thu, 17 Dec 2026 23:03:59 +0000"
    final match = RegExp(
      r'^\s*(?:[A-Za-z]+,\s*)?(\d{1,2})\s+([A-Za-z]{3})\s+(\d{4})\s+(\d{2}):(\d{2}):(\d{2})',
    ).firstMatch(value);

    if (match == null) return null;

    final day = int.tryParse(match.group(1)!);
    final month = months[match.group(2)!.toLowerCase()];
    final year = int.tryParse(match.group(3)!);
    final hour = int.tryParse(match.group(4)!);
    final minute = int.tryParse(match.group(5)!);
    final second = int.tryParse(match.group(6)!);

    if (day == null ||
        month == null ||
        year == null ||
        hour == null ||
        minute == null ||
        second == null) {
      return null;
    }

    return DateTime.utc(year, month, day, hour, minute, second);
  }
}
