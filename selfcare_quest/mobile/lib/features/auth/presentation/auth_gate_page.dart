import 'package:flutter/material.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/data/api_exception.dart';
import '../../../core/presentation/widgets/selfcare_ui.dart';
import '../domain/repositories/auth_repository.dart';

enum _AuthMode { login, register, forgotPassword, resetPassword }

class AuthGatePage extends StatefulWidget {
  const AuthGatePage({
    required this.authRepository,
    required this.onAuthenticated,
    super.key,
  });

  final AuthRepository authRepository;
  final Future<void> Function() onAuthenticated;

  @override
  State<AuthGatePage> createState() => _AuthGatePageState();
}

class _AuthGatePageState extends State<AuthGatePage> {
  static final _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _resetTokenController = TextEditingController();

  _AuthMode _mode = _AuthMode.login;
  bool _isSubmitting = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  String? _error;
  bool _isDuplicateEmail = false;
  String? _successMessage;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _resetTokenController.dispose();
    super.dispose();
  }

  bool get _needsPasswordComplexity =>
      _mode == _AuthMode.register || _mode == _AuthMode.resetPassword;

  @override
  Widget build(BuildContext context) {
    final subtitle = switch (_mode) {
      _AuthMode.login => 'Sign in to continue your self-care journey.',
      _AuthMode.register => 'Create an account to save your self-care journey.',
      _AuthMode.forgotPassword =>
        'Enter your email to request a password reset link.',
      _AuthMode.resetPassword =>
        'Enter your reset token and choose a new password.',
    };

    return Scaffold(
      body: ResponsiveContent(
        maxWidth: 480,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Center(
              child: SoftIcon(icon: Icons.spa_rounded, size: 68),
            ),
            const SizedBox(height: 18),
            Text(
              'SelfCareQuest',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineLarge,
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 26),
            if (_successMessage != null) ...[
              _StatusBanner(
                background: AppTheme.mint,
                foreground: AppTheme.mintInk,
                icon: Icons.check_circle_rounded,
                message: _successMessage!,
              ),
              const SizedBox(height: 14),
            ],
            if (_error != null) ...[
              _StatusBanner(
                background: AppTheme.peach,
                foreground: AppTheme.peachInk,
                icon: Icons.error_outline_rounded,
                message: _error!,
                actionLabel: _isDuplicateEmail ? 'Sign in instead' : null,
                onAction: _isDuplicateEmail
                    ? () => _switchMode(_AuthMode.login)
                    : null,
              ),
              const SizedBox(height: 14),
            ],
            SelfcareCard(
              child: Form(
                key: _formKey,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_mode == _AuthMode.register) ...[
                      TextFormField(
                        controller: _nameController,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Full name',
                          prefixIcon: Icon(Icons.person_outline_rounded),
                        ),
                        validator: _validateName,
                      ),
                      const SizedBox(height: 14),
                    ],
                    if (_mode == _AuthMode.resetPassword) ...[
                      TextFormField(
                        controller: _resetTokenController,
                        autocorrect: false,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Reset token',
                          prefixIcon: Icon(Icons.key_rounded),
                        ),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                                ? 'Paste the reset token from your email'
                                : null,
                      ),
                      const SizedBox(height: 14),
                    ] else ...[
                      TextFormField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: _mode == _AuthMode.forgotPassword
                            ? TextInputAction.done
                            : TextInputAction.next,
                        autocorrect: false,
                        decoration: const InputDecoration(
                          labelText: 'Email',
                          prefixIcon: Icon(Icons.mail_outline_rounded),
                        ),
                        validator: _validateEmail,
                      ),
                      const SizedBox(height: 14),
                    ],
                    if (_mode != _AuthMode.forgotPassword) ...[
                      TextFormField(
                        controller: _passwordController,
                        obscureText: _obscurePassword,
                        textInputAction: _needsPasswordComplexity
                            ? TextInputAction.next
                            : TextInputAction.done,
                        decoration: InputDecoration(
                          labelText: _mode == _AuthMode.resetPassword
                              ? 'New password'
                              : 'Password',
                          helperText: _needsPasswordComplexity
                              ? 'At least 8 characters with a letter and number.'
                              : null,
                          prefixIcon: const Icon(Icons.lock_outline_rounded),
                          suffixIcon: IconButton(
                            tooltip: _obscurePassword
                                ? 'Show password'
                                : 'Hide password',
                            onPressed: () => setState(
                              () => _obscurePassword = !_obscurePassword,
                            ),
                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                          ),
                        ),
                        validator: _validatePassword,
                      ),
                    ],
                    if (_needsPasswordComplexity) ...[
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _confirmPasswordController,
                        obscureText: _obscureConfirmPassword,
                        textInputAction: TextInputAction.done,
                        decoration: InputDecoration(
                          labelText: 'Confirm password',
                          prefixIcon: const Icon(Icons.lock_reset_rounded),
                          suffixIcon: IconButton(
                            tooltip: _obscureConfirmPassword
                                ? 'Show password'
                                : 'Hide password',
                            onPressed: () => setState(
                              () => _obscureConfirmPassword =
                                  !_obscureConfirmPassword,
                            ),
                            icon: Icon(
                              _obscureConfirmPassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Confirm your password';
                          }
                          if (value != _passwordController.text) {
                            return 'Passwords do not match';
                          }
                          return null;
                        },
                      ),
                    ],
                    if (_mode == _AuthMode.login) ...[
                      const SizedBox(height: 4),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: _isSubmitting
                              ? null
                              : () => _switchMode(_AuthMode.forgotPassword),
                          child: const Text('Forgot password?'),
                        ),
                      ),
                    ] else
                      const SizedBox(height: 20),
                    FilledButton(
                      onPressed: _isSubmitting ? null : _submit,
                      child: _isSubmitting
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: Colors.white,
                              ),
                            )
                          : Text(_submitLabel),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            ..._buildFooterLinks(),
            const SizedBox(height: 8),
            const Text(
              'Passwords are never stored on this device. Only revocable '
              'session tokens are kept in platform secure storage.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.muted, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  String get _submitLabel => switch (_mode) {
    _AuthMode.login => 'Sign in',
    _AuthMode.register => 'Create account',
    _AuthMode.forgotPassword => 'Send reset instructions',
    _AuthMode.resetPassword => 'Update password',
  };

  List<Widget> _buildFooterLinks() {
    return switch (_mode) {
      _AuthMode.login => [
        TextButton(
          onPressed:
              _isSubmitting ? null : () => _switchMode(_AuthMode.register),
          child: const Text('New here? Create an account'),
        ),
      ],
      _AuthMode.register => [
        TextButton(
          onPressed: _isSubmitting ? null : () => _switchMode(_AuthMode.login),
          child: const Text('Already have an account? Sign in'),
        ),
      ],
      _AuthMode.forgotPassword => [
        TextButton(
          onPressed:
              _isSubmitting ? null : () => _switchMode(_AuthMode.resetPassword),
          child: const Text('Already have a reset token? Set new password'),
        ),
        TextButton(
          onPressed: _isSubmitting ? null : () => _switchMode(_AuthMode.login),
          child: const Text('Back to sign in'),
        ),
      ],
      _AuthMode.resetPassword => [
        TextButton(
          onPressed: _isSubmitting ? null : () => _switchMode(_AuthMode.login),
          child: const Text('Back to sign in'),
        ),
      ],
    };
  }

  String? _validateName(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'Enter your name';
    if (trimmed.length < 2) return 'Name must be at least 2 characters';
    if (trimmed.length > 80) return 'Name must be at most 80 characters';
    return null;
  }

  String? _validateEmail(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'Enter your email address';
    if (!_emailPattern.hasMatch(trimmed)) return 'Enter a valid email address';
    return null;
  }

  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) return 'Enter your password';
    if (value.length < 8) return 'Use at least 8 characters';
    if (value.length > 128) return 'Use at most 128 characters';
    if (_needsPasswordComplexity) {
      if (!RegExp(r'[A-Za-z]').hasMatch(value)) {
        return 'Include at least one letter';
      }
      if (!RegExp(r'\d').hasMatch(value)) {
        return 'Include at least one number';
      }
    }
    return null;
  }

  void _switchMode(_AuthMode next) {
    setState(() {
      _mode = next;
      _error = null;
      _isDuplicateEmail = false;
      _successMessage = null;
      _passwordController.clear();
      _confirmPasswordController.clear();
      if (next != _AuthMode.resetPassword) {
        _resetTokenController.clear();
      }
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _isSubmitting = true;
      _error = null;
      _isDuplicateEmail = false;
      _successMessage = null;
    });

    try {
      switch (_mode) {
        case _AuthMode.register:
          await widget.authRepository.register(
            email: _emailController.text,
            password: _passwordController.text,
            displayName: _nameController.text,
          );
          _clearSensitiveFields();
          if (mounted) {
            setState(() {
              _successMessage =
                  'Account created! Getting your self-care space ready…';
            });
          }
          await widget.onAuthenticated();
        case _AuthMode.login:
          await widget.authRepository.login(
            email: _emailController.text,
            password: _passwordController.text,
          );
          _clearSensitiveFields();
          await widget.onAuthenticated();
        case _AuthMode.forgotPassword:
          final message = await widget.authRepository.requestPasswordReset(
            email: _emailController.text,
          );
          if (mounted) {
            setState(() {
              _isSubmitting = false;
              _mode = _AuthMode.resetPassword;
              _successMessage = message;
            });
          }
        case _AuthMode.resetPassword:
          final message = await widget.authRepository.resetPassword(
            token: _resetTokenController.text,
            newPassword: _passwordController.text,
          );
          _clearSensitiveFields();
          if (mounted) {
            setState(() {
              _isSubmitting = false;
              _mode = _AuthMode.login;
              _successMessage = message;
            });
          }
      }
    } on ApiException catch (error) {
      if (!mounted) return;
      final isDuplicate = error.code == 'EMAIL_EXISTS';
      setState(() {
        _isSubmitting = false;
        _isDuplicateEmail = isDuplicate;
        _error = isDuplicate
            ? 'An account with this email already exists.'
            : error.toString();
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _error = error.toString();
      });
    }
  }

  void _clearSensitiveFields() {
    _passwordController.clear();
    _confirmPasswordController.clear();
    _resetTokenController.clear();
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({
    required this.background,
    required this.foreground,
    required this.icon,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final Color background;
  final Color foreground;
  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return SelfcareCard(
      color: background,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Icon(icon, color: foreground, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: AppTheme.ink,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (actionLabel != null && onAction != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(foregroundColor: AppTheme.lavender),
              child: Text(actionLabel!),
            ),
        ],
      ),
    );
  }
}
