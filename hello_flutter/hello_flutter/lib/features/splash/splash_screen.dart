import 'package:flutter/material.dart';
import 'dart:math' as math;
import '../../core/theme.dart';
import '../../core/supabase_config.dart';
import '../../services/auth_service.dart';
import '../dashboard/dashboard_screen.dart';
import '../auth/auth_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late AnimationController _fadeController;
  late AnimationController _scaleController;
  late AnimationController _pulseController;
  late AnimationController _slideController;
  
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;
  late Animation<double> _pulseAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _initializeAnimations();
    _startAnimationSequence();
  }
  
  void _initializeAnimations() {
    // Fade animation
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _fadeAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _fadeController, curve: Curves.easeOutCubic),
    );

    // Scale animation for logo
    _scaleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _scaleAnimation = Tween<double>(begin: 0.5, end: 1.0).animate(
      CurvedAnimation(parent: _scaleController, curve: Curves.elasticOut),
    );

    // Pulse animation
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);
    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.1).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    // Slide animation for text
    _slideController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.5),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _slideController, curve: Curves.easeOutQuart),
    );
  }
  
  void _startAnimationSequence() {
    _fadeController.forward();
    _scaleController.forward();
    
    Future.delayed(const Duration(milliseconds: 400), () {
      _slideController.forward();
    });

    // Check auth and navigate
    Future.delayed(const Duration(seconds: 2, milliseconds: 500), () {
      _checkAuthAndNavigate();
    });
  }
  
  Future<void> _checkAuthAndNavigate() async {
    if (!mounted) return;
    
    Widget destination;
    
    // Check if Supabase is configured
    if (!SupabaseConfig.isConfigured) {
      // If Supabase not configured, go directly to dashboard (development mode)
      destination = const DashboardScreen();
    } else {
      // Check for existing session
      final authService = AuthService();
      final user = await authService.checkSession();
      
      if (user != null && user.isApproved) {
        destination = const DashboardScreen();
      } else {
        destination = const AuthScreen();
      }
    }
    
    if (!mounted) return;
    
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => destination,
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(
            opacity: animation,
            child: child,
          );
        },
        transitionDuration: const Duration(milliseconds: 500),
      ),
    );
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _scaleController.dispose();
    _pulseController.dispose();
    _slideController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;
    final logoSize = math.min(screenWidth * 0.35, 160.0);

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppTheme.backgroundColor,
              AppTheme.primaryColor.withValues(alpha: 0.05),
              AppTheme.accentColor.withValues(alpha: 0.03),
            ],
          ),
        ),
        child: Stack(
          children: [
            // Background decorative circles
            _buildBackgroundCircles(screenWidth, screenHeight),
            
            // Main content
            Center(
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Logo with scale and pulse animation
                    ScaleTransition(
                      scale: _scaleAnimation,
                      child: AnimatedBuilder(
                        animation: _pulseAnimation,
                        builder: (context, child) {
                          return Transform.scale(
                            scale: _pulseAnimation.value,
                            child: _buildLogo(logoSize),
                          );
                        },
                      ),
                    ),

                    SizedBox(height: screenHeight * 0.04),

                    // App Name with slide animation
                    SlideTransition(
                      position: _slideAnimation,
                      child: _buildAppName(screenWidth),
                    ),

                    SizedBox(height: screenHeight * 0.015),

                    // Tagline with slide animation
                    SlideTransition(
                      position: _slideAnimation,
                      child: _buildTagline(screenWidth),
                    ),

                    SizedBox(height: screenHeight * 0.08),

                    // Custom loading indicator
                    _buildLoadingIndicator(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildBackgroundCircles(double screenWidth, double screenHeight) {
    return Stack(
      children: [
        Positioned(
          top: -screenHeight * 0.15,
          right: -screenWidth * 0.2,
          child: Container(
            width: screenWidth * 0.6,
            height: screenWidth * 0.6,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  AppTheme.primaryLight.withValues(alpha: 0.15),
                  AppTheme.primaryLight.withValues(alpha: 0.0),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          bottom: -screenHeight * 0.1,
          left: -screenWidth * 0.15,
          child: Container(
            width: screenWidth * 0.5,
            height: screenWidth * 0.5,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  AppTheme.accentColor.withValues(alpha: 0.12),
                  AppTheme.accentColor.withValues(alpha: 0.0),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
  
  Widget _buildLogo(double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: AppTheme.primaryGradient,
        boxShadow: [
          BoxShadow(
            color: AppTheme.primaryColor.withValues(alpha: 0.4),
            blurRadius: 30,
            offset: const Offset(0, 15),
          ),
          BoxShadow(
            color: AppTheme.accentColor.withValues(alpha: 0.2),
            blurRadius: 60,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Center(
        child: Icon(
          Icons.account_balance_rounded,
          size: size * 0.45,
          color: Colors.white,
        ),
      ),
    );
  }
  
  Widget _buildAppName(double screenWidth) {
    return ShaderMask(
      shaderCallback: (bounds) {
        return const LinearGradient(
          colors: [
            AppTheme.primaryDark,
            AppTheme.primaryColor,
          ],
        ).createShader(bounds);
      },
      child: Text(
        "Accountifier",
        style: TextStyle(
          fontFamily: "Poppins",
          fontSize: math.min(screenWidth * 0.09, 42),
          fontWeight: FontWeight.w700,
          color: Colors.white,
          letterSpacing: 1,
        ),
      ),
    );
  }
  
  Widget _buildTagline(double screenWidth) {
    return Text(
      "Accounts now in your pockets",
      style: TextStyle(
        fontFamily: "Poppins",
        fontSize: math.min(screenWidth * 0.04, 18),
        color: AppTheme.textSecondary,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.8,
      ),
    );
  }
  
  Widget _buildLoadingIndicator() {
    return SizedBox(
      width: 40,
      height: 40,
      child: CircularProgressIndicator(
        strokeWidth: 3,
        valueColor: AlwaysStoppedAnimation<Color>(
          AppTheme.primaryColor.withValues(alpha: 0.7),
        ),
      ),
    );
  }
}
