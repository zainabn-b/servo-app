import 'package:flutter/material.dart';
import 'demo_login_screen.dart';
import 'ui/servo_theme.dart';

class DemoWelcomeScreen extends StatefulWidget {
  const DemoWelcomeScreen({super.key});

  @override
  State<DemoWelcomeScreen> createState() => _DemoWelcomeScreenState();
}

class _DemoWelcomeScreenState extends State<DemoWelcomeScreen> {
  final PageController _pageController = PageController();
  int _page = 0;

  static const Color navy = ServoColors.navy;
  static const Color blue = ServoColors.primary;
  static const Color pale = ServoColors.background;

  final List<_IntroSlide> _slides = const [
    _IntroSlide(
      eyebrow: 'WELCOME TO SERVO',
      title: 'Trusted Home Services',
      description:
          'Book skilled, verified professionals for repairs and maintenance at your doorstep.',
      icon: Icons.home_repair_service_rounded,
      secondaryIcon: Icons.verified_rounded,
      tag: 'Reliable professionals',
    ),
    _IntroSlide(
      eyebrow: 'EVERYTHING IN ONE PLACE',
      title: 'Multiple Home Services',
      description:
          'Electricians, plumbers, cleaning experts, AC technicians and more — all in one app.',
      icon: Icons.handyman_rounded,
      secondaryIcon: Icons.build_circle_rounded,
      tag: 'Services for every home',
    ),
    _IntroSlide(
      eyebrow: 'SIMPLE. FAST. CONVENIENT.',
      title: 'Book Services Instantly',
      description:
          'Choose a service, select a professional and follow your booking from start to finish.',
      icon: Icons.event_available_rounded,
      secondaryIcon: Icons.location_on_rounded,
      tag: 'Book in a few taps',
    ),
  ];

