import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/buildpro_widgets.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;
  late final Animation<double> _fade;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);
    _scale = Tween<double>(
      begin: 0.93,
      end: 1.04,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
    _fade = Tween<double>(
      begin: 0.76,
      end: 1,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.navy,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned(
              top: -110,
              right: -85,
              child: _GlowCircle(size: 270, color: AppColors.orange),
            ),
            Positioned(
              bottom: 60,
              left: -150,
              child: _GlowCircle(size: 300, color: const Color(0xFF31507B)),
            ),
            LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxHeight < 650;
                return SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(26, 34, 26, 26),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              AnimatedBuilder(
                                animation: _controller,
                                builder: (context, child) => Opacity(
                                  opacity: _fade.value,
                                  child: Transform.scale(
                                    scale: _scale.value,
                                    child: Container(
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(20),
                                        boxShadow: [
                                          BoxShadow(
                                            color: AppColors.orange.withValues(
                                              alpha: 0.36,
                                            ),
                                            blurRadius: 28,
                                            spreadRadius: 1,
                                          ),
                                        ],
                                      ),
                                      child: const BrandMark(size: 60),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 15),
                              const Text(
                                'BuildPro',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 28,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.6,
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: compact ? 22 : 90),
                          Container(
                            height: compact ? 170 : 230,
                            width: double.infinity,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF243550), Color(0xFF17243A)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(28),
                              border: Border.all(color: Colors.white12),
                            ),
                            child: Stack(
                              children: [
                                Positioned(
                                  right: 12,
                                  bottom: 0,
                                  child: Icon(
                                    Icons.location_city_rounded,
                                    size: 190,
                                    color: Colors.white.withValues(alpha: 0.08),
                                  ),
                                ),
                                Positioned(
                                  right: 42,
                                  top: 34,
                                  child: Icon(
                                    Icons.apartment_rounded,
                                    size: 128,
                                    color: AppColors.orange.withValues(
                                      alpha: 0.95,
                                    ),
                                  ),
                                ),
                                const Positioned(
                                  left: 22,
                                  bottom: 25,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      _MiniTag(
                                        label: 'BUILT FOR THE PEOPLE WHO BUILD',
                                      ),
                                      SizedBox(height: 13),
                                      Text(
                                        'Every site.\nUnder control.',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 25,
                                          fontWeight: FontWeight.w800,
                                          height: 1.12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          SizedBox(height: compact ? 18 : 32),
                          const Text(
                            'Smart Construction &\nContractor Management',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 27,
                              height: 1.25,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 11),
                          Text(
                            'Your projects, people and payments — all in one place.',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.68),
                              fontSize: 14,
                              height: 1.5,
                            ),
                          ),
                          SizedBox(height: compact ? 15 : 23),
                          const _LoadingDots(),
                          SizedBox(height: compact ? 16 : 25),
                          SizedBox(
                            width: double.infinity,
                            height: 56,
                            child: FilledButton(
                              onPressed: context.read<AppProvider>().begin,
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.orange,
                                foregroundColor: AppColors.navy,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                textStyle: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                ),
                              ),
                              child: const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text('Get started'),
                                  SizedBox(width: 9),
                                  Icon(Icons.arrow_forward_rounded, size: 19),
                                ],
                              ),
                            ),
                          ),
                          Center(
                            child: TextButton(
                              onPressed: context
                                  .read<AppProvider>()
                                  .openPreview,
                              child: Text(
                                'Explore the preview',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.72),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _GlowCircle extends StatelessWidget {
  const _GlowCircle({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: RadialGradient(
        colors: [color.withValues(alpha: 0.15), Colors.transparent],
      ),
    ),
  );
}

class _MiniTag extends StatelessWidget {
  const _MiniTag({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
    decoration: BoxDecoration(
      color: AppColors.orange.withValues(alpha: 0.15),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: const TextStyle(
        color: AppColors.orange,
        fontSize: 8,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.8,
      ),
    ),
  );
}

class _LoadingDots extends StatefulWidget {
  const _LoadingDots();

  @override
  State<_LoadingDots> createState() => _LoadingDotsState();
}

class _LoadingDotsState extends State<_LoadingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, child) => Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(3, (index) {
        final active = ((_controller.value * 3).floor() % 3) == index;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          margin: const EdgeInsets.only(right: 6),
          width: active ? 19 : 6,
          height: 6,
          decoration: BoxDecoration(
            color: active ? AppColors.orange : Colors.white24,
            borderRadius: BorderRadius.circular(6),
          ),
        );
      }),
    ),
  );
}
