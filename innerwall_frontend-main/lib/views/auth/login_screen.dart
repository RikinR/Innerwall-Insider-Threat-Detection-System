// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:innerwall_frontend/service/api_service.dart';
import 'package:innerwall_frontend/views/landing_view.dart';
import 'package:innerwall_frontend/views/auth/signup_screen.dart';

class LoginScreenView extends StatefulWidget {
  const LoginScreenView({super.key});

  @override
  State<LoginScreenView> createState() => _LoginScreenViewState();
}

class _LoginScreenViewState extends State<LoginScreenView> {
  bool passVisible = false;
  bool remember = false;
  bool _isLoading = false;
  String _errorMessage = '';

  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (_emailController.text.isEmpty || _passwordController.text.isEmpty) {
      setState(() => _errorMessage = 'Please enter email and password');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    final success = await ApiService.login(
      _emailController.text,
      _passwordController.text,
    );

    setState(() => _isLoading = false);

    if (success) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const LandingViewView()),
      );
    } else {
      setState(() => _errorMessage = 'Invalid email or password');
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
                top: isWide ? 24 : 40,
                left: isWide ? 32 : 16,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Image.asset(
                      'assets/splash/app_logo.png',
                      height: isWide ? 40 : 32,
                      fit: BoxFit.contain,
                    ),
                    const SizedBox(width: 10),
                    const Text(
                      'INNERWALL',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),

              Center(
                child: Container(
                  width: isWide
                      ? constraints.maxWidth * 0.9
                      : constraints.maxWidth,
                  padding: const EdgeInsets.all(24),
                  child: isWide
                      ? Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              flex: 4,
                              child: Padding(
                                padding: const EdgeInsets.only(top: 170),
                                child: _LoginForm(
                                  emailController: _emailController,
                                  passwordController: _passwordController,
                                  passVisible: passVisible,
                                  remember: remember,
                                  isLoading: _isLoading,
                                  errorMessage: _errorMessage,
                                  onPassVisibleChanged: () {
                                    setState(() => passVisible = !passVisible);
                                  },
                                  onRememberChanged: (value) {
                                    setState(() => remember = value!);
                                  },
                                  onLoginPressed: _login,
                                ),
                              ),
                            ),
                            const SizedBox(width: 32),
                            Expanded(
                              flex: 3,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(16),
                                child: Image.asset(
                                  'assets/auth/login_image.png',
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                          ],
                        )
                      : SingleChildScrollView(
                          child: Column(
                            children: [
                              Container(
                                width: double.infinity,
                                height: constraints.maxHeight * 0.45,
                                padding: const EdgeInsets.all(12),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(16),
                                  child: Image.asset(
                                    'assets/auth/login_image.png',
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 24),
                              _LoginForm(
                                emailController: _emailController,
                                passwordController: _passwordController,
                                passVisible: passVisible,
                                remember: remember,
                                isLoading: _isLoading,
                                errorMessage: _errorMessage,
                                onPassVisibleChanged: () {
                                  setState(() => passVisible = !passVisible);
                                },
                                onRememberChanged: (value) {
                                  setState(() => remember = value!);
                                },
                                onLoginPressed: _login,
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

class _LoginForm extends StatelessWidget {
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final bool passVisible;
  final bool remember;
  final bool isLoading;
  final String errorMessage;
  final VoidCallback onPassVisibleChanged;
  final Function(bool?) onRememberChanged;
  final VoidCallback onLoginPressed;

  const _LoginForm({
    required this.emailController,
    required this.passwordController,
    required this.passVisible,
    required this.remember,
    required this.isLoading,
    required this.errorMessage,
    required this.onPassVisibleChanged,
    required this.onRememberChanged,
    required this.onLoginPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Login',
          style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        const Text(
          'Login to access your threat detection dashboard',
          style: TextStyle(fontSize: 14, color: Colors.black54),
        ),
        const SizedBox(height: 24),

        TextField(
          controller: emailController,
          decoration: const InputDecoration(
            labelText: 'Email',
            border: OutlineInputBorder(),
            prefixIcon: Icon(Icons.email),
          ),
          keyboardType: TextInputType.emailAddress,
        ),
        const SizedBox(height: 16),

        TextField(
          controller: passwordController,
          obscureText: !passVisible,
          decoration: InputDecoration(
            labelText: 'Password',
            border: const OutlineInputBorder(),
            prefixIcon: const Icon(Icons.lock),
            suffixIcon: IconButton(
              icon: Icon(passVisible ? Icons.visibility : Icons.visibility_off),
              onPressed: onPassVisibleChanged,
            ),
          ),
        ),

        if (errorMessage.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            errorMessage,
            style: const TextStyle(color: Colors.red, fontSize: 14),
          ),
        ],

        const SizedBox(height: 16),

        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Checkbox(value: remember, onChanged: onRememberChanged),
                const Text('Remember me'),
              ],
            ),
            TextButton(
              onPressed: () {
                // Forgot password
              },
              child: const Text(
                'Forgot Password?',
                style: TextStyle(color: Colors.red),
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
            onPressed: isLoading ? null : onLoginPressed,
            child: isLoading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2,
                    ),
                  )
                : const Text(
                    'Login',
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
              const Text("Don't have an account?"),
              const SizedBox(width: 4),
              GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const SignupScreenView(),
                    ),
                  );
                },
                child: const Text(
                  "Sign up",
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

        // API Connection Info
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.grey[100],
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'API Connection',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
              const SizedBox(height: 4),
              const Text(
                'http://127.0.0.1:8000',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: Colors.green,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Make sure FastAPI server is running',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
