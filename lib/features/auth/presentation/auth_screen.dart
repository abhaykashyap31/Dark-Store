import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/config/app_config.dart';
import '../../../core/constants/app_role.dart';
import '../../../core/theme/app_colors.dart';
import '../../../placeholders/auth_api_mock.dart';
import '../../../shared/widgets/brand_backdrop.dart';
import '../../../shared/widgets/brand_logo.dart';
import '../application/auth_controller.dart';

enum AuthTab { login, register }

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key, this.initialTab = AuthTab.login});

  final AuthTab initialTab;

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  final _loginFormKey = GlobalKey<FormState>();
  final _registerFormKey = GlobalKey<FormState>();

  final _loginEmail = TextEditingController();
  final _loginPassword = TextEditingController();

  final _name = TextEditingController();
  final _registerEmail = TextEditingController();
  final _phone = TextEditingController();
  final _registerPassword = TextEditingController();
  final _confirm = TextEditingController();

  AppRole? _registerRole;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTab == AuthTab.register ? 1 : 0,
    );
    _tabs.addListener(() {
      if (!_tabs.indexIsChanging) {
        ref.read(authControllerProvider.notifier).clearError();
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _tabs.dispose();
    _loginEmail.dispose();
    _loginPassword.dispose();
    _name.dispose();
    _registerEmail.dispose();
    _phone.dispose();
    _registerPassword.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_loginFormKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    await ref.read(authControllerProvider.notifier).login(
          email: _loginEmail.text.trim(),
          password: _loginPassword.text,
        );
    if (mounted) setState(() => _submitting = false);
  }

  Future<void> _register() async {
    if (!_registerFormKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    await ref.read(authControllerProvider.notifier).register(
          name: _name.text.trim(),
          email: _registerEmail.text.trim(),
          password: _registerPassword.text,
          phone: _phone.text.trim(),
          role: _registerRole!,
        );
    if (mounted) setState(() => _submitting = false);
  }

  void _fillDemo(Map<String, String> account) {
    setState(() {
      _tabs.animateTo(0);
      _loginEmail.text = account['email'] ?? '';
      _loginPassword.text = account['password'] ?? 'password';
    });
    ref.read(authControllerProvider.notifier).clearError();
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final width = MediaQuery.sizeOf(context).width;
    final cardWidth = width > 560 ? 440.0 : width - 32;

    return Scaffold(
      body: Stack(
        children: [
          const BrandBackdrop(),
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: cardWidth),
                child: Material(
                  color: Colors.white,
                  elevation: 10,
                  shadowColor: Colors.black26,
                  borderRadius: BorderRadius.circular(20),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(28, 28, 28, 24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const BrandLogo(fontSize: 34),
                        const SizedBox(height: 8),
                        Text(
                          'Groceries & essentials in minutes',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.plusJakartaSans(
                            color: AppColors.muted,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 20),
                        Container(
                          decoration: BoxDecoration(
                            color: AppColors.softGrey,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: TabBar(
                            controller: _tabs,
                            indicatorSize: TabBarIndicatorSize.tab,
                            dividerColor: Colors.transparent,
                            indicator: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.06),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            labelColor: AppColors.brandGreen,
                            unselectedLabelColor: AppColors.muted,
                            labelStyle: GoogleFonts.plusJakartaSans(
                              fontWeight: FontWeight.w700,
                            ),
                            tabs: const [
                              Tab(text: 'Login'),
                              Tab(text: 'Register'),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),
                        AnimatedSize(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOut,
                          child: _tabs.index == 0
                              ? _LoginForm(
                                  formKey: _loginFormKey,
                                  emailController: _loginEmail,
                                  passwordController: _loginPassword,
                                  errorMessage: auth.errorMessage,
                                  submitting: _submitting,
                                  onSubmit: _login,
                                )
                              : _RegisterForm(
                                  formKey: _registerFormKey,
                                  nameController: _name,
                                  emailController: _registerEmail,
                                  phoneController: _phone,
                                  passwordController: _registerPassword,
                                  confirmController: _confirm,
                                  selectedRole: _registerRole,
                                  onRoleChanged: (role) =>
                                      setState(() => _registerRole = role),
                                  errorMessage: auth.errorMessage,
                                  submitting: _submitting,
                                  onSubmit: _register,
                                ),
                        ),
                        if (_tabs.index == 0) ...[
                          if (AppConfig.useMockApis) ...[
                            const SizedBox(height: 16),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFF3E0),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: Colors.orange.shade200),
                              ),
                              child: Text(
                                'Mock mode — not talking to the Gateway. '
                                'Run with USE_MOCK_APIS=false for live data.',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12,
                                  color: Colors.orange.shade900,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 20),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              AppConfig.useMockApis
                                  ? 'Demo accounts (mock passwords)'
                                  : 'Demo accounts (seeded backend)',
                              style: GoogleFonts.plusJakartaSans(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final account in AuthApiMock.demoAccountsFor(
                                AppConfig.useMockApis,
                              ))
                                ActionChip(
                                  label: Text(account['role']!),
                                  onPressed: () => _fillDemo(account),
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LoginForm extends StatelessWidget {
  const _LoginForm({
    required this.formKey,
    required this.emailController,
    required this.passwordController,
    required this.errorMessage,
    required this.submitting,
    required this.onSubmit,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final String? errorMessage;
  final bool submitting;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return Form(
      key: formKey,
      child: Column(
        children: [
          TextFormField(
            controller: emailController,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              labelText: 'Email',
              prefixIcon: Icon(Icons.email_outlined),
            ),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Email is required'
                : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: passwordController,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Password',
              prefixIcon: Icon(Icons.lock_outline),
            ),
            validator: (value) =>
                value == null || value.isEmpty ? 'Password is required' : null,
          ),
          if (errorMessage != null) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                errorMessage!,
                style: const TextStyle(color: Colors.redAccent),
              ),
            ),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: submitting ? null : onSubmit,
            child: submitting
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text('Sign in'),
          ),
        ],
      ),
    );
  }
}

class _RegisterForm extends StatelessWidget {
  const _RegisterForm({
    required this.formKey,
    required this.nameController,
    required this.emailController,
    required this.phoneController,
    required this.passwordController,
    required this.confirmController,
    required this.selectedRole,
    required this.onRoleChanged,
    required this.errorMessage,
    required this.submitting,
    required this.onSubmit,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController nameController;
  final TextEditingController emailController;
  final TextEditingController phoneController;
  final TextEditingController passwordController;
  final TextEditingController confirmController;
  final AppRole? selectedRole;
  final ValueChanged<AppRole?> onRoleChanged;
  final String? errorMessage;
  final bool submitting;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return Form(
      key: formKey,
      child: Column(
        children: [
          Text(
            'Choose a role — after signup you open that role’s app.',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 13,
              color: AppColors.muted,
            ),
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<AppRole>(
            value: selectedRole,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Role',
              hintText: 'Select role',
              prefixIcon: Icon(Icons.badge_outlined),
            ),
            items: const [
              DropdownMenuItem(
                value: AppRole.user,
                child: Text('User (Customer)'),
              ),
              DropdownMenuItem(
                value: AppRole.admin,
                child: Text('Admin'),
              ),
              DropdownMenuItem(
                value: AppRole.manager,
                child: Text('Manager'),
              ),
              DropdownMenuItem(
                value: AppRole.rider,
                child: Text('Rider'),
              ),
            ],
            onChanged: submitting ? null : onRoleChanged,
            validator: (value) =>
                value == null ? 'Please select a role' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: nameController,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Full name',
              prefixIcon: Icon(Icons.person_outline),
            ),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Name is required'
                : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: emailController,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              labelText: 'Email',
              prefixIcon: Icon(Icons.email_outlined),
            ),
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Email is required';
              }
              if (!value.contains('@')) return 'Enter a valid email';
              return null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: phoneController,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'Phone (optional)',
              prefixIcon: Icon(Icons.phone_outlined),
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: passwordController,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Password',
              prefixIcon: Icon(Icons.lock_outline),
            ),
            validator: (value) {
              if (value == null || value.length < 8) {
                return 'Use 8–72 characters';
              }
              if (value.length > 72) return 'Use 8–72 characters';
              return null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: confirmController,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Confirm password',
              prefixIcon: Icon(Icons.lock_outline),
            ),
            validator: (value) => value != passwordController.text
                ? 'Passwords do not match'
                : null,
          ),
          if (errorMessage != null) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                errorMessage!,
                style: const TextStyle(color: Colors.redAccent),
              ),
            ),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: submitting ? null : onSubmit,
            child: submitting
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text('Create account'),
          ),
        ],
      ),
    );
  }
}
