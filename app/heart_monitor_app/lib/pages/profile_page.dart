import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'edit_profile_page.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  _ProfilePageState createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  // User data variables
  String name = "Loading...";
  String email = "Loading...";
  String phone = "Loading...";
  String gender = "Loading...";
  String? profileImageUrl;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchUserData();
  }

  Future<void> _fetchUserData() async {
    try {
      final User? user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No user is logged in.')),
        );
        return;
      }

      final DocumentSnapshot userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();

      if (userDoc.exists) {
        final data = userDoc.data() as Map<String, dynamic>? ?? {};
        setState(() {
          name = data['name'] ?? 'No Name';
          email = data['email'] ?? 'No Email';
          phone = data['phone'] ?? 'No Phone';
          gender = data['gender'] ?? 'No Gender';
          profileImageUrl = data['profileImageUrl'] as String? ?? '';
          _isLoading = false;
        });
      } else {
        // If document doesn't exist, set default values
        setState(() {
          name = 'No Name';
          email = user.email ?? 'No Email';
          phone = 'No Phone';
          gender = 'No Gender';
          profileImageUrl = '';
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error fetching user data: $e');
      setState(() {
        _isLoading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to fetch user data: $e')),
      );
    }
  }

  Future<void> _deleteAccount() async {
    final User? user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .delete();
      await user.delete();

      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.remove('email');
      await prefs.remove('password');
      await prefs.remove('rememberMe');

      Navigator.pushReplacementNamed(context, '/login');
    } catch (e) {
      print('Error deleting account: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to delete account: $e')),
      );
    }
  }

  Future<void> _showDeleteAccountDialog() async {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Delete Account'),
          content: const Text(
              'Are you sure you want to delete your account? This action cannot be undone.'),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () async {
                Navigator.of(context).pop();
                await _deleteAccount();
              },
              child: const Text('Delete', style: TextStyle(color: Colors.red)),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'User Profile',
          style: GoogleFonts.orbitron(
            fontSize: 26,
            fontWeight: FontWeight.w900,
            color: Colors.white,
          ),
        ),
        backgroundColor: const Color(0xFFFF4C4C),
        elevation: 0,
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFFFF4C4C)))
          : SingleChildScrollView(
              child: Column(
                children: [
                  // Profile Header with Image
                  Container(
                    height: 200,
                    decoration: const BoxDecoration(
                      color: Color(0xFFFF4C4C),
                      borderRadius: BorderRadius.only(
                        bottomLeft: Radius.circular(30),
                        bottomRight: Radius.circular(30),
                      ),
                    ),
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          // Profile Picture with fallback
                          Stack(
                            children: [
<<<<<<< HEAD
                              profileImageUrl != null &&
                                      profileImageUrl!.isNotEmpty
                                  ? CachedNetworkImage(
                                      imageUrl: profileImageUrl!,
                                      imageBuilder: (context, imageProvider) =>
                                          CircleAvatar(
=======
                              profileImageUrl != null && profileImageUrl!.isNotEmpty
                                  ? CachedNetworkImage(
                                      imageUrl: profileImageUrl!,
                                      imageBuilder: (context, imageProvider) => CircleAvatar(
>>>>>>> e1c3e9c114aafd2e97fa3a4f86af9a2e88060628
                                        radius: 40,
                                        backgroundImage: imageProvider,
                                        backgroundColor: Colors.transparent,
                                      ),
                                      placeholder: (context, url) => Container(
                                        width: 80,
                                        height: 80,
                                        decoration: BoxDecoration(
                                          color: Colors.white.withOpacity(0.9),
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Center(
<<<<<<< HEAD
                                          child: CircularProgressIndicator(
                                              color: Color(0xFFFF4C4C)),
                                        ),
                                      ),
                                      errorWidget: (context, url, error) =>
                                          _buildInitialAvatar(),
                                    )
                                  : _buildInitialAvatar(),
                              if (profileImageUrl != null &&
                                  profileImageUrl!.isNotEmpty)
=======
                                          child: CircularProgressIndicator(color: Color(0xFFFF4C4C)),
                                        ),
                                      ),
                                      errorWidget: (context, url, error) => _buildInitialAvatar(),
                                    )
                                  : _buildInitialAvatar(),
                              if (profileImageUrl != null && profileImageUrl!.isNotEmpty)
>>>>>>> e1c3e9c114aafd2e97fa3a4f86af9a2e88060628
                                Positioned(
                                  right: 0,
                                  bottom: 0,
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      shape: BoxShape.circle,
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withOpacity(0.2),
                                          spreadRadius: 1,
                                          blurRadius: 3,
                                          offset: const Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                    child: IconButton(
<<<<<<< HEAD
                                      icon: const Icon(Icons.delete_outline,
                                          color: Color(0xFFFF4C4C)),
=======
                                      icon: const Icon(Icons.delete_outline, color: Color(0xFFFF4C4C)),
>>>>>>> e1c3e9c114aafd2e97fa3a4f86af9a2e88060628
                                      onPressed: () => _showRemoveImageDialog(),
                                      iconSize: 20,
                                      padding: const EdgeInsets.all(4),
                                      constraints: const BoxConstraints(),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Text(
                            name,
                            style: GoogleFonts.poppins(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            email,
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              color: Colors.white.withOpacity(0.9),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Rest of your existing profile details card...
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Card(
                      elevation: 4,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Personal Information',
                              style: GoogleFonts.poppins(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFFFF4C4C),
                              ),
                            ),
                            const SizedBox(height: 20),
                            _buildInfoCard('Name', name, Icons.person),
                            _buildInfoCard('Email', email, Icons.email),
                            _buildInfoCard('Phone', phone, Icons.phone),
                            StreamBuilder<DocumentSnapshot>(
                              stream: FirebaseFirestore.instance
                                  .collection('users')
                                  .doc(FirebaseAuth.instance.currentUser?.uid)
                                  .snapshots(),
                              builder: (context, snapshot) {
                                if (snapshot.hasData && snapshot.data != null) {
                                  final userData = snapshot.data!.data()
                                      as Map<String, dynamic>;
                                  return Column(
                                    children: [
                                      _buildInfoCard(
                                        'Address',
                                        userData['address']
                                                    ?.toString()
                                                    .isEmpty ??
                                                true
                                            ? 'Not provided'
                                            : userData['address'],
                                        Icons.location_on,
                                      ),
                                      _buildInfoCard(
                                        'Age',
                                        userData['age']?.toString().isEmpty ??
                                                true
                                            ? 'Not provided'
                                            : '${userData['age']} years',
                                        Icons.calendar_today,
                                      ),
                                      _buildInfoCard(
                                        'Height',
                                        userData['height']
                                                    ?.toString()
                                                    .isEmpty ??
                                                true
                                            ? 'Not provided'
                                            : '${userData['height']} cm',
                                        Icons.height,
                                      ),
                                      _buildInfoCard(
                                        'Weight',
                                        userData['weight']
                                                    ?.toString()
                                                    .isEmpty ??
                                                true
                                            ? 'Not provided'
                                            : '${userData['weight']} kg',
                                        Icons.monitor_weight,
                                      ),
                                      _buildInfoCard(
                                        'Gender',
                                        userData['gender'] ?? 'Not provided',
                                        Icons.person_outline,
                                      ),
                                      _buildInfoCard(
                                        'Medical History',
                                        userData['medicalHistory']
                                                    ?.toString()
                                                    .isEmpty ??
                                                true
                                            ? 'Not provided'
                                            : userData['medicalHistory'],
                                        Icons.medical_services,
                                      ),
                                      _buildInfoCard(
                                        'Allergies',
                                        userData['allergies']
                                                    ?.toString()
                                                    .isEmpty ??
                                                true
                                            ? 'Not provided'
                                            : userData['allergies'],
                                        Icons.warning,
                                      ),
                                      _buildInfoCard(
                                        'Medications',
                                        userData['medications']
                                                    ?.toString()
                                                    .isEmpty ??
                                                true
                                            ? 'Not provided'
                                            : userData['medications'],
                                        Icons.medication,
                                      ),
                                    ],
                                  );
                                }
                                return const Center(
                                    child: CircularProgressIndicator());
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Action Buttons
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      children: [
                        _buildActionButton(
                          'Edit Profile',
                          Icons.edit,
                          () async {
                            final updatedProfile = await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => EditProfilePage(
                                  name: name,
                                  email: email,
                                  phone: phone,
                                  gender: gender,
                                  profileImageUrl: profileImageUrl,
                                ),
                              ),
                            );
                            if (updatedProfile != null) {
                              setState(() {
                                name = updatedProfile['name'];
                                email = updatedProfile['email'];
                                phone = updatedProfile['phone'];
                                gender = updatedProfile['gender'];
                                profileImageUrl =
                                    updatedProfile['profileImageUrl'];
                              });
                            }
                          },
                        ),
                        const SizedBox(height: 12),
                        _buildActionButton(
                          'Log Out',
                          Icons.logout,
                          () async {
                            final SharedPreferences prefs =
                                await SharedPreferences.getInstance();
                            await prefs.remove('email');
                            await prefs.remove('password');
                            await prefs.remove('rememberMe');
                            await FirebaseAuth.instance.signOut();
                            Navigator.pushReplacementNamed(context, '/login');
                          },
                          isLogout: true,
                        ),
                        const SizedBox(height: 12),
                        _buildActionButton(
                          'Delete Account',
                          Icons.delete_forever,
                          _showDeleteAccountDialog,
                          isDelete: true,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
    );
  }

  Widget _buildInitialAvatar() {
    return Container(
      width: 80,
      height: 80,
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.9),
        shape: BoxShape.circle,
        border: Border.all(
          color: const Color(0xFFFF4C4C).withOpacity(0.3),
          width: 2,
        ),
      ),
      child: Center(
        child: Text(
          name.isNotEmpty ? name[0].toUpperCase() : 'A',
          style: GoogleFonts.poppins(
            fontSize: 40,
            fontWeight: FontWeight.bold,
            color: const Color(0xFFFF4C4C),
          ),
        ),
      ),
    );
  }

  Widget _buildInfoCard(String label, String value, IconData icon) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFFFF4C4C)),
          const SizedBox(width: 16),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: Colors.grey,
                  fontSize: 14,
                ),
              ),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton(String text, IconData icon, VoidCallback onPressed,
      {bool isLogout = false, bool isDelete = false}) {
    return Container(
      width: double.infinity,
      height: 50,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDelete
              ? [Colors.red.shade700, Colors.red.shade900]
              : isLogout
                  ? [Colors.grey.shade700, Colors.grey.shade900]
                  : [const Color(0xFFFF4C4C), const Color(0xFFFF6666)],
        ),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: isDelete
                ? Colors.red.withOpacity(0.3)
                : isLogout
                    ? Colors.grey.withOpacity(0.3)
                    : const Color(0xFFFF4C4C).withOpacity(0.3),
            spreadRadius: 1,
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ElevatedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, color: Colors.white),
        label: Text(
          text,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  Future<void> _showRemoveImageDialog() async {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Remove Profile Picture'),
<<<<<<< HEAD
          content: const Text(
              'Are you sure you want to remove your profile picture?'),
=======
          content: const Text('Are you sure you want to remove your profile picture?'),
>>>>>>> e1c3e9c114aafd2e97fa3a4f86af9a2e88060628
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () async {
                Navigator.of(context).pop();
                await _removeProfileImage();
              },
              child: const Text('Remove', style: TextStyle(color: Colors.red)),
            ),
          ],
        );
      },
    );
  }

  Future<void> _removeProfileImage() async {
    try {
      final User? user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .update({'profileImageUrl': ''});

      setState(() {
        profileImageUrl = '';
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile picture removed successfully')),
      );
    } catch (e) {
      print('Error removing profile image: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to remove profile picture: $e')),
      );
    }
  }
<<<<<<< HEAD
}
=======
}
>>>>>>> e1c3e9c114aafd2e97fa3a4f86af9a2e88060628
