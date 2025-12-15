import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../core/theme.dart';

/// Permission Guard Widget
/// Wraps content and only shows it if the user has permission to access the screen
class PermissionGuard extends StatelessWidget {
  final String screenName;
  final Widget child;
  final Widget? fallback;
  final bool showAccessDenied;

  const PermissionGuard({
    super.key,
    required this.screenName,
    required this.child,
    this.fallback,
    this.showAccessDenied = true,
  });

  @override
  Widget build(BuildContext context) {
    final authService = AuthService();
    final user = authService.currentUser;

    // No user logged in
    if (user == null) {
      return fallback ?? _buildAccessDenied(context, 'Please log in to continue');
    }

    // Admin has access to everything
    if (user.role == UserRole.admin) {
      return child;
    }

    // Check user permission
    if (user.hasPermission(screenName)) {
      return child;
    }

    // No permission
    if (fallback != null) {
      return fallback!;
    }

    if (showAccessDenied) {
      return _buildAccessDenied(context, 'You do not have access to this screen');
    }

    return const SizedBox.shrink();
  }

  Widget _buildAccessDenied(BuildContext context, String message) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 100,
                  height: 100,
                  decoration: BoxDecoration(
                    color: AppTheme.errorColor.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.lock_outline_rounded,
                    size: 50,
                    color: AppTheme.errorColor,
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'Access Denied',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    color: AppTheme.textPrimary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 32),
                ElevatedButton.icon(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.arrow_back_rounded),
                  label: const Text('Go Back'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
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

/// Permission-aware navigation helper
class PermissionNavigator {
  /// Navigate to a screen only if user has permission
  static Future<T?> navigateTo<T>({
    required BuildContext context,
    required String screenName,
    required Widget screen,
    bool showDeniedMessage = true,
  }) async {
    final authService = AuthService();
    final user = authService.currentUser;

    if (user == null) {
      if (showDeniedMessage) {
        _showAccessDeniedSnackbar(context, 'Please log in to continue');
      }
      return null;
    }

    if (user.role == UserRole.admin || user.hasPermission(screenName)) {
      return Navigator.of(context).push<T>(
        MaterialPageRoute(
          builder: (_) => PermissionGuard(
            screenName: screenName,
            child: screen,
          ),
        ),
      );
    }

    if (showDeniedMessage) {
      _showAccessDeniedSnackbar(context, 'You do not have access to this screen');
    }
    return null;
  }

  /// Navigate and replace current screen
  static Future<T?> navigateAndReplace<T>({
    required BuildContext context,
    required String screenName,
    required Widget screen,
    bool showDeniedMessage = true,
  }) async {
    final authService = AuthService();
    final user = authService.currentUser;

    if (user == null) {
      if (showDeniedMessage) {
        _showAccessDeniedSnackbar(context, 'Please log in to continue');
      }
      return null;
    }

    if (user.role == UserRole.admin || user.hasPermission(screenName)) {
      return Navigator.of(context).pushReplacement(
        MaterialPageRoute<T>(
          builder: (_) => PermissionGuard(
            screenName: screenName,
            child: screen,
          ),
        ),
      );
    }

    if (showDeniedMessage) {
      _showAccessDeniedSnackbar(context, 'You do not have access to this screen');
    }
    return null;
  }

  static void _showAccessDeniedSnackbar(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.lock_outline, color: Colors.white, size: 20),
            const SizedBox(width: 12),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: AppTheme.errorColor,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
        ),
      ),
    );
  }
}

/// Widget that conditionally shows content based on permission
class IfHasPermission extends StatelessWidget {
  final String screenName;
  final Widget child;
  final Widget? otherwise;
  final bool? requireEdit;
  final bool? requireDelete;

  const IfHasPermission({
    super.key,
    required this.screenName,
    required this.child,
    this.otherwise,
    this.requireEdit,
    this.requireDelete,
  });

  @override
  Widget build(BuildContext context) {
    final authService = AuthService();
    final user = authService.currentUser;

    if (user == null) {
      return otherwise ?? const SizedBox.shrink();
    }

    bool hasPermission = false;

    if (user.role == UserRole.admin) {
      hasPermission = true;
    } else if (requireEdit == true) {
      hasPermission = user.canEdit(screenName);
    } else if (requireDelete == true) {
      hasPermission = user.canDelete(screenName);
    } else {
      hasPermission = user.hasPermission(screenName);
    }

    if (hasPermission) {
      return child;
    }

    return otherwise ?? const SizedBox.shrink();
  }
}