  void _openLogin(String role) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => DemoLoginScreen(role: role)),
    );
  }

  void _next() {
    if (_page < _slides.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOutCubic,
      );
    } else {
      _openLogin('customer');
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: pale,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFFF6F9FF), Color(0xFFE9F2FF)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 14, 22, 18),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const ServoBrandMark(size: 42, radius: 13),
                        const SizedBox(width: 11),
                        const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'ServO',
                              style: TextStyle(
                                color: navy,
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.5,
                              ),
                            ),
                            Text(
                              'Services at Your Doorstep',
                              style: TextStyle(
                                color: ServoColors.textMuted,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const Spacer(),
                        if (_page < _slides.length - 1)
                          TextButton(
                            onPressed:
                                () => _pageController.animateToPage(
                                  _slides.length - 1,
                                  duration: const Duration(milliseconds: 300),
                                  curve: Curves.easeInOut,
                                ),
                            child: const Text('Skip'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: PageView.builder(
                        controller: _pageController,
                        itemCount: _slides.length,
                        onPageChanged: (value) => setState(() => _page = value),
                        itemBuilder: (context, index) {
                          final slide = _slides[index];
                          return _SlideView(slide: slide);
                        },
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(
                        _slides.length,
                        (index) => AnimatedContainer(
                          duration: const Duration(milliseconds: 240),
                          curve: Curves.easeOutCubic,
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          width: _page == index ? 28 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color:
                                _page == index
                                    ? blue
                                    : const Color(0xFFB9D3F5),
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        onPressed: _next,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: blue,
                          foregroundColor: Colors.white,
                          elevation: 2,
                          shadowColor: blue.withValues(alpha: 0.35),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              _page == _slides.length - 1
                                  ? 'Get Started'
                                  : 'Next',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Icon(Icons.arrow_forward_rounded, size: 19),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _openLogin('customer'),
                            icon: const Icon(
                              Icons.person_outline_rounded,
                              size: 18,
                            ),
                            label: const Text(
                              'Customer Login',
                              overflow: TextOverflow.ellipsis,
                            ),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 13,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _openLogin('technician'),
                            icon: const Icon(Icons.handyman_outlined, size: 18),
                            label: const Text(
                              'Technician Login',
                              overflow: TextOverflow.ellipsis,
                            ),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 13,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    TextButton.icon(
                      onPressed: () => _openLogin('admin'),
                      icon: const Icon(
                        Icons.admin_panel_settings_outlined,
                        size: 17,
                      ),
                      label: const Text('Admin Login'),
                      style: TextButton.styleFrom(
                        foregroundColor: navy,
                        textStyle: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _IntroSlide {
  final String eyebrow;
  final String title;
  final String description;
  final IconData icon;
  final IconData secondaryIcon;
  final String tag;

  const _IntroSlide({
    required this.eyebrow,
    required this.title,
    required this.description,
    required this.icon,
    required this.secondaryIcon,
    required this.tag,
  });
}

class _SlideView extends StatelessWidget {
  final _IntroSlide slide;

  const _SlideView({required this.slide});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxHeight < 420;
        final artworkHeight =
            compact
                ? (constraints.maxHeight * 0.42).clamp(92.0, 148.0).toDouble()
                : 290.0;
        final bubbleSize = compact ? artworkHeight * 0.30 : 54.0;

        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: double.infinity,
              height: artworkHeight,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [
                    Color(0xFFE0ECFF),
                    Color(0xFFFFFFFF),
                    Color(0xFFCDE2FF),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(compact ? 22 : 30),
                border: Border.all(color: Colors.white, width: 2.5),
                boxShadow: [
                  BoxShadow(
                    color: ServoColors.primary.withValues(alpha: 0.12),
                    blurRadius: 28,
                    offset: const Offset(0, 14),
                  ),
                ],
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned(
                    top: compact ? artworkHeight * 0.1 : 24,
                    left: compact ? artworkHeight * 0.1 : 24,
                    child: _bubble(
                      Icons.home_rounded,
                      const Color(0xFF7BB3FF),
                      size: bubbleSize,
                    ),
                  ),
                  Positioned(
                    bottom: compact ? artworkHeight * 0.1 : 28,
                    right: compact ? artworkHeight * 0.1 : 28,
                    child: _bubble(
                      slide.secondaryIcon,
                      ServoColors.primary,
                      size: bubbleSize,
                    ),
                  ),
                  Container(
                    width: compact ? artworkHeight * 0.56 : 168,
                    height: compact ? artworkHeight * 0.56 : 168,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.94),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: ServoColors.primary.withValues(alpha: 0.15),
                          blurRadius: 24,
                        ),
                      ],
                    ),
                    child: Icon(
                      slide.icon,
                      size: compact ? artworkHeight * 0.30 : 86,
                      color: ServoColors.primary,
                    ),
                  ),
                  Positioned(
                    bottom: compact ? artworkHeight * 0.08 : 22,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Container(
                        padding:
                            compact
                                ? const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                )
                                : const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 8,
                                ),
                        decoration: BoxDecoration(
                          color: ServoColors.navy,
                          borderRadius: BorderRadius.circular(30),
                          boxShadow: [
                            BoxShadow(
                              color: ServoColors.navy.withValues(alpha: 0.2),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Text(
                          slide.tag,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: compact ? 10 : 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: compact ? 10 : 30),
            Text(
              slide.eyebrow,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: ServoColors.primary,
                fontSize: 11,
                letterSpacing: 2,
                fontWeight: FontWeight.w900,
              ),
            ),
            SizedBox(height: compact ? 4 : 10),
            Text(
              slide.title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: ServoColors.navy,
                fontSize: compact ? 21 : 27,
                height: 1.15,
                letterSpacing: -0.4,
                fontWeight: FontWeight.w900,
              ),
            ),
            SizedBox(height: compact ? 6 : 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                slide.description,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: ServoColors.textSecondary,
                  fontSize: compact ? 11.5 : 14,
                  height: compact ? 1.3 : 1.55,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _bubble(IconData icon, Color color, {required double size}) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(size * 0.34),
      ),
      child: Icon(icon, color: color, size: size * 0.54),
    );
  }
}
