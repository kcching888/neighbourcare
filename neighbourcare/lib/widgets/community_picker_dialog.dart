import 'package:flutter/material.dart';

import '../services/community_service.dart';

Future<CommunityLocation?> showCommunityPicker({
  required BuildContext context,
  required List<CommunityLocation> communities,
  CommunityLocation? selected,
}) {
  return showDialog<CommunityLocation>(
    context: context,
    builder: (dialogContext) {
      return _CommunityPickerDialog(
        communities: communities,
        selected: selected,
      );
    },
  );
}

class _CommunityPickerDialog extends StatefulWidget {
  final List<CommunityLocation> communities;
  final CommunityLocation? selected;

  const _CommunityPickerDialog({
    required this.communities,
    required this.selected,
  });

  @override
  State<_CommunityPickerDialog> createState() => _CommunityPickerDialogState();
}

class _CommunityPickerDialogState extends State<_CommunityPickerDialog> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final search = _query.trim().toLowerCase();

    final matches = widget.communities.where((community) {
      return search.isEmpty || community.name.toLowerCase().contains(search);
    }).toList();

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420, maxHeight: 560),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Choose your community',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 12),
              TextField(
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Search communities',
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                ),
                onChanged: (value) {
                  setState(() {
                    _query = value;
                  });
                },
              ),
              const SizedBox(height: 8),
              Flexible(
                child: matches.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(child: Text('No communities found.')),
                      )
                    : ListView.builder(
                        shrinkWrap: true,
                        itemCount: matches.length,
                        itemBuilder: (context, index) {
                          final community = matches[index];
                          final isSelected =
                              widget.selected?.code == community.code;

                          return ListTile(
                            title: Text(community.name),
                            subtitle: community.sector.isEmpty
                                ? null
                                : Text('${community.sector} Calgary'),
                            trailing: isSelected
                                ? const Icon(Icons.check, color: Colors.teal)
                                : null,
                            onTap: () => Navigator.of(context).pop(community),
                          );
                        },
                      ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}