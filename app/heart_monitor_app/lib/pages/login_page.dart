import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../app_animations.dart';
import '../doctor pages/Doctor_Dashboard.dart';
import 'forgot_password_page.dart';
import 'registration_page.dart';
import 'update_assigned_doctor.dart';
import 'main_screen.dart';
import '../services/onesignal_notification_service.dart'; // Add this import

class LoginPage extends StatefulWidget {
  const LoginPage({Key? key}) : super(key: key);

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _isLoading = false; // To show loading indicator
  bool isHovering = false;
  bool _rememberMe = false;

  @override
  void initState() {
    super.initState();
    _autoLogin(); // Automatically log in if "Remember Me" was enabled
  }

  // Automatically log in if "Remember Me" was enabled
  Future<void> _autoLogin() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final bool? rememberMe = prefs.getBool('rememberMe');
    final String? email = prefs.getString('email');
    final String? password = prefs.getString('password');

    if (rememberMe == true && email != null && password != null) {
      setState(() {
        _emailController.text = email;
        _passwordController.text = password;
        _rememberMe = true;
      });

      // Automatically log in
      _login();
    }
  }

  // Save credentials to SharedPreferences
  Future<void> _saveCredentials(String email, String password) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString('email', email);
    await prefs.setString('password', password);
    await prefs.setBool('rememberMe', true);
  }

  // Clear saved credentials
  Future<void> _clearCredentials() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.remove('email');
    await prefs.remove('password');
    await prefs.remove('rememberMe');
  }

  // Login Function
  void _login() async {
    if (_formKey.currentState?.validate() ?? false) {
      setState(() {
        _isLoading = true;
      });

      try {
        // Sign in with email and password using Firebase Auth
        final UserCredential userCredential =
            await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: _emailController.text.trim(),
          password: _passwordController.text.trim(),
        );

        // Save credentials if "Remember Me" is selected
        if (_rememberMe) {
          await _saveCredentials(_emailController.text.trim(), _passwordController.text.trim());
        } else {
          // Clear saved credentials if "Remember Me" is not selected
          await _clearCredentials();
        }

        // Get the user ID
        final String userId = userCredential.user!.uid;

        // Fetch user role and status from Firestore
        final DocumentSnapshot userDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(userId)
            .get();

        // Check if the document exists
        if (!userDoc.exists) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('User document not found.')),
          );
          return;
        }

        // Get role and status with null checks
        final String role = userDoc['role'] ?? 'patient'; // Default to 'patient' if role is null
        final String status = userDoc['status'] ?? 'pending'; // Default to 'pending' if status is null

        // Save OneSignal Player ID
        await OneSignalNotificationService.initializeAndSavePlayerId();

        // Check if the user is a patient and their status is "rejected"
        if (role == 'patient' && status == 'rejected') {
          Navigator.pushReplacement(
            context,
            createSlideRoute(UpdateAssignedDoctorPage(userId: userId)),
          );
          return;
        }

        // Navigate to the appropriate page based on the user's role
        if (role == 'doctor') {
          Navigator.pushReplacement(
            context,
            createSlideRoute(const DoctorDashboardPage()),
          );
        } else if (role == 'patient') {
          Navigator.pushReplacement(
            context,
            createSlideRoute(const MainScreen()),
          );
        } else if (role == 'admin') {
          if (mounted) {
            Navigator.pushReplacementNamed(context, '/adminDashboard');
          }
        }

      } on FirebaseAuthException catch (e) {
        // Handle login errors
        String errorMessage = 'Login failed. Please try again.';
        if (e.code == 'user-not-found') {
          errorMessage = 'No user found with this email.';
        } else if (e.code == 'wrong-password') {
          errorMessage = 'Incorrect password.';
        } else if (e.code == 'invalid-email') {
          errorMessage = 'The email address is invalid.';
        } else if (e.code == 'network-request-failed') {
          errorMessage = 'A network error occurred. Please check your internet connection.';
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(errorMessage)),
        );
      } catch (e) {
        // Handle other errors
        print('Error: $e');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('An error occurred: $e')),
        );
      } finally {
        setState(() {
          _isLoading = false;
        });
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
                'Welcome!',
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

              // Email Field
              TextFormField(
                controller: _emailController,
                decoration: InputDecoration(
                  labelText: 'Email',
                  floatingLabelBehavior: FloatingLabelBehavior.never,
                  labelStyle: GoogleFonts.poppins(
                    color: Colors.grey[700],
                  ),
                  filled: true,
                  fillColor: Colors.grey[100],
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  prefixIcon: const Icon(Icons.email, color: Color(0xFFFF4C4C)),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter your email';
                  }
                  if (!RegExp(r"^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$")
                      .hasMatch(value)) {
                    return 'Please enter a valid email';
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
                  floatingLabelBehavior: FloatingLabelBehavior.never,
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
              ElevatedButton(
                onPressed: _isLoading ? null : _login,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF4C4C), // Heart Red
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _isLoading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : Text(
                        'Login',
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          color: Colors.white,
                        ),
                      ),
              ),
              const SizedBox(height: 16),

              // Forgot Password Link
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Remember Me checkbox
                  Row(
                    children: [
                      Checkbox(
                        value: _rememberMe,
                        onChanged: (bool? value) {
                          setState(() {
                            _rememberMe = value ?? false;
                          });
                        },
                        activeColor: const Color(0xFFFF4C4C), // Heart Red
                      ),
                      Text(
                        'Remember me',
                        style: GoogleFonts.poppins(
                          color: const Color.fromARGB(255, 55, 55, 55),
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),

                  // Forgot Password link
                  TextButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        createSlideRoute(ForgotPasswordPage()),
                      );
                    },
                    child: Text(
                      'Forgot Password?',
                      style: GoogleFonts.poppins(
                        color: const Color.fromARGB(255, 55, 55, 55), // Heart Red
                      ),
                    ),
                  ),
                ],
              ),

              // Register Link
              Center(
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  onEnter: (_) => setState(() => isHovering = true),
                  onExit: (_) => setState(() => isHovering = false),
                  child: GestureDetector(
                    onTap: () {
                      Navigator.push(
                        context,
                        createSlideRoute(const RegistrationPage()), // Use custom slide transition
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: isHovering ? const Color.fromARGB(255, 255, 241, 241) : Colors.transparent,
                        borderRadius: BorderRadius.circular(15),
                      ),
                                            child: RichText(
                        text: TextSpan(
                          text: "Don't have an account? ",
                          style: GoogleFonts.poppins(
                            color: const Color(0xFFFF4C4C), // Heart Red
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                          children: [
                            TextSpan(
                              text: "Register",
                              style: GoogleFonts.poppins(
                                color: const Color(0xFFFF4C4C), // Heart Red
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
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