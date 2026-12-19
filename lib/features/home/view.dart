import 'package:flutter/material.dart';

import '../library/media_library_view.dart';

import 'about.dart';

class HomeView extends StatelessWidget {
	const HomeView({super.key});

	@override
	Widget build(BuildContext context) {

		return Scaffold(
			backgroundColor: const Color(0xFF0A0A0A),
			appBar: AppBar(
				backgroundColor: const Color(0xFF121212),
				elevation: 0,
				title: const Text('Library', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
				actions: [
					Padding(
						padding: const EdgeInsets.symmetric(horizontal: 6.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
							children: [
								IconButton(
										icon: const Icon(Icons.info, color: Colors.grey),
										tooltip: 'About',
										onPressed: () => _openAbout(context),
									)
							]
						)
					)
				],
			),
				
			body: const MediaLibraryView(source: LibrarySource.local)
		);
	}

	void _openAbout(BuildContext context) {
		Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => AboutView(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final tween = Tween(begin: const Offset(1.0, 0.0), end: Offset.zero)
              .chain(CurveTween(curve: Curves.easeOutCubic));
          
          return SlideTransition(
            position: animation.drive(tween),
            child: child,
          );
        },
        transitionDuration: const Duration(milliseconds: 300),
      ),
    );
	}
}
