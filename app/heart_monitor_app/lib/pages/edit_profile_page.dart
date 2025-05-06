import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth; // Add alias
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'dart:typed_data'; // For Uint8List
import 'package:flutter/foundation.dart' show kIsWeb; // For platform check
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart'; // Add this import

class EditProfilePage extends StatefulWidget {
  final String name;
  final String email;
  final String phone;
  final String gender;
  final String? profileImageUrl;

  const EditProfilePage({
    Key? key,
    required this.name,
    required this.email,
    required this.phone,
    required this.gender,
    this.profileImageUrl,
  }) : super(key: key);

  @override
  _EditProfilePageState createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _ageController = TextEditingController();
  final TextEditingController _heightController = TextEditingController();
  final TextEditingController _weightController = TextEditingController();
  final TextEditingController _medicalHistoryController =
      TextEditingController();
  final TextEditingController _allergiesController = TextEditingController();
  final TextEditingController _medicationsController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();

  File? _profileImage; // For mobile
  Uint8List? _profileImageWeb; // For web
  String? _selectedGender;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _nameController.text = widget.name;
    _emailController.text = widget.email;
    _phoneController.text = widget.phone;
    _selectedGender = widget.gender;
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    try {
      final user = firebase_auth.FirebaseAuth.instance.currentUser;
      if (user != null) {
        final userData = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get();

        if (userData.exists) {
          setState(() {
            _addressController.text = userData.data()?['address'] ?? '';
            _ageController.text = userData.data()?['age']?.toString() ?? '';
            _heightController.text =
                userData.data()?['height']?.toString() ?? '';
            _weightController.text =
                userData.data()?['weight']?.toString() ?? '';
            _medicalHistoryController.text =
                userData.data()?['medicalHistory'] ?? '';
            _allergiesController.text = userData.data()?['allergies'] ?? '';
            _medicationsController.text = userData.data()?['medications'] ?? '';
          });
        }
      }
    } catch (e) {
      print('Error loading user data: $e');
    }
  }

  Future<void> _pickImage() async {
    final pickedFile =
        await ImagePicker().pickImage(source: ImageSource.gallery);
    if (pickedFile != null) {
      if (kIsWeb) {
        // For web, read the file as bytes
        final bytes = await pickedFile.readAsBytes();
        setState(() {
          _profileImageWeb = bytes;
        });
      } else {
        // For mobile, use File
        setState(() {
          _profileImage = File(pickedFile.path);
        });
      }
    }
  }

  Future<String?> _uploadProfileImage() async {
    try {
      final user = firebase_auth.FirebaseAuth.instance.currentUser;
      if (user == null) return null;

      // If no new image is selected, return the existing URL
      if (kIsWeb && _profileImageWeb == null || !kIsWeb && _profileImage == null) {
        return widget.profileImageUrl;
      }

      final fileExtension = kIsWeb ? 'png' : _profileImage!.path.split('.').last;
      final fileName = '${user.uid}_${DateTime.now().millisecondsSinceEpoch}.$fileExtension';
      final filePath = 'profile-pictures/$fileName';

      // Upload image to Supabase Storage
      if (kIsWeb) {
        if (_profileImageWeb != null) {
          await Supabase.instance.client.storage
              .from('profile-pictures')
              .uploadBinary(fileName, _profileImageWeb!);
        }
      } else {
        if (_profileImage != null) {
          await Supabase.instance.client.storage
              .from('profile-pictures')
              .upload(fileName, _profileImage!);
        }
      }

      // Get the public URL of the uploaded image
      final imageUrl = Supabase.instance.client.storage
          .from('profile-pictures')
          .getPublicUrl(fileName);

      return imageUrl;
    } catch (e) {
      print('Error uploading image: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to upload image: $e')),
      );
      return widget.profileImageUrl; // Return existing URL if upload fails
    }
  }

  Future<void> _saveProfile() async {
    if (_formKey.currentState!.validate()) {
      setState(() {
        _isLoading = true;
      });

      try {
        final user = firebase_auth.FirebaseAuth.instance.currentUser;
        if (user == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No user is logged in.')),
          );
          return;
        }

        // Upload profile image and get the URL
        String? newProfileImageUrl = await _uploadProfileImage();

        // Update user data in Firestore
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .update({
          'name': _nameController.text.trim(),
          'email': _emailController.text.trim(),
          'phone': _phoneController.text.trim(),
          'address': _addressController.text.trim(),
          'gender': _selectedGender,
          'age': int.tryParse(_ageController.text.trim()) ?? 0,
          'height': double.tryParse(_heightController.text.trim()) ?? 0.0,
          'weight': double.tryParse(_weightController.text.trim()) ?? 0.0,
          'medicalHistory': _medicalHistoryController.text.trim(),
          'allergies': _allergiesController.text.trim(),
          'medications': _medicationsController.text.trim(),
          'profileImageUrl': newProfileImageUrl ?? widget.profileImageUrl,
        });

        // Show success message
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile updated successfully!')),
        );

        // Return updated data
        Navigator.pop(context, {
          'name': _nameController.text.trim(),
          'email': _emailController.text.trim(),
          'phone': _phoneController.text.trim(),
          'address': _addressController.text.trim(),
          'gender': _selectedGender,
          'age': _ageController.text.trim(),
          'height': _heightController.text.trim(),
          'weight': _weightController.text.trim(),
          'medicalHistory': _medicalHistoryController.text.trim(),
          'allergies': _allergiesController.text.trim(),
          'medications': _medicationsController.text.trim(),
          'profileImageUrl': newProfileImageUrl ?? widget.profileImageUrl,
        });
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update profile: $e')),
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
      appBar: AppBar(
        backgroundColor: const Color(0xFFFF4C4C),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Edit Profile',
          style: GoogleFonts.orbitron(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 26,
          ),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              // Profile Picture
              GestureDetector(
                onTap: _pickImage,
                child: Stack(
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white,
                          width: 3,
                        ),
                      ),
                      child: CircleAvatar(
                        radius: 50,
                        backgroundColor: const Color(0xFFFF4C4C).withOpacity(0.1),
                        backgroundImage: kIsWeb
                            ? (_profileImageWeb != null
                                ? MemoryImage(_profileImageWeb!)
                                : (widget.profileImageUrl != null && widget.profileImageUrl!.isNotEmpty
                                    ? NetworkImage(widget.profileImageUrl!)
                                    : null) as ImageProvider?)
                            : (_profileImage != null
                                ? FileImage(_profileImage!)
                                : (widget.profileImageUrl != null && widget.profileImageUrl!.isNotEmpty
                                    ? NetworkImage(widget.profileImageUrl!)
                                    : null) as ImageProvider?),
                        child: (kIsWeb
                                    ? _profileImageWeb == null
                                    : _profileImage == null) &&
                                (widget.profileImageUrl == null || widget.profileImageUrl!.isEmpty)
                            ? Icon(
                                Icons.person,
                                size: 50,
                                color: const Color(0xFFFF4C4C),
                              )
                            : null,
                      ),
                    ),
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: _pickImage,
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFF4C4C),
                              border: Border.all(
                                color: Colors.white,
                                width: 2,
                              ),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Icon(
                              Icons.upload,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Basic Information Section
              _buildSectionTitle('Basic Information'),
              _buildTextField(
                controller: _nameController,
                label: 'Name',
                validator: (value) =>
                    value?.isEmpty ?? true ? 'Please enter your name' : null,
              ),
              const SizedBox(height: 16),
              _buildTextField(
                controller: _emailController,
                label: 'Email',
                validator: (value) {
                  if (value?.isEmpty ?? true) return 'Please enter your email';
                  if (!RegExp(
                          r"^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$")
                      .hasMatch(value!)) {
                    return 'Please enter a valid email';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              _buildTextField(
                controller: _phoneController,
                label: 'Phone',
                validator: (value) => value?.isEmpty ?? true
                    ? 'Please enter your phone number'
                    : null,
              ),
              const SizedBox(height: 16),
              _buildTextField(
                controller: _addressController,
                label: 'Address',
                maxLines: 2,
                validator: (value) =>
                    value?.isEmpty ?? true ? 'Please enter your address' : null,
              ),
              const SizedBox(height: 16),

              // Health Information Section
              _buildSectionTitle('Health Information'),
              _buildTextField(
                controller: _ageController,
                label: 'Age',
                keyboardType: TextInputType.number,
                validator: (value) =>
                    value?.isEmpty ?? true ? 'Please enter your age' : null,
              ),
              const SizedBox(height: 16),
              _buildTextField(
                controller: _heightController,
                label: 'Height (cm)',
                keyboardType: TextInputType.number,
                validator: (value) =>
                    value?.isEmpty ?? true ? 'Please enter your height' : null,
              ),
              const SizedBox(height: 16),
              _buildTextField(
                controller: _weightController,
                label: 'Weight (kg)',
                keyboardType: TextInputType.number,
                validator: (value) =>
                    value?.isEmpty ?? true ? 'Please enter your weight' : null,
              ),
              const SizedBox(height: 16),

              // Medical Information Section
              _buildSectionTitle('Medical Information'),
              _buildTextField(
                controller: _medicalHistoryController,
                label: 'Medical History',
                maxLines: 3,
              ),
              const SizedBox(height: 16),
              _buildTextField(
                controller: _allergiesController,
                label: 'Allergies',
                maxLines: 2,
              ),
              const SizedBox(height: 16),
              _buildTextField(
                controller: _medicationsController,
                label: 'Current Medications',
                maxLines: 2,
              ),
              const SizedBox(height: 16),

              // Gender Selection
              const Text(
                "Select Your Gender",
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              _buildGenderDropdown(),
              const SizedBox(height: 16),

              // Password Field
              _buildTextField(
                controller: _passwordController,
                label: 'New Password (optional)',
                obscureText: true,
              ),
              const SizedBox(height: 20),

              // Save Button
              _buildSaveButton(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: Color(0xFFFF4C4C),
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    bool obscureText = false,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
    int? maxLines = 1,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      maxLines: maxLines,
      decoration: InputDecoration(
        labelText: label,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        filled: true,
        fillColor: Colors.grey[100],
      ),
      validator: validator,
    );
  }

  Widget _buildGenderDropdown() {
    return DropdownButtonFormField<String>(
      value: _selectedGender,
      items: const [
        DropdownMenuItem(value: 'Male', child: Text('Male')),
        DropdownMenuItem(value: 'Female', child: Text('Female')),
        DropdownMenuItem(value: 'Other', child: Text('Other')),
      ],
      onChanged: (value) {
        setState(() {
          _selectedGender = value;
        });
      },
      decoration: InputDecoration(
        filled: true,
        fillColor: Colors.grey[100],
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
      validator: (value) => value == null ? 'Please select your gender' : null,
    );
  }

  Widget _buildSaveButton() {
    return Container(
      width: double.infinity,
      height: 55,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFF4C4C), Color(0xFFFF6666)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFF4C4C).withOpacity(0.3),
            spreadRadius: 1,
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ElevatedButton(
        onPressed: _isLoading ? null : _saveProfile,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
        child: _isLoading
            ? const CircularProgressIndicator(color: Colors.white)
            : const Text(
                'Save Changes',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
      ),
    );
  }
}