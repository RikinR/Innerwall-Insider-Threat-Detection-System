// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:innerwall_frontend/service/api_service.dart';
import 'package:innerwall_frontend/views/auth/login_screen.dart';
import 'package:innerwall_frontend/views/landing_view.dart';

class SignupScreenView extends StatefulWidget {
  const SignupScreenView({super.key});

  @override
  State<SignupScreenView> createState() => _SignupScreenViewState();
}

class _SignupScreenViewState extends State<SignupScreenView> {
  bool passVisible = false;
  bool confirmPassVisible = false;
  bool agree = false;
  bool _isLoading = false;
  String _errorMessage = '';

  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _signup() async {
    // Validate fields
    if (_firstNameController.text.isEmpty ||
        _lastNameController.text.isEmpty ||
        _emailController.text.isEmpty ||
        _passwordController.text.isEmpty ||
        _confirmPasswordController.text.isEmpty) {
      setState(() => _errorMessage = 'Please fill all required fields');
      return;
    }

    if (_passwordController.text != _confirmPasswordController.text) {
      setState(() => _errorMessage = 'Passwords do not match');
      return;
    }

    if (!agree) {
      setState(() => _errorMessage = 'Please agree to terms and conditions');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    final success = await ApiService.register(
      _emailController.text,
      _passwordController.text,
    );

    setState(() => _isLoading = false);

    if (success) {
      // Auto login after successful registration
      final loginSuccess = await ApiService.login(
        _emailController.text,
        _passwordController.text,
      );

      if (loginSuccess) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const LandingViewView()),
        );
      } else {
        // Registration successful but login failed
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const LoginScreenView()),
        );
      }
    } else {
      setState(() => _errorMessage = 'Registration failed. Please try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth > 900;
        return Scaffold(
          backgroundColor: const Color(0xFFF2F2F2),
          body: Stack(
            children: [
              Positioned(
                top: isWide ? 16 : 32,
                right: isWide ? 24 : 16,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Image.asset(
                      'assets/splash/app_logo.png',
                      height: isWide ? 36 : 30,
                      fit: BoxFit.contain,
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'INNERWALL',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),

              // main centered body
              Center(
                child: Container(
                  width: isWide
                      ? constraints.maxWidth * 0.9
                      : constraints.maxWidth,
                  padding: const EdgeInsets.all(24),
                  child: isWide
                      ? Row(
                          children: [
                            Expanded(
                              flex: 4,
                              child: Container(
                                padding: const EdgeInsets.all(16),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(16),
                                  child: Image.asset(
                                    'assets/auth/singup_image.png',
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 32),
                            Expanded(
                              flex: 5,
                              child: _SignupForm(
                                firstNameController: _firstNameController,
                                lastNameController: _lastNameController,
                                emailController: _emailController,
                                phoneController: _phoneController,
                                passwordController: _passwordController,
                                confirmPasswordController:
                                    _confirmPasswordController,
                                passVisible: passVisible,
                                confirmPassVisible: confirmPassVisible,
                                agree: agree,
                                isLoading: _isLoading,
                                errorMessage: _errorMessage,
                                onPassVisibleChanged: () {
                                  setState(() => passVisible = !passVisible);
                                },
                                onConfirmPassVisibleChanged: () {
                                  setState(
                                    () => confirmPassVisible =
                                        !confirmPassVisible,
                                  );
                                },
                                onAgreeChanged: (value) {
                                  setState(() => agree = value!);
                                },
                                onSignupPressed: _signup,
                              ),
                            ),
                          ],
                        )
                      : SingleChildScrollView(
                          child: Column(
                            children: [
                              Container(
                                width: double.infinity,
                                height: constraints.maxHeight * 0.3,
                                padding: const EdgeInsets.all(12),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(16),
                                  child: Image.asset(
                                    'assets/auth/singup_image.png',
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 24),
                              _SignupForm(
                                firstNameController: _firstNameController,
                                lastNameController: _lastNameController,
                                emailController: _emailController,
                                phoneController: _phoneController,
                                passwordController: _passwordController,
                                confirmPasswordController:
                                    _confirmPasswordController,
                                passVisible: passVisible,
                                confirmPassVisible: confirmPassVisible,
                                agree: agree,
                                isLoading: _isLoading,
                                errorMessage: _errorMessage,
                                onPassVisibleChanged: () {
                                  setState(() => passVisible = !passVisible);
                                },
                                onConfirmPassVisibleChanged: () {
                                  setState(
                                    () => confirmPassVisible =
                                        !confirmPassVisible,
                                  );
                                },
                                onAgreeChanged: (value) {
                                  setState(() => agree = value!);
                                },
                                onSignupPressed: _signup,
                              ),
                            ],
                          ),
                        ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SignupForm extends StatefulWidget {
  final TextEditingController firstNameController;
  final TextEditingController lastNameController;
  final TextEditingController emailController;
  final TextEditingController phoneController;
  final TextEditingController passwordController;
  final TextEditingController confirmPasswordController;
  final bool passVisible;
  final bool confirmPassVisible;
  final bool agree;
  final bool isLoading;
  final String errorMessage;
  final VoidCallback onPassVisibleChanged;
  final VoidCallback onConfirmPassVisibleChanged;
  final Function(bool?) onAgreeChanged;
  final VoidCallback onSignupPressed;

  const _SignupForm({
    required this.firstNameController,
    required this.lastNameController,
    required this.emailController,
    required this.phoneController,
    required this.passwordController,
    required this.confirmPasswordController,
    required this.passVisible,
    required this.confirmPassVisible,
    required this.agree,
    required this.isLoading,
    required this.errorMessage,
    required this.onPassVisibleChanged,
    required this.onConfirmPassVisibleChanged,
    required this.onAgreeChanged,
    required this.onSignupPressed,
  });

  @override
  State<_SignupForm> createState() => _SignupFormState();
}

class _SignupFormState extends State<_SignupForm> {
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Sign up',
          style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        const Text(
          'Let\'s get you all set up to monitor insider threats.',
          style: TextStyle(fontSize: 14, color: Colors.black54),
        ),
        const SizedBox(height: 24),

        if (widget.errorMessage.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.red.withAlpha(25),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              widget.errorMessage,
              style: const TextStyle(color: Colors.red),
            ),
          ),
          const SizedBox(height: 16),
        ],

        Row(
          children: [
            Expanded(
              child: TextField(
                controller: widget.firstNameController,
                decoration: const InputDecoration(
                  labelText: 'First Name *',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: TextField(
                controller: widget.lastNameController,
                decoration: const InputDecoration(
                  labelText: 'Last Name *',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        Row(
          children: [
            Expanded(
              child: TextField(
                controller: widget.emailController,
                decoration: const InputDecoration(
                  labelText: 'Email *',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.email),
                ),
                keyboardType: TextInputType.emailAddress,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: TextField(
                controller: widget.phoneController,
                decoration: const InputDecoration(
                  labelText: 'Phone Number',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.phone),
                ),
                keyboardType: TextInputType.phone,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        TextField(
          controller: widget.passwordController,
          obscureText: !widget.passVisible,
          decoration: InputDecoration(
            labelText: 'Password *',
            border: const OutlineInputBorder(),
            prefixIcon: const Icon(Icons.lock),
            suffixIcon: IconButton(
              icon: Icon(
                widget.passVisible ? Icons.visibility : Icons.visibility_off,
              ),
              onPressed: widget.onPassVisibleChanged,
            ),
          ),
        ),
        const SizedBox(height: 16),

        TextField(
          controller: widget.confirmPasswordController,
          obscureText: !widget.confirmPassVisible,
          decoration: InputDecoration(
            labelText: 'Confirm Password *',
            border: const OutlineInputBorder(),
            prefixIcon: const Icon(Icons.lock),
            suffixIcon: IconButton(
              icon: Icon(
                widget.confirmPassVisible
                    ? Icons.visibility
                    : Icons.visibility_off,
              ),
              onPressed: widget.onConfirmPassVisibleChanged,
            ),
          ),
        ),
        const SizedBox(height: 16),

        Row(
          children: [
            Checkbox(value: widget.agree, onChanged: widget.onAgreeChanged),
            const Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: 'I agree to all the '),
                    TextSpan(
                      text: 'Terms',
                      style: TextStyle(color: Colors.blue),
                    ),
                    TextSpan(text: ' and '),
                    TextSpan(
                      text: 'Privacy Policies',
                      style: TextStyle(color: Colors.blue),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        SizedBox(
          width: double.infinity,
          height: 48,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF40D5C0),
            ),
            onPressed: widget.isLoading ? null : widget.onSignupPressed,
            child: widget.isLoading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2,
                    ),
                  )
                : const Text(
                    'Create account',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 16),

        Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Already have an account?'),
              const SizedBox(width: 4),
              GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const LoginScreenView(),
                  ),
                ),
                child: const Text(
                  'Login',
                  style: TextStyle(
                    color: Colors.blue,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 24),

        // Registration Info
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.grey[100],
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Note:',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey,
                ),
              ),
              SizedBox(height: 4),
              Text(
                '• You will be automatically logged in after registration\n'
                '• Make sure FastAPI server is running on http://127.0.0.1:8000\n'
                '• Default admin: admin@test.com / Admin@123',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
