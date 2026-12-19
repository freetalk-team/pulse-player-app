// lib/shared/widgets/app_bottom_nav.dart
import 'package:flutter/material.dart';

class AppBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const AppBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final selectedColor = Colors.blueAccent; 
    final unselectedColor = Colors.grey;

    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF121212),
        border: Border(
          top: BorderSide(color: Color(0xFF262626), width: 0.5),
        ),
      ),
      // SafeArea automatically adds the system navigation height on top of your 60px
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 48, // Your exact requirement, now safe from mobile overlap bugs!
          child: Row(
            children: [
              _buildNavItem(0, Icons.home_rounded, "Home", selectedColor, unselectedColor),
              _buildNavItem(1, Icons.radio_rounded, "Home", selectedColor, unselectedColor),
              _buildNavItem(2, Icons.sensors_rounded, "Remote", selectedColor, unselectedColor),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(int index, IconData icon, String label, Color selectedColor, Color unselectedColor) {
    final isSelected = currentIndex == index;
    
    return Expanded(
      child: InkWell(
        onTap: () => onTap(index),
        highlightColor: Colors.transparent,
        splashColor: Colors.transparent,
        child: AnimatedScale(
          scale: isSelected ? 1.15 : 1.0,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutBack,
          child: Icon(
            icon,
            size: 24,
            color: isSelected ? selectedColor : unselectedColor,
            semanticLabel: label,
          ),
        ),
      ),
    );
  }
}
