import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/dining_news_service.dart';

class DiningNewsSection extends StatefulWidget {
  final int initialCount;
  final int maxItems;

  const DiningNewsSection({
    super.key,
    this.initialCount = 5,
    this.maxItems = 50,
  });

  @override
  State<DiningNewsSection> createState() => _DiningNewsSectionState();
}

class _DiningNewsSectionState extends State<DiningNewsSection> {
  final DiningNewsService _service = DiningNewsService();
  late Future<List<DiningNewsItem>> _newsFuture;
  bool _expanded = false;

  @override
  void initState() {
    super.initState();
    _newsFuture = _service.fetchDiningNews(maxItems: widget.maxItems);
  }

  String _formatDate(DateTime? timestamp) {
    if (timestamp == null) return '';
    final diff = DateTime.now().difference(timestamp.toLocal());
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    final local = timestamp.toLocal();
    return '${local.month}/${local.day}/${local.year}';
  }

  Future<void> _openArticle(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
      webOnlyWindowName: '_blank',
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<DiningNewsItem>>(
      future: _newsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Row(
                children: [
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  SizedBox(width: 12),
                  Text('Loading Calgary food & dining news...'),
                ],
              ),
            ),
          );
        }

        final items = snapshot.data ?? const [];
        if (items.isEmpty) {
          return const SizedBox.shrink();
        }

        final canExpand = items.length > widget.initialCount;
        final visibleItems = _expanded || !canExpand
            ? items
            : items.take(widget.initialCount).toList();
        final hiddenCount = items.length - widget.initialCount;

        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.restaurant_menu, color: Colors.deepOrange),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Calgary dining & food news (${items.length})',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ),
                    Text(
                      'RSS',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                for (var i = 0; i < visibleItems.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: Text(
                      visibleItems[i].title,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      [
                        visibleItems[i].source,
                        if (_formatDate(visibleItems[i].publishedAt).isNotEmpty)
                          _formatDate(visibleItems[i].publishedAt),
                      ].join(' · '),
                    ),
                    trailing: const Icon(Icons.open_in_new, size: 18),
                    onTap: () => _openArticle(visibleItems[i].link),
                  ),
                ],
                if (canExpand) ...[
                  const Divider(height: 8),
                  Center(
                    child: TextButton.icon(
                      onPressed: () {
                        setState(() => _expanded = !_expanded);
                      },
                      icon: Icon(
                        _expanded ? Icons.expand_less : Icons.expand_more,
                      ),
                      label: Text(
                        _expanded
                            ? 'Show less'
                            : 'Show more ($hiddenCount more)',
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
