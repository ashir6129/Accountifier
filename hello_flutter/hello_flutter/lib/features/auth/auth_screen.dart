import 'package:flutter/material.dart';
import '../../core/theme.dart';
import '../../services/auth_service.dart';
import '../dashboard/dashboard_screen.dart';
import 'user_access_request_screen.dart';
import 'pending_approval_screen.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> with SingleTickerProviderStateMixin {
  final AuthService _authService = AuthService();
  bool _isLoading = false;
  String? _errorMessage;
  bool _showUserLogin = false;

  // User login form controllers
  final _emailController = TextEditingController();
  final _adminCodeController = TextEditingController();
  final _authCodeController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  late AnimationController _animController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _fadeAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOut),
    );
    _slideAnimation = Tween<Offset>(begin: const Offset(0, 0.3), end: Offset.zero).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic),
    );
    _animController.forward();
  }

  @override
  void dispose() {
    _animController.dispose();
    _emailController.dispose();
    _adminCodeController.dispose();
    _authCodeController.dispose();
    super.dispose();
  }

  Future<void> _signInAsAdmin() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final result = await _authService.signInAsAdmin();

    if (!mounted) return;

    setState(() => _isLoading = false);

    if (result.success) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const DashboardScreen()),
      );
    } else {
      setState(() => _errorMessage = result.message);
    }
  }

  Future<void> _signInAsUser() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final result = await _authService.signInWithAuthCode(
      email: _emailController.text.trim(),
      authCode: _authCodeController.text.trim(),
      adminCode: _adminCodeController.text.trim(),
    );

    if (!mounted) return;

    setState(() => _isLoading = false);

    if (result.success) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const DashboardScreen()),
      );
    } else if (result.status == AuthStatus.pending) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => PendingApprovalScreen(
            email: _emailController.text.trim(),
            message: result.message ?? 'Your access is pending admin approval.',
          ),
        ),
      );
    } else {
      setState(() => _errorMessage = result.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isSmallScreen = screenWidth < 600;

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: isSmallScreen ? 24 : 48,
              vertical: 32,
            ),
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: SlideTransition(
                position: _slideAnimation,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 450),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Logo section
                      _buildLogo(isSmallScreen),
                      SizedBox(height: isSmallScreen ? 32 : 48),

                      // Welcome text
                      _buildWelcomeSection(isSmallScreen),
                      SizedBox(height: isSmallScreen ? 32 : 48),

                      // Toggle between admin and user views
                      if (!_showUserLogin) ...[
                        // Admin sign in button
                        _buildAdminSignInButton(isSmallScreen),
                        const SizedBox(height: 16),

                        // User sign in button
                        _buildUserSignInToggle(isSmallScreen),
                        const SizedBox(height: 16),

                        // Request access button
                        _buildRequestAccessButton(isSmallScreen),
                      ] else ...[
                        // User login form
                        _buildUserLoginForm(isSmallScreen),
                        const SizedBox(height: 16),

                        // Back to main options
                        _buildBackButton(isSmallScreen),
                      ],

                      const SizedBox(height: 24),

                      // Error message
                      if (_errorMessage != null) _buildErrorMessage(),

                      // Info section
                      _buildInfoSection(isSmallScreen),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLogo(bool isSmallScreen) {
    final logoSize = isSmallScreen ? 80.0 : 100.0;
    return Column(
      children: [
        Container(
          width: logoSize,
          height: logoSize,
          decoration: BoxDecoration(
            gradient: AppTheme.primaryGradient,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: AppTheme.primaryColor.withOpacity(0.4),
                blurRadius: 24,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Icon(
            Icons.account_balance_rounded,
            size: logoSize * 0.45,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 20),
        Text(
          "Accountifier",
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: isSmallScreen ? 28 : 36,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
            letterSpacing: 0.5,
          ),
        ),
      ],
    );
  }

  Widget _buildWelcomeSection(bool isSmallScreen) {
    return Column(
      children: [
        Text(
          "Welcome Back",
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: isSmallScreen ? 22 : 28,
            fontWeight: FontWeight.w600,
            color: AppTheme.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          _showUserLogin 
              ? "Sign in with your secure access code"
              : "Sign in to continue managing your accounts",
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: isSmallScreen ? 14 : 16,
            color: AppTheme.textSecondary,
            height: 1.5,
          ),
        ),
      ],
    );
  }

  Widget _buildAdminSignInButton(bool isSmallScreen) {
    return Container(
      decoration: BoxDecoration(
        gradient: AppTheme.primaryGradient,
        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
        boxShadow: AppTheme.buttonShadow,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _isLoading ? null : _signInAsAdmin,
          borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
          child: Padding(
            padding: EdgeInsets.symmetric(
              vertical: isSmallScreen ? 16 : 18,
              horizontal: 24,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (_isLoading)
                  const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2.5,
                    ),
                  )
                else ...[
                  Image.network(
                    'https://www.google.com/favicon.ico',
                    width: 24,
                    height: 24,
                    errorBuilder: (_, __, ___) => const Icon(
                      Icons.g_mobiledata,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    "Sign in as Admin",
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: isSmallScreen ? 15 : 16,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildUserSignInToggle(bool isSmallScreen) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
        border: Border.all(color: AppTheme.primaryColor, width: 1.5),
        boxShadow: AppTheme.softShadow,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => setState(() => _showUserLogin = true),
          borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
          child: Padding(
            padding: EdgeInsets.symmetric(
              vertical: isSmallScreen ? 16 : 18,
              horizontal: 24,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.vpn_key_rounded,
                  color: AppTheme.primaryColor,
                  size: 24,
                ),
                const SizedBox(width: 12),
                Text(
                  "Sign in as User",
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: isSmallScreen ? 15 : 16,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.primaryColor,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRequestAccessButton(bool isSmallScreen) {
    return TextButton.icon(
      onPressed: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const UserAccessRequestScreen()),
        );
      },
      icon: Icon(Icons.person_add_alt_1_rounded, color: AppTheme.textSecondary),
      label: Text(
        "Request Access",
        style: TextStyle(
          fontFamily: 'Poppins',
          fontSize: isSmallScreen ? 14 : 15,
          color: AppTheme.textSecondary,
        ),
      ),
    );
  }

  Widget _buildUserLoginForm(bool isSmallScreen) {
    return Form(
      key: _formKey,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
          boxShadow: AppTheme.cardShadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              "User Sign In",
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 20),

            // Email field
            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                labelText: "Email",
                hintText: "Enter your email",
                prefixIcon: Icon(Icons.email_outlined, color: AppTheme.primaryColor),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please enter your email';
                }
                if (!value.contains('@')) {
                  return 'Please enter a valid email';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),

            // Admin Code field
            TextFormField(
              controller: _adminCodeController,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                labelText: "Admin Code",
                hintText: "ACC-XXXXXXXX",
                prefixIcon: Icon(Icons.business_outlined, color: AppTheme.primaryColor),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please enter the admin code';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),

            // Auth Code field
            TextFormField(
              controller: _authCodeController,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                labelText: "Authentication Code",
                hintText: "XXXX-XXXX-XXXX-XXXX",
                prefixIcon: Icon(Icons.vpn_key_outlined, color: AppTheme.primaryColor),
                helperText: "Your secure code provided by admin",
                helperStyle: TextStyle(color: AppTheme.textLight),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please enter your authentication code';
                }
                return null;
              },
            ),
            const SizedBox(height: 24),

            // Sign in button
            Container(
              decoration: BoxDecoration(
                gradient: AppTheme.primaryGradient,
                borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                boxShadow: AppTheme.buttonShadow,
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: _isLoading ? null : _signInAsUser,
                  borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (_isLoading)
                          const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2.5,
                            ),
                          )
                        else ...[
                          const Icon(Icons.login_rounded, color: Colors.white),
                          const SizedBox(width: 12),
                          const Text(
                            "Sign In",
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBackButton(bool isSmallScreen) {
    return TextButton.icon(
      onPressed: () => setState(() {
        _showUserLogin = false;
        _errorMessage = null;
      }),
      icon: Icon(Icons.arrow_back_rounded, color: AppTheme.textSecondary),
      label: Text(
        "Back to Sign In Options",
        style: TextStyle(
          fontFamily: 'Poppins',
          fontSize: isSmallScreen ? 14 : 15,
          color: AppTheme.textSecondary,
        ),
      ),
    );
  }

  Widget _buildErrorMessage() {
    return Container(
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: AppTheme.errorColor.withOpacity(0.1),
        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
        border: Border.all(color: AppTheme.errorColor.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, color: AppTheme.errorColor, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              _errorMessage!,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 14,
                color: AppTheme.errorColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoSection(bool isSmallScreen) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.primaryColor.withOpacity(0.05),
        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
        border: Border.all(color: AppTheme.primaryColor.withOpacity(0.1)),
      ),
      child: Column(
        children: [
          Icon(
            Icons.info_outline_rounded,
            color: AppTheme.primaryColor,
            size: 24,
          ),
          const SizedBox(height: 12),
          Text(
            _showUserLogin
                ? "Enter your email, admin code, and the secure authentication code provided by your admin."
                : "Admin accounts use Google Sign-In.\nUsers sign in with a secure code provided by their Admin.",
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: isSmallScreen ? 12 : 13,
              color: AppTheme.textSecondary,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}
