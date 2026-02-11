import 'dart:math' as math;
import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:soul/CustomWidgets/gradient_containers.dart';
import 'package:soul/CustomWidgets/on_hover.dart';
import 'package:soul/Helpers/web_helper.dart';

class SpeedDialCarousel extends StatefulWidget {
  final List items;
  final void Function(int) onTap;
  final EdgeInsetsGeometry padding;
  const SpeedDialCarousel({
    super.key,
    required this.items,
    required this.onTap,
    this.padding = const EdgeInsets.symmetric(horizontal: 12),
  });

  @override
  State<SpeedDialCarousel> createState() => _SpeedDialCarouselState();
}

class _SpeedDialCarouselState extends State<SpeedDialCarousel> {
  late final PageController _controller;
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    _controller = PageController(
      viewportFraction: 0.74,
      initialPage: 0,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  int? _extractPlayCount(Map item) {
    final candidates = [
      item['play_count'],
      item['playCount'],
      item['more_info']?['play_count'],
      item['more_info']?['playCount'],
    ];
    for (final value in candidates) {
      if (value == null) continue;
      final parsed = int.tryParse(value.toString());
      if (parsed != null && parsed > 0) return parsed;
    }
    return null;
  }

  bool _shouldShowPlayCounts(List items) {
    if (items.isEmpty) return false;
    for (final item in items) {
      if (_extractPlayCount(item as Map) == null) return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final showPlayCounts = _shouldShowPlayCounts(widget.items);
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth;
        final cardWidth = math.min(260.0, maxWidth * 0.64);
        final cardHeight = cardWidth * 1.25;
        return SizedBox(
          height: cardHeight + 30,
          child: PageView.builder(
            controller: _controller,
            itemCount: widget.items.length,
            physics: const PageScrollPhysics(),
            onPageChanged: (index) {
              setState(() => _currentIndex = index);
            },
            padEnds: false,
            itemBuilder: (context, index) {
              final Map item = widget.items[index] as Map;
              return AnimatedBuilder(
                animation: _controller,
                builder: (context, child) {
                  double page = _currentIndex.toDouble();
                  if (_controller.hasClients &&
                      _controller.position.haveDimensions) {
                    page = _controller.page ?? _currentIndex.toDouble();
                  }
                  final distance = (page - index).abs().clamp(0.0, 1.0);
                  final scale = 1.05 - (distance * 0.1);
                  final lift = 10.0 * (1.0 - distance);
                  return Transform.translate(
                    offset: Offset(0, -lift),
                    child: Transform.scale(
                      scale: scale,
                      child: child,
                    ),
                  );
                },
                child: Padding(
                  padding: widget.padding,
                  child: SpeedDialCard(
                    item: item,
                    width: cardWidth,
                    height: cardHeight,
                    isActive: index == _currentIndex,
                    showPlayCounts: showPlayCounts,
                    onTap: () => widget.onTap(index),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class SpeedDialCard extends StatefulWidget {
  final Map item;
  final double width;
  final double height;
  final bool isActive;
  final bool showPlayCounts;
  final VoidCallback onTap;
  const SpeedDialCard({
    super.key,
    required this.item,
    required this.width,
    required this.height,
    required this.isActive,
    required this.showPlayCounts,
    required this.onTap,
  });

  @override
  State<SpeedDialCard> createState() => _SpeedDialCardState();
}

class _SpeedDialCardState extends State<SpeedDialCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _waveController;

  @override
  void initState() {
    super.initState();
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _waveController.dispose();
    super.dispose();
  }

  String _formatString(String? text) {
    return text == null || text == 'null'
        ? ''
        : text
            .replaceAll('&amp;', '&')
            .replaceAll('&#039;', "'")
            .replaceAll('&quot;', '"')
            .trim();
  }

  String _title(Map item) {
    return _formatString(item['title']?.toString()) != ''
        ? _formatString(item['title']?.toString())
        : _formatString(item['name']?.toString());
  }

  int? _extractPlayCount(Map item) {
    final candidates = [
      item['play_count'],
      item['playCount'],
      item['more_info']?['play_count'],
      item['more_info']?['playCount'],
    ];
    for (final value in candidates) {
      if (value == null) continue;
      final parsed = int.tryParse(value.toString());
      if (parsed != null && parsed > 0) return parsed;
    }
    return null;
  }

  String _formatCount(int count) {
    if (count >= 1000000) {
      return '${(count / 1000000).toStringAsFixed(1)}M';
    }
    if (count >= 1000) {
      return '${(count / 1000).toStringAsFixed(1)}K';
    }
    return count.toString();
  }

  String _subtitle(Map item) {
    if (widget.showPlayCounts) {
      final count = _extractPlayCount(item);
      if (count != null) {
        return '${_formatCount(count)} plays';
      }
    }
    return 'Recently played';
  }

  String _imageUrl(Map item) {
    final raw = (item['image']?.toString() ?? '')
        .replaceAll('http:', 'https:')
        .replaceAll('50x50', '500x500')
        .replaceAll('150x150', '500x500');
    if (raw.isEmpty) return '';
    return kIsWeb
        ? WebHelper.getProxiedUri(Uri.parse(raw)).toString()
        : raw;
  }

  @override
  Widget build(BuildContext context) {
    const surface = Color(0xFF1A1A1F);
    const accent = Color(0xFFE84545);
    const radius = 18.0;
    final heroTag =
        'speed-dial-${widget.item['id'] ?? widget.item['title'] ?? widget.item['name']}';
    return HoverBox(
      child: const SizedBox(),
      builder: (context, isHover, _) {
        final shadow = [
          BoxShadow(
            color: Colors.black.withOpacity(isHover ? 0.65 : 0.5),
            blurRadius: isHover ? 30 : 24,
            spreadRadius: 2,
            offset: Offset(0, isHover ? 16 : 12),
          ),
          if (widget.isActive)
            BoxShadow(
              color: accent.withOpacity(0.28),
              blurRadius: 38,
              spreadRadius: 2,
              offset: const Offset(0, 8),
            ),
        ];
        return MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: widget.onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
              width: widget.width,
              height: widget.height,
              transform: Matrix4.translationValues(0, isHover ? -6 : 0, 0),
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(radius),
                boxShadow: shadow,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(radius),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Hero(
                      tag: heroTag,
                      child: CachedNetworkImage(
                        imageUrl: _imageUrl(widget.item),
                        fit: BoxFit.cover,
                        placeholder: (context, url) =>
                            const _ShimmerPlaceholder(),
                        errorWidget: (context, _, __) => const Image(
                          fit: BoxFit.cover,
                          image: AssetImage('assets/cover.jpg'),
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 180),
                        opacity: isHover ? 1 : 0,
                        child: Container(
                          color: Colors.black.withOpacity(0.2),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: ClipRRect(
                        borderRadius: const BorderRadius.vertical(
                          bottom: Radius.circular(radius),
                        ),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                          child: Container(
                            padding: const EdgeInsets.fromLTRB(14, 24, 14, 14),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  Colors.black.withOpacity(0.75),
                                  Colors.black.withOpacity(0.4),
                                  Colors.transparent,
                                ],
                                begin: Alignment.bottomCenter,
                                end: Alignment.topCenter,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _title(widget.item),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        _subtitle(widget.item),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.white.withOpacity(0.7),
                                        ),
                                      ),
                                    ),
                                    _MiniWaveform(
                                      controller: _waveController,
                                      color: Colors.white.withOpacity(0.75),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 180),
                        opacity: isHover ? 1 : 0,
                        child: Center(
                          child: Container(
                            height: 56,
                            width: 56,
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.65),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withOpacity(0.35),
                                width: 1,
                              ),
                            ),
                            child: const Icon(
                              Icons.play_arrow_rounded,
                              color: Colors.white,
                              size: 36,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class SpeedDialDetailPage extends StatelessWidget {
  final Map item;
  final List related;
  const SpeedDialDetailPage({
    super.key,
    required this.item,
    required this.related,
  });

  String _formatString(String? text) {
    return text == null || text == 'null'
        ? ''
        : text
            .replaceAll('&amp;', '&')
            .replaceAll('&#039;', "'")
            .replaceAll('&quot;', '"')
            .trim();
  }

  String _title(Map item) {
    return _formatString(item['title']?.toString()) != ''
        ? _formatString(item['title']?.toString())
        : _formatString(item['name']?.toString());
  }

  String _artist(Map item) {
    return _formatString(
      item['subtitle']?.toString() ??
          item['artist']?.toString() ??
          item['more_info']?['artistMap']?['primary_artists']?[0]?['name']
              ?.toString(),
    );
  }

  String _imageUrl(Map item) {
    final raw = (item['image']?.toString() ?? '')
        .replaceAll('http:', 'https:')
        .replaceAll('50x50', '500x500')
        .replaceAll('150x150', '500x500');
    if (raw.isEmpty) return '';
    return kIsWeb
        ? WebHelper.getProxiedUri(Uri.parse(raw)).toString()
        : raw;
  }

  @override
  Widget build(BuildContext context) {
    const accent = Color(0xFFE84545);
    final heroTag = 'speed-dial-${item['id'] ?? item['title'] ?? item['name']}';
    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: GestureDetector(
        onVerticalDragEnd: (details) {
          if (details.primaryVelocity != null &&
              details.primaryVelocity! > 300) {
            Navigator.pop(context);
          }
        },
        child: Stack(
          children: [
            Positioned.fill(
              child: const GradientContainer(
                child: SizedBox.expand(),
              ),
            ),
            SafeArea(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 30),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Hero(
                          tag: heroTag,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(26),
                            child: CachedNetworkImage(
                              imageUrl: _imageUrl(item),
                              fit: BoxFit.cover,
                              width:
                                  math.min(320, MediaQuery.of(context).size.width * 0.75),
                              height:
                                  math.min(400, MediaQuery.of(context).size.width * 0.9),
                              placeholder: (context, url) =>
                                  const _ShimmerPlaceholder(),
                              errorWidget: (context, _, __) => const Image(
                                fit: BoxFit.cover,
                                image: AssetImage('assets/cover.jpg'),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        _title(item),
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: -0.4,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _artist(item),
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.white.withOpacity(0.6),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          Container(
                            height: 58,
                            width: 58,
                            decoration: BoxDecoration(
                              color: accent,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: accent.withOpacity(0.4),
                                  blurRadius: 24,
                                  offset: const Offset(0, 10),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.play_arrow_rounded,
                              size: 34,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 16),
                          IconButton(
                            onPressed: () {},
                            icon: const Icon(Icons.favorite_border),
                            color: Colors.white,
                          ),
                          IconButton(
                            onPressed: () {},
                            icon: const Icon(Icons.more_horiz),
                            color: Colors.white,
                          ),
                        ],
                      ),
                      const SizedBox(height: 28),
                      const _SectionHeader(
                        title: 'Related songs',
                        subtitle: 'Same vibe',
                      ),
                      const SizedBox(height: 12),
                      _RelatedRow(items: related),
                      const SizedBox(height: 24),
                      const _SectionHeader(
                        title: 'You might also like',
                        subtitle: 'Personalized picks',
                      ),
                      const SizedBox(height: 12),
                      _RelatedRow(items: related),
                      const SizedBox(height: 24),
                      const _SectionHeader(
                        title: 'Recently played',
                        subtitle: 'Keep the momentum',
                      ),
                      const SizedBox(height: 12),
                      _RelatedRow(items: related),
                      const SizedBox(height: 40),
                      Center(
                        child: Container(
                          height: 5,
                          width: 44,
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.25),
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  const _SectionHeader({
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: TextStyle(
            fontSize: 12,
            color: Colors.white.withOpacity(0.6),
          ),
        ),
      ],
    );
  }
}

class _RelatedRow extends StatelessWidget {
  final List items;
  const _RelatedRow({required this.items});

  String _imageUrl(Map item) {
    final raw = (item['image']?.toString() ?? '')
        .replaceAll('http:', 'https:')
        .replaceAll('50x50', '500x500')
        .replaceAll('150x150', '500x500');
    if (raw.isEmpty) return '';
    return kIsWeb
        ? WebHelper.getProxiedUri(Uri.parse(raw)).toString()
        : raw;
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 120,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final Map item = items[index] as Map;
          return ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: CachedNetworkImage(
              imageUrl: _imageUrl(item),
              fit: BoxFit.cover,
              width: 90,
              height: 120,
              placeholder: (context, url) => const _ShimmerPlaceholder(),
              errorWidget: (context, _, __) => const Image(
                fit: BoxFit.cover,
                image: AssetImage('assets/cover.jpg'),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _MiniWaveform extends StatelessWidget {
  final AnimationController controller;
  final Color color;
  const _MiniWaveform({
    required this.controller,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 34,
      height: 14,
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, child) {
          final t = controller.value;
          return Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              _WaveBar(height: 6 + (t * 6), color: color),
              const SizedBox(width: 2),
              _WaveBar(height: 4 + ((1 - t) * 6), color: color),
              const SizedBox(width: 2),
              _WaveBar(height: 8 + (t * 4), color: color),
            ],
          );
        },
      ),
    );
  }
}

class _WaveBar extends StatelessWidget {
  final double height;
  final Color color;
  const _WaveBar({required this.height, required this.color});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
      width: 3,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }
}

class _ShimmerPlaceholder extends StatefulWidget {
  const _ShimmerPlaceholder();

  @override
  State<_ShimmerPlaceholder> createState() => _ShimmerPlaceholderState();
}

class _ShimmerPlaceholderState extends State<_ShimmerPlaceholder>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                const Color(0xFF1A1A1F),
                const Color(0xFF2A2A33),
                const Color(0xFF1A1A1F),
              ],
              stops: const [0.1, 0.5, 0.9],
              begin: Alignment(-1 + _controller.value * 2, -0.2),
              end: Alignment(1 + _controller.value * 2, 0.2),
            ),
          ),
        );
      },
    );
  }
}
