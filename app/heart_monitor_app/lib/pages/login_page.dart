import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../app_animations.dart';
import '../doctor pages/Doctor_Dashboard.dart';
import 'forgot_password_page.dart';
import 'home_page.dart';
import 'registration_page.dart'; // Import the animations file

class LoginPage extends StatefulWidget {
  const LoginPage({Key? key}) : super(key: key);

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  void _login() {
    const String patientUsername = 'ragy';
    const String patientPassword = '123';
    const String doctorUsername = 'doc';
    const String doctorPassword = '123';

    if (_formKey.currentState?.validate() ?? false) {
      if (_usernameController.text == doctorUsername &&
          _passwordController.text == doctorPassword) {
        Navigator.push(
          context,
          createSlideRoute(const DoctorDashboardPage()), // Use custom slide transition
        );
      } else if (_usernameController.text == patientUsername &&
          _passwordController.text == patientPassword) {
        Navigator.push(
          context,
          createSlideRoute(const HomePage()), // Use custom slide transition
        );
      } else {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(
              'Login Failed',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.bold,
              ),
            ),
            content: Text(
              'Incorrect username or password.',
              style: GoogleFonts.poppins(),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  _usernameController.clear();
                  _passwordController.clear();
                },
                child: Text(
                  'Try Again',
                  style: GoogleFonts.poppins(
                    color: const Color(0xFFFF4C4C), // Heart Red
                  ),
                ),
              ),
            ],
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              const SizedBox(height: 80),
              Text(
                'Welcome Back!',
                style: GoogleFonts.poppins(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFFFF4C4C), // Heart Red
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Please log in to continue',
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  color: Colors.grey[600],
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 40),

              // Username Field
              TextFormField(
                controller: _usernameController,
                decoration: InputDecoration(
                  labelText: 'Username',
                  labelStyle: GoogleFonts.poppins(
                    color: Colors.grey[700],
                  ),
                  filled: true,
                  fillColor: Colors.grey[100],
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  prefixIcon:
                      const Icon(Icons.person, color: Color(0xFFFF4C4C)),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter your username';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Password Field
              TextFormField(
                controller: _passwordController,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: 'Password',
                  labelStyle: GoogleFonts.poppins(
                    color: Colors.grey[700],
                  ),
                  filled: true,
                  fillColor: Colors.grey[100],
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  prefixIcon: const Icon(Icons.lock, color: Color(0xFFFF4C4C)),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter your password';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 30),

              // Login Button (Animated)
              AnimatedButton(
                text: 'Login',
                color: const Color(0xFFFF4C4C), // Heart Red
                onPressed: _login,
              ),
              const SizedBox(height: 16),

              // Forgot Password Link
              TextButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    createSlideRoute(ForgotPasswordPage()), // Use custom slide transition
                  );
                },
                child: const Text('Forgot Password?'),
              ),

              // Register Link
              Center(
                child: GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      createSlideRoute(const RegistrationPage()), // Use custom slide transition
                    );
                  },
                  child: Text(
                    'Don’t have an account? Register',
                    style: GoogleFonts.poppins(
                      color: const Color(0xFFFF4C4C), // Heart Red
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}