import 'dart:async';

import 'package:flutter/material.dart';

class SortOption {
  final String id;
  final String title;

  const SortOption({
    required this.id,
    required this.title,
  });
}

class Search extends StatefulWidget {
  final String sort;
  final String query;
  final String hint;
  final ValueChanged<String>? onSortChanged;
  final ValueChanged<String>? onSearch;

  const Search({
    super.key,
    required this.sort,
    required this.query,
    this.hint = 'Search library...',
    this.onSortChanged,
    this.onSearch
  });

  @override
  State<Search> createState() => _SearchState();
}

class _SearchState extends State<Search> {
  late final TextEditingController _searchController;

  late String _currentSort;
  final List<SortOption> _sortOptions = [
    SortOption(id: 'rating', title: 'Rating'),
    SortOption(id: 'played_at', title: 'Played'),
    SortOption(id: 'created_at', title: 'Added'),
  ];

  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();

    _searchController = TextEditingController(text: widget.query);
    _currentSort = widget.sort;
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16.0, 4.0, 16.0, 10.0),
      child: Column(
          children: [
            //const Divider(color: Color(0xFF222222), height: 1),
            const SizedBox(height: 12),
            TextField(
              controller: _searchController,
              style: const TextStyle(color: Colors.white, fontSize: 14),
              decoration: InputDecoration(
                hintText: widget.hint,
                hintStyle: const TextStyle(color: Colors.grey, fontSize: 13),
                prefixIcon: const Icon(Icons.search_rounded, color: Colors.grey, size: 20),
                filled: true,
                fillColor: const Color(0xFF1A1A1A),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
              ),
              onChanged: (value) {
                if (_debounceTimer?.isActive ?? false) _debounceTimer!.cancel();
                _debounceTimer = Timer(const Duration(milliseconds: 400), () => widget.onSearch!(_searchController.text.trim()));
              },
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Text('Sort by:', style: TextStyle(color: Colors.grey, fontSize: 12)),
                const SizedBox(width: 8),
                Expanded(
                  child: SizedBox(
                    height: 32,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: _sortOptions.map((option) {
                        final isSelected = _currentSort == option.id;
                        return Padding(
                          padding: const EdgeInsets.only(right: 6.0),
                          child: ChoiceChip(
                            label: Text(option.title, style: TextStyle(fontSize: 12)),
                            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            visualDensity: VisualDensity.compact,
                            selected: isSelected,
                            onSelected: (_) {
                              if (_currentSort != option.id) {
                                _currentSort = option.id;
                                widget.onSortChanged!(option.id);
                              }
                            },
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),

    );
  }

}




