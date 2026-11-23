import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  Timer? _timer;
  bool _minDelayPassed = false;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(milliseconds: 2000), () {
      if (mounted) {
        setState(() {
          _minDelayPassed = true;
        });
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
    // Wait until auth has resolved
    if (auth.status == AuthStatus.uninitialized || auth.status == AuthStatus.loading) {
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    context.watch<AuthProvider>();

    return Scaffold(
      backgroundColor: AppColors.primary,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: AppColors.primaryDark,
                borderRadius: BorderRadius.circular(AppSpacing.radiusXl),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.18),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: const Icon(
                Icons.search_rounded,
                color: AppColors.surfaceWhite,
                size: 48,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            const Text(
              'FindIt',
              style: TextStyle(
                color: AppColors.surfaceWhite,
                fontSize: 34,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            const Text(
              'Find what was lost',
              style: TextStyle(
                color: AppColors.primarySurface,
                fontSize: 16,
                fontWeight: FontWeight.w400,
                letterSpacing: 0.1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
