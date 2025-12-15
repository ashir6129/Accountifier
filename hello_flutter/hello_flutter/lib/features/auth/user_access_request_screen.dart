import 'package:flutter/material.dart';
import '../../core/theme.dart';
import '../../services/auth_service.dart';
import 'pending_approval_screen.dart';

class UserAccessRequestScreen extends StatefulWidget {
  const UserAccessRequestScreen({super.key});

  @override
  State<UserAccessRequestScreen> createState() => _UserAccessRequestScreenState();
}

class _UserAccessRequestScreenState extends State<UserAccessRequestScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _idCardController = TextEditingController();
  final _dobController = TextEditingController();
  final _adminCodeController = TextEditingController();
  final _reasonController = TextEditingController();
  
  final AuthService _authService = AuthService();
  bool _isLoading = false;
  String? _errorMessage;
  DateTime? _selectedDate;

  @override
  void dispose() {
    _emailController.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    _idCardController.dispose();
    _dobController.dispose();
    _adminCodeController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime.now().subtract(const Duration(days: 365 * 18)),
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      setState(() {
        _selectedDate = picked;
        _dobController.text = "${picked.day}/${picked.month}/${picked.year}";
      });
    }
  }

  Future<void> _submitRequest() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final result = await _authService.requestUserAccess(
      email: _emailController.text.trim(),
      name: _nameController.text.trim(),
      phone: _phoneController.text.trim(),
      idCardNumber: _idCardController.text.trim(),
      dob: _selectedDate,
      adminCode: _adminCodeController.text.trim().toUpperCase(),
      reason: _reasonController.text.trim(),
    );

    if (!mounted) return;

    setState(() => _isLoading = false);

    if (result.status == AuthStatus.pending) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => PendingApprovalScreen(
            email: _emailController.text.trim(),
            message: result.message ?? 'Your request is pending.',
          ),
        ),
      );
    } else if (result.status == AuthStatus.rejected) {
      setState(() => _errorMessage = result.message);
    } else if (!result.success) {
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
        child: SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: isSmallScreen ? 24 : 48,
              vertical: 24,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 500),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Back button and title
                    _buildHeader(context, isSmallScreen),
                    const SizedBox(height: 32),

                    // Form
                    _buildForm(isSmallScreen),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, bool isSmallScreen) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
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
              child: const Padding(
                padding: EdgeInsets.all(12),
                child: Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: AppTheme.primaryColor,
                  size: 20,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
        
        // Title
        Text(
          "Request Access",
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: isSmallScreen ? 26 : 32,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          "Fill in your details (ID, DOB, etc.) to request access.",
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: isSmallScreen ? 14 : 15,
            color: AppTheme.textSecondary,
            height: 1.5,
          ),
        ),
      ],
    );
  }

  Widget _buildForm(bool isSmallScreen) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Error message
          if (_errorMessage != null) ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.errorColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                border: Border.all(color: AppTheme.errorColor.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  Icon(Icons.error_outline, color: AppTheme.errorColor, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _errorMessage!,
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 14,
                        color: AppTheme.errorColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
          ],

          // Name field
          _buildLabel("Full Name"),
          const SizedBox(height: 8),
          TextFormField(
            controller: _nameController,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              hintText: "Enter your full name",
              prefixIcon: Icon(Icons.person_outline_rounded),
            ),
            validator: (value) => (value?.trim().isEmpty ?? true) ? 'Please enter your name' : null,
          ),
          const SizedBox(height: 20),

          _buildLabel("Phone Number"),
          const SizedBox(height: 8),
          TextFormField(
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              hintText: "Enter your phone number",
              prefixIcon: Icon(Icons.phone_outlined),
            ),
            validator: (value) => (value?.trim().isEmpty ?? true) ? 'Please enter your phone number' : null,
          ),
          const SizedBox(height: 20),

          _buildLabel("ID Card Number"),
          const SizedBox(height: 8),
          TextFormField(
            controller: _idCardController,
            decoration: const InputDecoration(
              hintText: "Enter your ID / CNIC",
              prefixIcon: Icon(Icons.badge_outlined),
            ),
            validator: (value) => (value?.trim().isEmpty ?? true) ? 'Please enter your ID number' : null,
          ),
          const SizedBox(height: 20),

          _buildLabel("Date of Birth"),
          const SizedBox(height: 8),
          TextFormField(
            controller: _dobController,
            readOnly: true,
            onTap: _pickDate,
            decoration: const InputDecoration(
              hintText: "Select your Date of Birth",
              prefixIcon: Icon(Icons.calendar_today_outlined),
            ),
            validator: (value) => _selectedDate == null ? 'Please select your date of birth' : null,
          ),
          const SizedBox(height: 20),

          // Email field
          _buildLabel("Email Address"),
          const SizedBox(height: 8),
          TextFormField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              hintText: "Enter your email",
              prefixIcon: Icon(Icons.email_outlined),
            ),
            validator: (value) {
              if (value == null || value.trim().isEmpty) return 'Please enter your email';
              if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(value)) return 'Invalid email';
              return null;
            },
          ),
          const SizedBox(height: 20),

          // Admin code field
          _buildLabel("Admin Code"),
          const SizedBox(height: 8),
          TextFormField(
            controller: _adminCodeController,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(
              hintText: "e.g., ACC-XXXXXXXX",
              prefixIcon: Icon(Icons.vpn_key_outlined),
            ),
            validator: (value) => (value?.trim().isEmpty ?? true) ? 'Please enter admin code' : null,
          ),
          const SizedBox(height: 20),

          // Reason field (optional)
          _buildLabel("Reason for Access (Optional)"),
          const SizedBox(height: 8),
          TextFormField(
            controller: _reasonController,
            maxLines: 3,
            decoration: const InputDecoration(
              hintText: "Briefly explain why you need access",
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 32),

          // Submit button
          Container(
            decoration: BoxDecoration(
              gradient: AppTheme.primaryGradient,
              borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
              boxShadow: AppTheme.buttonShadow,
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: _isLoading ? null : _submitRequest,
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
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                        )
                      else ...[
                        const Icon(Icons.send_rounded, color: Colors.white),
                        const SizedBox(width: 12),
                        Text(
                          "Submit Request",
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
          ),
          const SizedBox(height: 24),

          // Info box
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.infoColor.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
              border: Border.all(color: AppTheme.infoColor.withValues(alpha: 0.2)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline, color: AppTheme.infoColor, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    "You will receive a notification once your request is processed by the administrator.",
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: isSmallScreen ? 12 : 13,
                      color: AppTheme.textSecondary,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Text(
      text,
      style: const TextStyle(
        fontFamily: 'Poppins',
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: AppTheme.textPrimary,
      ),
    );
  }
}
