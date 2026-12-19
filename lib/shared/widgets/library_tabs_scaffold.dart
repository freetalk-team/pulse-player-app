// lib/shared/widgets/library_tabs_scaffold.dart
import 'package:flutter/material.dart';

class LibraryTabsScaffold extends StatefulWidget {
  final Widget tracks;
  final Widget albums;
  final Widget playlists;
  final ValueChanged<String> onSearchChanged;

  const LibraryTabsScaffold({
    super.key,
    required this.tracks,
    required this.albums,
    required this.playlists,
    required this.onSearchChanged,
  });

  @override
  State<LibraryTabsScaffold> createState() => _LibraryTabsScaffoldState();
}

class _LibraryTabsScaffoldState extends State<LibraryTabsScaffold>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _searchController = TextEditingController();
  bool _showSearch = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _searchController.addListener(_onSearchChanged);
  }

  void _onSearchChanged() {
    widget.onSearchChanged(_searchController.text);
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Material(
          color: Theme.of(context).colorScheme.surface,
          child: Row(
            children: [
              Expanded(
                child: TabBar(
                  controller: _tabController,
                  indicatorColor: Colors.blueAccent,
                  labelColor: Colors.blueAccent,
                  unselectedLabelColor: Colors.grey,
                  tabs: const [
                    Tab(text: 'Tracks'),
                    Tab(text: 'Albums'),
                    Tab(text: 'Playlists'),
                  ],
                ),
              ),
              IconButton(
                icon: Icon(_showSearch ? Icons.close : Icons.search),
                color: _showSearch ? Colors.blueAccent : null,
                onPressed: () {
                  setState(() {
                    _showSearch = !_showSearch;
                    if (!_showSearch) {
                      _searchController.clear();
                    }
                  });
                },
              ),
            ],
          ),
        ),
        AnimatedCrossFade(
          firstChild: const SizedBox.shrink(),
          secondChild: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
            child: TextField(
              controller: _searchController,
              autofocus: true,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Search music...',
                hintStyle: const TextStyle(color: Colors.grey),
                prefixIcon: const Icon(Icons.search, color: Colors.grey),
                filled: true,
                fillColor: const Color(0xFF1E1E1E),
                contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10.0),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          crossFadeState: _showSearch ? CrossFadeState.showSecond : CrossFadeState.showFirst,
          duration: const Duration(milliseconds: 200),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              widget.tracks,
              widget.albums,
              widget.playlists,
            ],
          ),
        ),
      ],
    );
  }
}
