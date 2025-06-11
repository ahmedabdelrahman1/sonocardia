import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';

class RegistrationPage extends StatefulWidget {
  const RegistrationPage({Key? key}) : super(key: key);

  @override
  State<RegistrationPage> createState() => _RegistrationPageState();
}

class _RegistrationPageState extends State<RegistrationPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _ageController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();
  final TextEditingController _specialtyController = TextEditingController();
  final TextEditingController _experienceController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();

  // List of doctors with their information
  List<Map<String, dynamic>> _doctors = [];
  Map<String, dynamic>? _selectedDoctor;

  // Role selection
  String? _selectedRole; // 'patient' or 'doctor'
  String? _selectedGender; // 'Male', 'Female', or 'Other'
  bool _isLoading = false; // To show loading indicator
  bool isHovering = false;

  // Add these new variables
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  String _passwordStrength = '';
  Color _passwordStrengthColor = Colors.grey;
  double _passwordStrengthValue = 0.0;

  @override
  void initState() {
    super.initState();
    _fetchDoctors(); // Fetch doctors from Firestore
  }

  // Fetch doctors from Firestore
  Future<void> _fetchDoctors() async {
    try {
      final QuerySnapshot snapshot = await FirebaseFirestore.instance
          .collection('users')
          .where('role', isEqualTo: 'doctor')
          .get();

      setState(() {
        _doctors = snapshot.docs.map((doc) {
          return {
            'id': doc.id,
            'name': doc['name'],
            'specialty': doc['specialty'],
            'experience': doc['experience'],
          };
        }).toList();
      });
    } catch (e) {
      print('Error fetching doctors: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error fetching doctors: $e')),
      );
    }
  }

  // Add this method to check password strength
  void _checkPasswordStrength(String password) {
    if (password.isEmpty) {
      setState(() {
        _passwordStrength = '';
        _passwordStrengthColor = Colors.grey;
        _passwordStrengthValue = 0.0;
      });
      return;
    }

    int strength = 0;
    if (password.length >= 8) strength++;
    if (password.contains(RegExp(r'[A-Z]'))) strength++;
    if (password.contains(RegExp(r'[a-z]'))) strength++;
    if (password.contains(RegExp(r'[0-9]'))) strength++;
    if (password.contains(RegExp(r'[!@#$%^&*(),.?":{}|<>]'))) strength++;

    setState(() {
      switch (strength) {
        case 0:
        case 1:
          _passwordStrength = 'Very Weak';
          _passwordStrengthColor = Colors.red;
          _passwordStrengthValue = 0.2;
          break;
        case 2:
          _passwordStrength = 'Weak';
          _passwordStrengthColor = Colors.orange;
          _passwordStrengthValue = 0.4;
          break;
        case 3:
          _passwordStrength = 'Medium';
          _passwordStrengthColor = Colors.yellow[700]!;
          _passwordStrengthValue = 0.6;
          break;
        case 4:
          _passwordStrength = 'Strong';
          _passwordStrengthColor = Colors.lightGreen;
          _passwordStrengthValue = 0.8;
          break;
        case 5:
          _passwordStrength = 'Very Strong';
          _passwordStrengthColor = Colors.green;
          _passwordStrengthValue = 1.0;
          break;
      }
    });
  }

  // Add this method for showing error alerts
  void _showErrorAlert(String message) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Row(
            children: [
              Icon(Icons.error_outline, color: Colors.red[700]),
              const SizedBox(width: 8),
              Text(
                'Error',
                style: GoogleFonts.poppins(
                  color: Colors.red[700],
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          content: Text(
            message,
            style: GoogleFonts.poppins(
              fontSize: 14,
            ),
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(
                'OK',
                style: GoogleFonts.poppins(
                  color: const Color(0xFFFF4C4C),
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _register() async {
    if (_formKey.currentState?.validate() ?? false) {
      if (_selectedRole == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please select a role.')),
        );
        return;
      }

      // If the user is a patient, ensure a doctor is selected
      if (_selectedRole == 'patient' && _selectedDoctor == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please select a doctor.')),
        );
        return;
      }

      // Ensure gender is selected
      if (_selectedGender == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please select your gender.')),
        );
        return;
      }

      setState(() {
        _isLoading = true;
      });

      try {
        final UserCredential userCredential =
            await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: _emailController.text.trim(),
          password: _passwordController.text.trim(),
        );

        final String userId = userCredential.user!.uid;

        // Save user data to Firestore
        await FirebaseFirestore.instance.collection('users').doc(userId).set({
          'userId': userId,
          'name': _nameController.text.trim(),
          'email': _emailController.text.trim(),
          'phone': _phoneController.text.trim(),
          'age': int.parse(_ageController.text.trim()),
          'address': _addressController.text.trim(),
          'gender': _selectedGender,
          'role': _selectedRole,
          'assignedDoctor': _selectedRole == 'patient'
              ? (_selectedDoctor != null ? _selectedDoctor!['name'] : null)
              : null,
          'assignedDoctorId': _selectedRole == 'patient'
              ? (_selectedDoctor != null ? _selectedDoctor!['id'] : null)
              : null,
          'specialty': _selectedRole == 'doctor'
              ? _specialtyController.text.trim()
              : null,
          'experience': _selectedRole == 'doctor'
              ? _experienceController.text.trim()
              : null,
          'status': _selectedRole == 'patient' ? 'pending' : null,
          'createdAt': Timestamp.now(),
        });

        // If the user is a patient, add them to the doctor's pending list
        if (_selectedRole == 'patient' && _selectedDoctor != null) {
          await FirebaseFirestore.instance
              .collection('doctors')
              .doc(_selectedDoctor!['id'])
              .collection('pendingPatients')
              .doc(userId)
              .set({
            'name': _nameController.text.trim(),
            'email': _emailController.text.trim(),
            'phone': _phoneController.text.trim(),
            'gender': _selectedGender,
            'status': 'pending',
            'createdAt': Timestamp.now(),
          });
        }

        Navigator.pushReplacementNamed(context, '/login');
      } on FirebaseAuthException catch (e) {
        // Handle registration errors
        String errorMessage = 'Registration failed. Please try again.';
        if (e.code == 'weak-password') {
          errorMessage = 'The password provided is too weak.';
        } else if (e.code == 'email-already-in-use') {
          errorMessage = 'The account already exists for that email.';
        } else if (e.code == 'invalid-email') {
          errorMessage = 'The email address is invalid.';
        } else if (e.code == 'network-request-failed') {
          errorMessage =
              'A network error occurred. Please check your internet connection.';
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
              const SizedBox(height: 60),
              Text(
                'Create Account',
                style: GoogleFonts.poppins(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFFFF4C4C), // Heart Red
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Please fill in the form to continue',
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  color: Colors.grey[600],
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 40),

              // Name Field
              TextFormField(
                controller: _nameController,
                decoration: InputDecoration(
                  labelText: 'Full Name',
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
                  prefixIcon:
                      const Icon(Icons.person, color: Color(0xFFFF4C4C)),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter your name';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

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
                  if (!RegExp(
                          r"^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$")
                      .hasMatch(value)) {
                    return 'Please enter a valid email';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Phone Field
              TextFormField(
                controller: _phoneController,
                decoration: InputDecoration(
                  labelText: 'Phone Number (Egypt)',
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
                  prefixIcon: const Icon(Icons.phone, color: Color(0xFFFF4C4C)),
                  prefixText: '+20 ',
                  helperText: 'Enter your 11-digit Egyptian mobile number',
                  helperStyle: GoogleFonts.poppins(
                    color: Colors.grey[600],
                    fontSize: 12,
                  ),
                ),
                keyboardType: TextInputType.phone,
                onChanged: (value) {
                  // Remove any non-digit characters
                  String cleanNumber = value.replaceAll(RegExp(r'[^\d]'), '');
                  
                  // If number starts with 0, remove it
                  if (cleanNumber.startsWith('0')) {
                    cleanNumber = cleanNumber.substring(1);
                    _phoneController.text = cleanNumber;
                    _phoneController.selection = TextSelection.fromPosition(
                      TextPosition(offset: cleanNumber.length),
                    );
                  }
                },
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    _showErrorAlert('Please enter your phone number');
                    return 'Please enter your phone number';
                  }

                  // Remove any non-digit characters
                  String cleanNumber = value.replaceAll(RegExp(r'[^\d]'), '');
                  
                  // If number starts with 0, remove it
                  if (cleanNumber.startsWith('0')) {
                    cleanNumber = cleanNumber.substring(1);
                  }

                  // Check if it's a valid Egyptian mobile number
                  if (!RegExp(r'^1[0125][0-9]{8}$').hasMatch(cleanNumber)) {
                    String errorMessage = 'Please enter a valid Egyptian phone number.\n\n'
                        'Valid formats:\n'
                        '• 10XXXXXXXX\n'
                        '• 11XXXXXXXX\n'
                        '• 12XXXXXXXX\n'
                        '• 15XXXXXXXX';
                    _showErrorAlert(errorMessage);
                    return 'Invalid phone number format';
                  }

                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Age Field
              TextFormField(
                controller: _ageController,
                decoration: InputDecoration(
                  labelText: 'Age',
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
                  prefixIcon: const Icon(Icons.calendar_today,
                      color: Color(0xFFFF4C4C)),
                  helperText: 'Age must be between 15 and 99 years',
                  helperStyle: GoogleFonts.poppins(
                    color: Colors.grey[600],
                    fontSize: 12,
                  ),
                ),
                keyboardType: TextInputType.number,
                onChanged: (value) {
                  // Only allow numbers
                  if (value.isNotEmpty) {
                    String cleanValue = value.replaceAll(RegExp(r'[^\d]'), '');
                    if (cleanValue != value) {
                      _ageController.text = cleanValue;
                      _ageController.selection = TextSelection.fromPosition(
                        TextPosition(offset: cleanValue.length),
                      );
                    }
                  }
                },
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    _showErrorAlert('Please enter your age');
                    return 'Please enter your age';
                  }
                  try {
                    int age = int.parse(value);
                    if (age < 15) {
                      _showErrorAlert(
                        'Age must be at least 15 years.\n\n'
                        'This is required for medical registration.'
                      );
                      return 'Age must be at least 15 years';
                    }
                    if (age > 99) {
                      _showErrorAlert(
                        'Age cannot be more than 99 years.\n\n'
                        'Please enter a valid age.'
                      );
                      return 'Age cannot be more than 99 years';
                    }
                  } catch (e) {
                    _showErrorAlert(
                      'Please enter a valid number for your age.\n\n'
                      'Only numbers are allowed.'
                    );
                    return 'Please enter a valid number';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Address Field
              TextFormField(
                controller: _addressController,
                decoration: InputDecoration(
                  labelText: 'Address',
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
                  prefixIcon:
                      const Icon(Icons.location_on, color: Color(0xFFFF4C4C)),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter your address';
                  }
                  return null;
                },
              ),

              // Gender Selection
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.grey[100],
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Gender:',
                      style: GoogleFonts.poppins(
                        color: Colors.grey[700],
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: RadioListTile<String>(
                            title: const Text('Male'),
                            value: 'Male',
                            groupValue: _selectedGender,
                            activeColor: const Color(0xFFFF4C4C),
                            onChanged: (value) {
                              setState(() {
                                _selectedGender = value;
                              });
                            },
                          ),
                        ),
                        Expanded(
                          child: RadioListTile<String>(
                            title: const Text('Female'),
                            value: 'Female',
                            groupValue: _selectedGender,
                            activeColor: const Color(0xFFFF4C4C),
                            onChanged: (value) {
                              setState(() {
                                _selectedGender = value;
                              });
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Role Selection
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.grey[100],
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Register as:',
                      style: GoogleFonts.poppins(
                        color: Colors.grey[700],
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: RadioListTile<String>(
                            title: const Text('Patient'),
                            value: 'patient',
                            groupValue: _selectedRole,
                            activeColor: const Color(0xFFFF4C4C),
                            onChanged: (value) {
                              setState(() {
                                _selectedRole = value;
                              });
                            },
                          ),
                        ),
                        Expanded(
                          child: RadioListTile<String>(
                            title: const Text('Doctor'),
                            value: 'doctor',
                            groupValue: _selectedRole,
                            activeColor: const Color(0xFFFF4C4C),
                            onChanged: (value) {
                              setState(() {
                                _selectedRole = value;
                              });
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Show Doctor Selection only if role is Patient
              if (_selectedRole == 'patient') ...[
                const SizedBox(height: 16),
                // Doctor Selection Dropdown
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: Colors.grey[100],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: DropdownButtonFormField<Map<String, dynamic>>(
                    value: _selectedDoctor,
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.medical_services,
                          color: Color(0xFFFF4C4C)),
                      border: InputBorder.none,
                    ),
                    hint: Text('Select Doctor',
                        style: GoogleFonts.poppins(color: Colors.grey[700])),
                    items: _doctors.map((Map<String, dynamic> doctor) {
                      return DropdownMenuItem<Map<String, dynamic>>(
                        value: doctor,
                        child: SizedBox(
                          height: 60, // Adjust the height as needed
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment
                                .center, // Center content vertically
                            children: [
                              Text(
                                'Dr. ${doctor['name']}',
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14, // Reduce font size if needed
                                ),
                              ),
                              Text(
                                '${doctor['specialty']} (${doctor['experience']} years)',
                                style: GoogleFonts.poppins(
                                  color: Colors.grey[600],
                                  fontSize: 12, // Reduce font size if needed
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                    onChanged: (Map<String, dynamic>? newValue) {
                      setState(() {
                        _selectedDoctor = newValue;
                      });
                    },
                    selectedItemBuilder: (BuildContext context) {
                      return _doctors
                          .map<Widget>((Map<String, dynamic> doctor) {
                        return Text(
                          doctor['name'],
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        );
                      }).toList();
                    },
                    validator: (value) {
                      if (value == null) {
                        return 'Please select a doctor';
                      }
                      return null;
                    },
                  ),
                ),
              ],
              // Show Specialty and Experience fields if role is Doctor
              if (_selectedRole == 'doctor') ...[
                const SizedBox(height: 16),
                // Specialty Field
                TextFormField(
                  controller: _specialtyController,
                  decoration: InputDecoration(
                    labelText: 'Medical Specialty',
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
                    prefixIcon: const Icon(Icons.medical_services,
                        color: Color(0xFFFF4C4C)),
                  ),
                  validator: (value) {
                    if (_selectedRole == 'doctor' &&
                        (value == null || value.isEmpty)) {
                      return 'Please enter your specialty';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                // Experience Field
                TextFormField(
                  controller: _experienceController,
                  decoration: InputDecoration(
                    labelText: 'Years of Experience',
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
                    prefixIcon:
                        const Icon(Icons.work, color: Color(0xFFFF4C4C)),
                  ),
                  keyboardType: TextInputType.number,
                  validator: (value) {
                    if (_selectedRole == 'doctor' &&
                        (value == null || value.isEmpty)) {
                      return 'Please enter your years of experience';
                    }
                    return null;
                  },
                ),
              ],

              // Password Fields after all other inputs
              const SizedBox(height: 16),
              // Password Field
              TextFormField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                onChanged: _checkPasswordStrength,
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
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword ? Icons.visibility_off : Icons.visibility,
                      color: Colors.grey[600],
                    ),
                    onPressed: () {
                      setState(() {
                        _obscurePassword = !_obscurePassword;
                      });
                    },
                  ),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter a password';
                  }
                  if (value.length < 8) {
                    return 'Password must be at least 8 characters';
                  }
                  if (!value.contains(RegExp(r'[A-Z]'))) {
                    return 'Password must contain at least one uppercase letter';
                  }
                  if (!value.contains(RegExp(r'[a-z]'))) {
                    return 'Password must contain at least one lowercase letter';
                  }
                  if (!value.contains(RegExp(r'[0-9]'))) {
                    return 'Password must contain at least one number';
                  }
                  if (!value.contains(RegExp(r'[!@#$%^&*(),.?":{}|<>]'))) {
                    return 'Password must contain at least one special character';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 8),
              // Password Strength Indicator
              if (_passwordController.text.isNotEmpty) ...[
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Password Strength: $_passwordStrength',
                      style: GoogleFonts.poppins(
                        color: _passwordStrengthColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 4),
                    LinearProgressIndicator(
                      value: _passwordStrengthValue,
                      backgroundColor: Colors.grey[200],
                      valueColor: AlwaysStoppedAnimation<Color>(_passwordStrengthColor),
                      minHeight: 4,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Password must contain:\n'
                      '• At least 8 characters\n'
                      '• At least one uppercase letter\n'
                      '• At least one lowercase letter\n'
                      '• At least one number\n'
                      '• At least one special character',
                      style: GoogleFonts.poppins(
                        color: Colors.grey[600],
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
              // Confirm Password Field
              TextFormField(
                controller: _confirmPasswordController,
                obscureText: _obscureConfirmPassword,
                decoration: InputDecoration(
                  labelText: 'Confirm Password',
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
                  prefixIcon: const Icon(Icons.lock_outline, color: Color(0xFFFF4C4C)),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscureConfirmPassword ? Icons.visibility_off : Icons.visibility,
                      color: Colors.grey[600],
                    ),
                    onPressed: () {
                      setState(() {
                        _obscureConfirmPassword = !_obscureConfirmPassword;
                      });
                    },
                  ),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please confirm your password';
                  }
                  if (value != _passwordController.text) {
                    return 'Passwords do not match';
                  }
                  return null;
                },
              ),

              const SizedBox(height: 24),

              // Register Button
              ElevatedButton(
                onPressed: _isLoading ? null : _register,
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
                        'Register',
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          color: Colors.white,
                        ),
                      ),
              ),
              const SizedBox(height: 16),

              // Login Link
              Center(
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  onEnter: (_) => setState(() => isHovering = true),
                  onExit: (_) => setState(() => isHovering = false),
                  child: GestureDetector(
                    onTap: () {
                      Navigator.pop(context);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: isHovering
                            ? const Color.fromARGB(255, 255, 241, 241)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: RichText(
                        text: TextSpan(
                          text: "Already have an account? ",
                          style: GoogleFonts.poppins(
                            color: const Color(0xFFFF4C4C),
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                          children: [
                            TextSpan(
                              text: "Login",
                              style: GoogleFonts.poppins(
                                color: const Color(0xFFFF4C4C),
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
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}
