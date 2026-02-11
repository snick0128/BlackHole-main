import 'dart:math';
import 'package:soul/Helpers/config.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';

class GradientContainer extends StatefulWidget {
  final Widget? child;
  final bool? opacity;
  const GradientContainer({required this.child, this.opacity});

  // Predefined themes for the session
  static final List<List<Color>> _themes = [
    [const Color(0xFF0F1621), const Color(0xFF14202E), const Color(0xFF0F1621)], // Deep Navy
    [const Color(0xFF0F111E), const Color(0xFF1C1625), const Color(0xFF0F111E)], // Deep Purple
    [const Color(0xFF0C1412), const Color(0xFF0D2520), const Color(0xFF0C1412)], // Deep Teal
    [const Color(0xFF111111), const Color(0xFF202020), const Color(0xFF111111)], // Charcoal
  ];

  static List<Color>? _selectedTheme;

  @override
  _GradientContainerState createState() => _GradientContainerState();
}

class _GradientContainerState extends State<GradientContainer> {
  MyTheme currentTheme = GetIt.I<MyTheme>();

  @override
  void initState() {
    super.initState();
    // Randomly select ONE theme if not already selected for this session
    GradientContainer._selectedTheme ??= GradientContainer._themes[Random().nextInt(GradientContainer._themes.length)];
  }

  @override
  Widget build(BuildContext context) {
    if (Theme.of(context).brightness == Brightness.light) {
      return Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xfff5f9ff),
              Colors.white,
            ],
          ),
        ),
        child: widget.child,
      );
    }

    // Randomized but Persistent Vertical Gradient for Home Identity
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: GradientContainer._selectedTheme!,
          stops: const [0.0, 0.5, 1.0],
        ),
      ),
      child: widget.child,
    );
  }
}

class BottomGradientContainer extends StatefulWidget {
  final Widget child;
  final EdgeInsetsGeometry? margin;
  final EdgeInsetsGeometry? padding;
  final BorderRadiusGeometry? borderRadius;
  const BottomGradientContainer({
    required this.child,
    this.margin,
    this.padding,
    this.borderRadius,
  });
  @override
  _BottomGradientContainerState createState() =>
      _BottomGradientContainerState();
}

class _BottomGradientContainerState extends State<BottomGradientContainer> {
  MyTheme currentTheme = GetIt.I<MyTheme>();
  @override
  Widget build(BuildContext context) {
    return Container(
      margin: widget.margin ?? const EdgeInsets.fromLTRB(25, 0, 25, 25),
      padding: widget.padding ?? const EdgeInsets.fromLTRB(10, 15, 10, 15),
      decoration: BoxDecoration(
        borderRadius: widget.borderRadius ??
            const BorderRadius.all(Radius.circular(15.0)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: Theme.of(context).brightness == Brightness.dark
              ? currentTheme.getBottomGradient()
              : [
                  Colors.white,
                  Theme.of(context).canvasColor,
                ],
        ),
      ),
      child: widget.child,
    );
  }
}

class GradientCard extends StatefulWidget {
  final Widget child;
  final BorderRadius? radius;
  final double? elevation;
  const GradientCard({
    required this.child,
    this.radius,
    this.elevation,
  });
  @override
  _GradientCardState createState() => _GradientCardState();
}

class _GradientCardState extends State<GradientCard> {
  MyTheme currentTheme = GetIt.I<MyTheme>();
  @override
  Widget build(BuildContext context) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Card(
      elevation: widget.elevation ?? 0,
      color: isDark ? const Color(0xFF121212) : null,
      shape: RoundedRectangleBorder(
        borderRadius: widget.radius ?? BorderRadius.circular(10.0),
        side: isDark 
          ? BorderSide(color: Colors.white.withOpacity(0.04), width: 1.0)
          : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      child: widget.child,
    );
  }
}
