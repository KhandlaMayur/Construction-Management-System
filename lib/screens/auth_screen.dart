import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/buildpro_widgets.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _mobile = TextEditingController();
  final _password = TextEditingController();
  bool _isRegister = false;
  bool _showPassword = false;
  String? _successMessage;

  @override
  void dispose() {
    _name.dispose();
    _mobile.dispose();
    _password.dispose();
    super.dispose();
  }

  void _switchTab(bool register) {
    if (_isRegister == register) return;
    context.read<AppProvider>().clearError();
    setState(() {
      _isRegister = register;
      _successMessage = null;
    });
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    final app = context.read<AppProvider>();
    setState(() => _successMessage = null);
    if (_isRegister) {
      final registeredMobile = _mobile.text.trim();
      final ok = await app.register(
        _name.text.trim(),
        registeredMobile,
        _password.text,
      );
      if (!mounted) return;
      if (ok) {
        setState(() {
          _isRegister = false;
          _name.clear();
          _mobile.text = registeredMobile;
          _password.clear();
          _showPassword = false;
          _successMessage =
              'Registration successful! Please login with your mobile number and password.';
        });
      }
    } else {
      await app.signIn(_mobile.text.trim(), _password.text);
    }
  }

  Future<void> _forgotPassword() async {
    final phone = TextEditingController(text: _mobile.text.trim());
    final app = context.read<AppProvider>();
    final mobile = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reset your password'),
        content: TextField(
          controller: phone,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(
            labelText: 'Mobile number',
            hintText: 'Enter your registered mobile number',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, phone.text.trim()),
            child: const Text('Send reset link'),
          ),
        ],
      ),
    );
    phone.dispose();
    if (mobile == null || mobile.isEmpty || !mounted) return;
    if (mobile.replaceAll(RegExp(r'\D'), '').length < 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid 10-digit mobile number.')),
      );
      return;
    }
    final sent = await app.requestPasswordReset(mobile);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          sent
              ? 'Password reset instructions requested.'
              : app.error ?? 'Could not request a password reset.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 18, 24, 32),
          children: [
            Row(
              children: [
                const BrandMark(size: 45),
                const SizedBox(width: 11),
                const Text(
                  'BuildPro',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                ),
                const Spacer(),
                IconButton(
                  onPressed: () => app.setThemeMode(
                    isDark ? ThemeMode.light : ThemeMode.dark,
                  ),
                  icon: Icon(isDark ? Icons.light_mode : Icons.dark_mode),
                  tooltip: 'Toggle appearance',
                ),
              ],
            ),
            const SizedBox(height: 38),
            Text(
              _isRegister ? 'Let’s build\nsomething great.' : 'Welcome\nback.',
              style: const TextStyle(
                fontSize: 34,
                height: 1.12,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.7,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              _isRegister
                  ? 'Create your contractor account to get started.'
                  : 'Sign in to keep your projects moving.',
              style: const TextStyle(color: AppColors.muted, fontSize: 14),
            ),
            const SizedBox(height: 28),
            Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Theme.of(context).dividerColor),
              ),
              child: Row(
                children: [
                  _AuthTab(
                    label: 'Login',
                    selected: !_isRegister,
                    onTap: () => _switchTab(false),
                  ),
                  _AuthTab(
                    label: 'Register',
                    selected: _isRegister,
                    onTap: () => _switchTab(true),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Form(
              key: _formKey,
              child: Column(
                children: [
                  if (_isRegister) ...[
                    TextFormField(
                      controller: _name,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Full name',
                        prefixIcon: Icon(Icons.person_outline_rounded),
                      ),
                      validator: (value) =>
                          (value == null || value.trim().isEmpty)
                          ? 'Enter your name'
                          : null,
                    ),
                    const SizedBox(height: 14),
                  ],
                  TextFormField(
                    controller: _mobile,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Mobile number',
                      prefixIcon: Icon(Icons.phone_iphone_rounded),
                    ),
                    validator: (value) {
                      final mobile = value?.trim() ?? '';
                      if (mobile.isEmpty) return 'Enter your mobile number';
                      if (mobile.replaceAll(RegExp(r'\D'), '').length < 10) {
                        return 'Enter a valid mobile number';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _password,
                    obscureText: !_showPassword,
                    decoration: InputDecoration(
                      labelText: 'Password',
                      prefixIcon: const Icon(Icons.lock_outline_rounded),
                      suffixIcon: IconButton(
                        onPressed: () =>
                            setState(() => _showPassword = !_showPassword),
                        icon: Icon(
                          _showPassword
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                        ),
                        tooltip: _showPassword
                            ? 'Hide password'
                            : 'Show password',
                      ),
                    ),
                    validator: (value) {
                      final password = value ?? '';
                      if (password.isEmpty) return 'Enter your password';
                      if (_isRegister && password.length < 8) {
                        return 'Use at least 8 characters';
                      }
                      return null;
                    },
                  ),
                ],
              ),
            ),
            if (!_isRegister)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: _forgotPassword,
                  child: const Text(
                    'Forgot password?',
                    style: TextStyle(color: AppColors.orange),
                  ),
                ),
              )
            else
              const SizedBox(height: 16),
            if (_successMessage != null) ...[
              _SuccessBanner(message: _successMessage!),
              const SizedBox(height: 12),
            ],
            if (app.error != null) ...[
              _ErrorBanner(message: app.error!),
              const SizedBox(height: 12),
            ],
            SizedBox(
              width: double.infinity,
              height: 54,
              child: FilledButton(
                onPressed: app.isBusy ? null : _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: isDark ? AppColors.orange : AppColors.navy,
                  foregroundColor: isDark ? AppColors.navy : Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                  textStyle: const TextStyle(fontWeight: FontWeight.w800),
                ),
                child: app.isBusy
                    ? SizedBox(
                        height: 21,
                        width: 21,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: isDark ? AppColors.navy : Colors.white,
                        ),
                      )
                    : Text(_isRegister ? 'Create account' : 'Sign in'),
              ),
            ),
            const SizedBox(height: 12),
            Center(
              child: TextButton.icon(
                onPressed: app.openPreview,
                icon: const Icon(Icons.visibility_outlined, size: 17),
                label: const Text('Explore UI preview'),
                style: TextButton.styleFrom(foregroundColor: AppColors.muted),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                const Expanded(child: Divider()),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    'SECURE CONTRACTOR ACCESS',
                    style: TextStyle(
                      fontSize: 9,
                      letterSpacing: 1,
                      color: Theme.of(context).hintColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const Expanded(child: Divider()),
              ],
            ),
            const SizedBox(height: 14),
            const Text(
              'Your account is connected to your organization’s BuildPro server.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.muted,
                fontSize: 12,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AuthTab extends StatelessWidget {
  const _AuthTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Expanded(
      child: Material(
        color: selected
            ? (isDark ? AppColors.orange : AppColors.navy)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(11),
        child: InkWell(
          borderRadius: BorderRadius.circular(11),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: selected
                    ? (isDark ? AppColors.navy : Colors.white)
                    : AppColors.muted,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SuccessBanner extends StatelessWidget {
  const _SuccessBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.green.withValues(alpha: 0.16)
            : const Color(0xFFE8F7F0),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.green.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.check_circle_outline_rounded,
            color: AppColors.green,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: isDark
                    ? const Color(0xFF90E2BE)
                    : const Color(0xFF196E4F),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.red.withValues(alpha: 0.16)
            : const Color(0xFFFFEBE8),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.red.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: AppColors.red,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: isDark
                    ? const Color(0xFFFFA8A0)
                    : const Color(0xFFAE3C32),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
