import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class FloatingBottomBar extends StatefulWidget {
  final int currentIndex;
  final Function(int) onTap;
  final List<FloatingBottomBarItem> items;
  final Color? selectedColor;
  final Color? unselectedColor;
  final Color? backgroundColor;

  const FloatingBottomBar({
    Key? key,
    required this.currentIndex,
    required this.onTap,
    required this.items,
    this.selectedColor,
    this.unselectedColor,
    this.backgroundColor,
  }) : super(key: key);

  @override
  State<FloatingBottomBar> createState() => _FloatingBottomBarState();
}

class _FloatingBottomBarState extends State<FloatingBottomBar>
    with TickerProviderStateMixin {
  late List<AnimationController> _controllers;
  late List<Animation<double>> _scaleAnimations;
  late List<Animation<double>> _fadeAnimations;

  @override
  void initState() {
    super.initState();
    _controllers = List.generate(
      widget.items.length,
      (index) => AnimationController(
        duration: const Duration(milliseconds: 200),
        vsync: this,
      ),
    );

    _scaleAnimations = _controllers.map((controller) {
      return Tween<double>(begin: 1.0, end: 1.1).animate(
        CurvedAnimation(parent: controller, curve: Curves.easeOut),
      );
    }).toList();

    _fadeAnimations = _controllers.map((controller) {
      return Tween<double>(begin: 0.0, end: 1.0).animate(
        CurvedAnimation(parent: controller, curve: Curves.easeOut),
      );
    }).toList();

    // Animate the initially selected item
    if (widget.currentIndex < _controllers.length) {
      _controllers[widget.currentIndex].forward();
    }
  }

  @override
  void didUpdateWidget(FloatingBottomBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentIndex != widget.currentIndex) {
      // Reverse old selection
      if (oldWidget.currentIndex < _controllers.length) {
        _controllers[oldWidget.currentIndex].reverse();
      }
      // Forward new selection
      if (widget.currentIndex < _controllers.length) {
        _controllers[widget.currentIndex].forward();
      }
    }
  }

  @override
  void dispose() {
    for (var controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const selectedColor = Color(0xFF2EF2C7); // Brand Green Accent
    final unselectedColor = Colors.white.withOpacity(0.55); // Secondary Text Color
    final bottomPadding = MediaQuery.paddingOf(context).bottom;
    
    return Material(
      color: Colors.white.withOpacity(0.04), // Subtle Light Grey Glass Effect
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            height: 64,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: List.generate(widget.items.length, (index) {
                final item = widget.items[index];
                final isSelected = index == widget.currentIndex;

                return Expanded(
                  child: GestureDetector(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      widget.onTap(index);
                    },
                    child: AnimatedBuilder(
                      animation: _controllers[index],
                      builder: (context, child) {
                        return Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              isSelected ? item.icon : item.inactiveIcon,
                              color: isSelected ? selectedColor : unselectedColor,
                              size: 24,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              item.title,
                              style: TextStyle(
                                color: isSelected ? selectedColor : unselectedColor,
                                fontSize: 11,
                                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                                height: 1.1,
                                letterSpacing: 0.1,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                );
              }),
            ),
          ),
          // System Gesture / Safe Area Space
          SizedBox(height: bottomPadding > 0 ? bottomPadding : 10),
        ],
      ),
    );
  }
}

class FloatingBottomBarItem {
  final IconData icon;
  final IconData inactiveIcon;
  final String title;

  const FloatingBottomBarItem({
    required this.icon,
    required this.inactiveIcon,
    required this.title,
  });
}
