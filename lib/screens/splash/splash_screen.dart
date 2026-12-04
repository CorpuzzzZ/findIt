import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/admin/admin_design_tokens.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  Timer? _timer;
  bool _minDelayPassed = false;
  bool _navigated = false;
  late final AnimationController _entranceController;

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    )..forward();

    _timer = Timer(const Duration(milliseconds: 2000), () {
      if (mounted) {
        setState(() => _minDelayPassed = true);
        _tryNavigate();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _tryNavigate();
    });
  }

  void _tryNavigate() {
    if (_navigated || !_minDelayPassed || !mounted) return;

    final auth = context.read<AuthProvider>();
    if (auth.status == AuthStatus.uninitialized ||
        auth.status == AuthStatus.loading) {
      return;
    }

    _navigated = true;

    if (auth.isAuthenticated && auth.currentUser != null) {
      if (auth.isAdmin) {
        Navigator.of(context).pushReplacementNamed('/admin-shell');
      } else {
        Navigator.of(context).pushReplacementNamed('/user-shell');
      }
    } else {
      Navigator.of(context).pushReplacementNamed('/login');
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _entranceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    context.watch<AuthProvider>();
    final reduce = AdminMotion.reduceMotion(context);
    final curved = CurvedAnimation(
      parent: _entranceController,
      curve: AdminMotion.easeOut,
    );

    return Scaffold(
      backgroundColor: AdminTokens.primary,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AdminTokens.primary, AdminTokens.primaryDeep],
          ),
        ),
        child: Center(
          child: AnimatedBuilder(
            animation: curved,
            builder: (context, child) {
              final t = curved.value;
              final scale = reduce ? 1.0 : (0.95 + 0.05 * t);
              return Opacity(
                opacity: t,
                child: Transform.scale(scale: scale, child: child),
              );
            },
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 88,
                  height: 88,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.28),
                      width: 1.5,
                    ),
                  ),
                  child: const Icon(
                    Icons.search_rounded,
                    color: Colors.white,
                    size: 46,
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'FindIt',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 34,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.6,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Reuniting what matters',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
