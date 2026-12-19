// lib/features/remote/player_view.dart
import 'package:flutter/material.dart';
import 'models/remote_player.dart';

class PlayerDetailView extends StatefulWidget {
  final RemotePlayer player;

  const PlayerDetailView({super.key, required this.player});

  @override
  State<PlayerDetailView> createState() => _PlayerDetailViewState();
}

class _PlayerDetailViewState extends State<PlayerDetailView> with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  
  bool _showUtilities = false;
  String _currentSort = 'Recent Created';
  final _searchController = TextEditingController();

  final List<String> _sortOptions = ['Recent Created', 'Rating', 'Last Played'];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A), // Consistent dark theme color baseline
      appBar: AppBar(
        backgroundColor: const Color(0xFF121212),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(), // Slides back to the left automatically
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.player.name,
              style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
            ),
            Text(
              '${widget.player.host}:${widget.player.port}',
              style: const TextStyle(color: Colors.grey, fontSize: 11, fontFamily: 'monospace'),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          // 1. TOP TAB SELECTION BAR + REVENUE TOGGLE BUTTON ICON LINK
          Material(
            color: const Color(0xFF121212),
            child: Row(
              children: [
                Expanded(
                  child: TabBar(
                    controller: _tabController,
                    indicatorColor: Colors.blueAccent,
                    labelColor: Colors.blueAccent,
                    unselectedLabelColor: Colors.grey,
                    labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    tabs: const [
                      Tab(text: 'Tracks'),
                      Tab(text: 'Albums'),
                      Tab(text: 'Playlists'),
                    ],
                  ),
                ),
                // Toggle Button to slide tools bar open/closed
                IconButton(
                  icon: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: Icon(
                      _showUtilities ? Icons.tune_rounded : Icons.search_rounded,
                      key: ValueKey<bool>(_showUtilities),
                      color: _showUtilities ? Colors.blueAccent : Colors.grey,
                    ),
                  ),
                  onPressed: () {
                    setState(() {
                      _showUtilities = !_showUtilities;
                    });
                  },
                ),
              ],
            ),
          ),

          // 2. EXPANDABLE SEARCH INPUT AND FILTERS MODULE PANEL
          AnimatedSize(
            duration: const Duration(milliseconds: 250),
            curve: Curves.fastOutSlowIn,
            child: Container(
              width: double.infinity,
              color: const Color(0xFF121212),
              child: _showUtilities
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(16.0, 4.0, 16.0, 16.0),
                      child: Column(
                        children: [
                          const Divider(color: Color(0xFF222222), height: 1),
                          const SizedBox(height: 12),
                          // Search TextField Input block
                          TextField(
                            controller: _searchController,
                            style: const TextStyle(color: Colors.white, fontSize: 14),
                            decoration: InputDecoration(
                              hintText: 'Search remote library...',
                              hintStyle: const TextStyle(color: Colors.grey, fontSize: 13),
                              prefixIcon: const Icon(Icons.search_rounded, color: Colors.grey, size: 20),
                              filled: true,
                              fillColor: const Color(0xFF1A1A1A),
                              contentPadding: EdgeInsets.zero,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide.none,
                              ),
                            ),
                            onChanged: (val) {
                              // Trigger state filtering queries execution logic
                            },
                          ),
                          const SizedBox(height: 12),
                          // Horizontal ChoiceChip Sort Options Filters Bar
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              const Text(
                                'Sort by:',
                                style: TextStyle(color: Colors.grey, fontSize: 12, fontWeight: FontWeight.w500),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: SizedBox(
                                  height: 32,
                                  child: ListView(
                                    scrollDirection: Axis.horizontal,
                                    children: _sortOptions.map((option) {
                                      final isSelected = _currentSort == option;
                                      return Padding(
                                        padding: const EdgeInsets.only(right: 6.0),
                                        child: ChoiceChip(
                                          label: Text(option),
                                          selected: isSelected,
                                          selectedColor: Colors.blueAccent.withAlpha(40),
                                          checkmarkColor: Colors.blueAccent,
                                          labelStyle: TextStyle(
                                            color: isSelected ? Colors.blueAccent : Colors.grey,
                                            fontSize: 11,
                                            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                          ),
                                          backgroundColor: const Color(0xFF1A1A1A),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(6),
                                            side: BorderSide(
                                              color: isSelected ? Colors.blueAccent : const Color(0xFF2A2A2A),
                                            ),
                                          ),
                                          onSelected: (selected) {
                                            if (selected) {
                                              setState(() => _currentSort = option);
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
                      )
                    )
                  : const SizedBox.shrink(),
            ),
          ),

          // 3. TARGET WORKFLOW RENDERING AREAS
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildRemoteTracksList(),
                const Center(child: Text('Remote Albums', style: TextStyle(color: Colors.grey))),
                const Center(child: Text('Remote Playlists', style: TextStyle(color: Colors.grey))),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRemoteTracksList() {
    // Dynamic content display placeholder targeting real network models later
    return const Center(
      child: Text(
        'No tracks fetched yet.',
        style: TextStyle(color: Colors.grey),
      ),
    );
  }
}
