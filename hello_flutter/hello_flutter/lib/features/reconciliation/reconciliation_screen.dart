import 'package:flutter/material.dart';
import '../../core/theme.dart';
import '../../widgets/box_widget.dart';
import 'cp99_screen.dart';
import 'cp100_screen.dart';
import 'cp102_screen.dart';
import 'remittance_screen.dart';
import 'comparison_screen.dart';
import 'entry_viewer_screen.dart';
import '../../services/auth_service.dart';

class ReconciliationScreen extends StatelessWidget {
  const ReconciliationScreen({super.key});
  
  // AuthService instance
  static final AuthService _authService = AuthService();

  Future<void> _checkPermission(BuildContext context, String screenId, Widget targetScreen) async {
    final hasAccess = await _authService.hasPermission(screenId);
    if (!context.mounted) return;
    
    if (hasAccess) {
      Navigator.push(
        context,
        _createPageRoute(targetScreen),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Row(
            children: [
              Icon(Icons.lock_outline, color: Colors.white),
              SizedBox(width: 12),
              Text("Access Denied: Permission required"),
            ],
          ),
          backgroundColor: AppTheme.errorColor,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;
    final isSmallScreen = screenWidth < 600;

    // Responsive grid columns
    int crossAxisCount = 1;
    if (screenWidth > 1200) {
      crossAxisCount = 3;
    } else if (screenWidth > 800) {
      crossAxisCount = 2;
    }

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            // Custom header
            SliverToBoxAdapter(
              child: _buildHeader(context, isSmallScreen),
            ),
            
            // Info card
            SliverToBoxAdapter(
              child: _buildInfoCard(isSmallScreen),
            ),
            
            // Main grid
            SliverPadding(
              padding: EdgeInsets.symmetric(
                horizontal: isSmallScreen ? 16 : 32,
                vertical: 16,
              ),
              sliver: SliverGrid(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: crossAxisCount,
                  mainAxisSpacing: isSmallScreen ? 16 : 24,
                  crossAxisSpacing: isSmallScreen ? 16 : 24,
                  childAspectRatio: isSmallScreen ? 1.4 : 1.6,
                ),
                delegate: SliverChildListDelegate([
                  // CP-99
                  BoxWidget(
                    title: "CP-99",
                    subtitle: "Tax challan form",
                    icon: Icons.article_rounded,
                    onTap: () => _checkPermission(context, 'cp99', const CP99Screen()),
                  ),

                  // CP-100
                  BoxWidget(
                    title: "CP-100",
                    subtitle: "Tax assessment form",
                    icon: Icons.assignment_rounded,
                    onTap: () => _checkPermission(context, 'cp100', const CP100Screen()),
                  ),

                  // Remittance Form
                  BoxWidget(
                    title: "Remittance",
                    subtitle: "Payment records",
                    icon: Icons.payments_rounded,
                    onTap: () => _checkPermission(context, 'remittance', const RemittanceScreen()),
                  ),

                  // Comparison Statement
                  BoxWidget(
                    title: "Comparison",
                    subtitle: "Compare & analyze",
                    icon: Icons.compare_arrows_rounded,
                    onTap: () => _checkPermission(context, 'comparison', const ComparisonScreen()),
                  ),

                  // View Entries
                  BoxWidget(
                    title: "View Entries",
                    subtitle: "View & export records",
                    icon: Icons.table_chart_rounded,
                    onTap: () => Navigator.push(
                      context,
                      _createPageRoute(const EntryViewerScreen()),
                    ),
                  ),

                  // CP-102 Report
                  BoxWidget(
                    title: "CP-102",
                    subtitle: "Remittance reports",
                    icon: Icons.summarize_rounded,
                    onTap: () => _checkPermission(context, 'cp102', const CP102Screen()),
                  ),
                ]),
              ),
            ),
            
            // Bottom spacing
            SliverToBoxAdapter(
              child: SizedBox(height: screenHeight * 0.05),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, bool isSmallScreen) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isSmallScreen ? 16 : 32,
        vertical: isSmallScreen ? 16 : 24,
      ),
      child: Row(
        children: [
          // Back button
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
              boxShadow: AppTheme.softShadow,
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                onTap: () => Navigator.pop(context),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Icon(
                    Icons.arrow_back_ios_new_rounded,
                    color: AppTheme.primaryColor,
                    size: isSmallScreen ? 18 : 22,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          
          // Title
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Reconciliation",
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: isSmallScreen ? 20 : 24,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                    letterSpacing: 0.5,
                  ),
                ),
                Text(
                  "Select a form to manage",
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: isSmallScreen ? 13 : 14,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoCard(bool isSmallScreen) {
    return Container(
      margin: EdgeInsets.symmetric(
        horizontal: isSmallScreen ? 16 : 32,
        vertical: 8,
      ),
      padding: EdgeInsets.all(isSmallScreen ? 16 : 20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppTheme.accentColor.withOpacity(0.08),
            AppTheme.primaryColor.withOpacity(0.05),
          ],
        ),
        borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
        border: Border.all(
          color: AppTheme.accentColor.withOpacity(0.15),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppTheme.accentColor.withOpacity(0.15),
              borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
            ),
            child: Icon(
              Icons.lightbulb_outline_rounded,
              color: AppTheme.primaryColor,
              size: isSmallScreen ? 20 : 24,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              "Select a form type to view, add, or manage records.",
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: isSmallScreen ? 13 : 14,
                fontWeight: FontWeight.w500,
                color: AppTheme.textSecondary,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static Route _createPageRoute(Widget page) {
    return PageRouteBuilder(
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        const begin = Offset(1.0, 0.0);
        const end = Offset.zero;
        const curve = Curves.easeOutCubic;

        var tween = Tween(begin: begin, end: end).chain(
          CurveTween(curve: curve),
        );

        return SlideTransition(
          position: animation.drive(tween),
          child: child,
        );
      },
      transitionDuration: const Duration(milliseconds: 350),
    );
  }

  void _showComingSoonSnackbar(BuildContext context, String feature) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.info_outline, color: Colors.white, size: 20),
            const SizedBox(width: 12),
            Text(
              "$feature is coming soon!",
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        backgroundColor: AppTheme.textPrimary,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
        ),
        margin: const EdgeInsets.all(16),
        duration: const Duration(seconds: 2),
      ),
    );
  }
}
