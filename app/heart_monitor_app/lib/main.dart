import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:google_fonts/google_fonts.dart';
import 'firebase_options.dart';
import 'package:provider/provider.dart';
import 'theme_provider.dart';
import 'pages/login_page.dart';
import 'pages/registration_page.dart';
import 'pages/home_page.dart';
import 'pages/recording_page.dart';
import 'pages/profile_page.dart';
import 'pages/history_page.dart';
import 'pages/Doctor_Consultation.dart';
import 'doctor pages/Doctor_Dashboard.dart';
import 'doctor pages/Detailed_Patient.dart';
import 'doctor pages/Manage_Patients.dart';
import 'pages/forgot_password_page.dart';
import 'doctor pages/patient_analytics_page.dart';
import 'pages/chat_page.dart';
import 'package:logger/logger.dart';
import 'doctor pages/DoctorsPatients.dart';
import 'pages/update_assigned_doctor.dart';
import 'dart:math';
import 'dart:async';
import 'admin_pages/admin_Dashboard.dart';
import 'admin_pages/setting_dashboard.dart';
import 'pages/device_page.dart';
import 'doctor pages/Doctor_Profile.dart';
import 'doctor pages/Doctor_Settings.dart';
import 'package:supabase_flutter/supabase_flutter.dart'; // Add this import
import 'doctor pages/doctor_appointment.dart';
import 'package:onesignal_flutter/onesignal_flutter.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'services/onesignal_notification_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;

final logger = Logger();
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final appLinks = AppLinks();
  appLinks.allUriLinkStream.listen((uri) {
    logger.i('Deep link received: $uri');
  });

  try {
    // Initialize Firebase 
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );

    // Initialize OneSignal
    OneSignal.initialize("605fc837-7d5f-44ec-8aa7-51a01d1d02e0");
    OneSignal.Notifications.requestPermission(true);
    
    // Initialize Supabase
    await Supabase.initialize(
      url: 'https://uvztqucqldeaflmckozx.supabase.co',
      anonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InV2enRxdWNxbGRlYWZsbWNrb3p4Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3NDIyMTY4OTgsImV4cCI6MjA1Nzc5Mjg5OH0.fKD-kOr07BSoRlAfejfBmrh-OxMRLUA0o_VNrgM8F1g',
    );
  } catch (e) {
    logger.e('Initialization failed: $e');
  }

  runApp(
      ChangeNotifierProvider(
      create: (_) => ThemeProvider(),
        child: const HeartMonitorApp(),
    ),
  );
}

class HeartMonitorApp extends StatefulWidget {
  const HeartMonitorApp({super.key});

  @override
  State<HeartMonitorApp> createState() => _HeartMonitorAppState();
}

class _HeartMonitorAppState extends State<HeartMonitorApp> with WidgetsBindingObserver {
  StreamSubscription? _authStateSubscription;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _setupOneSignalHandlers();
    _setupAuthListener();
    _updateOnlineStatus(true);
  }

  void _setupAuthListener() {
    _authStateSubscription = FirebaseAuth.instance.authStateChanges().listen((firebase_auth.User? user) {
      if (user != null) {
        // User logged in, save OneSignal player ID
        OneSignalNotificationService.initializeAndSavePlayerId();
      }
    });
  }

  void _setupOneSignalHandlers() {
    // Handle notification clicks
    OneSignal.Notifications.addClickListener((event) {
      final data = event.notification.additionalData;
      
      if (data != null) {
        final notificationType = data['type'];
        
        if (notificationType == 'chat_message') {
          final chatId = data['chatId'];
          final senderName = data['senderName'] ?? 'User';
          final senderId = data['senderId'] ?? '';
          
          // Navigate to chat page
          navigatorKey.currentState?.pushNamed(
            '/chat',
            arguments: {
              'chatId': chatId,
              'recipientName': senderName,
              'recipientId': senderId,
            },
          );
        } else if (notificationType == 'new_appointment') {
          // Navigate to doctor appointments page
          navigatorKey.currentState?.pushNamed('/doctorAppointments');
        } else if (notificationType == 'appointment_status_update') {
          // Navigate to appointments or history page based on user role
          navigatorKey.currentState?.pushNamed('/history');
        }
      }
    });

    // Handle foreground notifications
    OneSignal.Notifications.addForegroundWillDisplayListener((event) {
      // You can customize how notifications appear when app is in foreground
      // For example, you might want to show a snackbar instead of the notification
      final data = event.notification.additionalData;
      
      if (data != null && data['type'] == 'chat_message') {
        // You could show a custom in-app notification here
        // For now, let the notification display normally
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _authStateSubscription?.cancel();
    _updateOnlineStatus(false);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _updateOnlineStatus(true);
      // Re-save player ID when app resumes in case it changed
      if (FirebaseAuth.instance.currentUser != null) {
        OneSignalNotificationService.initializeAndSavePlayerId();
      }
    } else if (state == AppLifecycleState.paused) {
      _updateOnlineStatus(false);
    }
  }

  void _updateOnlineStatus(bool isOnline) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      try {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .update({
          'isOnline': isOnline,
          'lastSeen': FieldValue.serverTimestamp(),
        });
      } catch (e) {
        logger.e('Error updating online status: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);

    return MaterialApp(
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      title: 'SONOCARDIA',
      theme: AppThemes.lightTheme(),
      darkTheme: AppThemes.darkTheme(),
      themeMode: themeProvider.isDarkMode ? ThemeMode.dark : ThemeMode.light,
      home: FutureBuilder(
        future: Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        ),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.done) {
            return const SplashScreen();
          }
          return const Center(child: CircularProgressIndicator());
        },
      ),
      onGenerateRoute: (settings) {
        final routes = <String, WidgetBuilder>{
          '/login': (context) => const LoginPage(),
          '/register': (context) => const RegistrationPage(),
          '/home': (context) => const HomePage(),
          '/record': (context) => const RecordingPage(),
          '/profile': (context) => const ProfilePage(),
          '/history': (context) => const HistoryPage(),
          '/DoctorConsultation': (context) => const DoctorConsultationPage(),
          '/doctorDashboard': (context) => const DoctorDashboardPage(),
          '/managePatients': (context) => const ManagePatientsPage(),
          '/settings': (context) => const SettingDashboard(),
          '/forgetpass': (context) => ForgotPasswordPage(),
         // '/patientAnalytics': (context) => PatientAnalyticsPage(),
          '/doctorsPatients': (context) => const DoctorsPatientsPage(),
          '/doctorProfile': (context) => const DoctorProfilePage(),
          '/updateAssignedDoctor': (context) =>
              UpdateAssignedDoctorPage(userId: settings.arguments as String),
                    '/chat': (context) {
            final args = settings.arguments as Map<String, dynamic>;
            return ChatPage(
              chatId: args['chatId'],
              recipientName: args['recipientName'],
              recipientId: args['recipientId'],
            );
          },
          '/adminDashboard': (context) => const AdminDashboard(),
          '/device': (context) => const DevicePage(),
          '/doctorSettings': (context) => const DoctorSettingsPage(),
          '/doctorAppointments': (context) => const DoctorAppointmentPage(),
        };

        // Handle dynamic routes
        if (settings.name == '/detailedPatient') {
          final userId =
              settings.arguments as String; // Extract userId from arguments
          return MaterialPageRoute(
            builder: (context) => PatientDetailsPage(userId: userId),
          );
        }

        // Default route handling
        final builder = routes[settings.name];
        if (builder != null) {
          return MaterialPageRoute(builder: builder);
        }

        // Handle unknown routes
        return MaterialPageRoute(
          builder: (context) => const Scaffold(
            body: Center(
              child: Text('Page not found'),
            ),
          ),
        );
      },
    );
  }

  // ignore: unused_element
  PageRouteBuilder _createRoute(Widget page) {
    return PageRouteBuilder(
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        const begin = Offset(1.0, 0.0);
        const end = Offset.zero;
        const curve = Curves.easeInOut;
        var tween =
            Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
        var offsetAnimation = animation.drive(tween);

        return SlideTransition(
          position: offsetAnimation,
          child: child,
        );
      },
    );
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  late Animation<double> _opacityAnimation;
  final List<Widget> _hearts = [];
  final Random random = Random();
  bool _heartsGenerated = false;

  List<double> wavePoints =
      List.generate(100, (index) => sin(index * 0.1) * 0.5);
  Timer? _timer;
  double phase = 0.0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(seconds: 1),
      vsync: this,
    );

    _scaleAnimation = Tween<double>(begin: 0.5, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutBack),
    );

    _opacityAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeIn),
    );

    _controller.forward();

    // Animate waveform
    _timer = Timer.periodic(const Duration(milliseconds: 50), (timer) {
      setState(() {
        phase += 0.1;
        wavePoints = List.generate(
            100,
            (index) =>
                sin(index * 0.1 + phase) * 0.5 +
                sin(index * 0.2 + phase * 1.2) * 0.3);
      });
    });

    // Add automatic navigation after 3 seconds
    Future.delayed(const Duration(seconds: 4), () {
      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (context) => const LoginPage()),
        );
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_heartsGenerated) {
      _generateHearts();
      _heartsGenerated = true;
    }
  }

  void _generateHearts() {
    _hearts.clear();
    for (int i = 0; i < 20; i++) {
      _hearts.add(_buildFloatingHeart(i));
    }
  }

  Widget _buildFloatingHeart(int index) {
    final random = Random();
    return AnimatedPositioned(
      duration: Duration(milliseconds: 2000 + random.nextInt(2000)),
      left:
          MediaQuery.of(context).size.width * (random.nextDouble() * 0.8 + 0.1),
      top: MediaQuery.of(context).size.height *
          (random.nextDouble() * 0.8 + 0.1),
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 2000),
        opacity: random.nextDouble() * 0.5 + 0.1,
        child: Icon(
          Icons.favorite,
          color: Colors.red.withAlpha((0.3 * 255).round()),
          size: 20.0 + random.nextDouble() * 30,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFE6E6),
      body: Stack(
        children: [
          // Waveform background
          CustomPaint(
            size: Size(MediaQuery.of(context).size.width,
                MediaQuery.of(context).size.height),
            painter: WaveformPainter(wavePoints: wavePoints),
          ),

          // Main content
          Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Logo image
                Image.asset(
                  'assets/images/logo_project.png', // Update this path to match your logo's location
                  width: 150, // Adjust size as needed
                  height: 150,
                ),
                const SizedBox(height: 20),
                AnimatedBuilder(
                  animation: _controller,
                  builder: (context, child) {
                    return Transform.scale(
                      scale: _scaleAnimation.value,
                      child: Opacity(
                        opacity: _opacityAnimation.value,
                        child: ShaderMask(
                          shaderCallback: (bounds) => const LinearGradient(
                            colors: [
                              Color(0xFFFF0000),
                              Color(0xFFFF4C4C),
                            ],
                          ).createShader(bounds),
                          child: Text(
                            'SONOCARDIA',
                            style: TextStyle(
                              // fontSize: 48,
                              fontSize: MediaQuery.of(context).size.width * 0.11,
                              // color: Colors.red,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                              letterSpacing: 3,
                              fontFamily: GoogleFonts.orbitron().fontFamily,
                              shadows: const [
                                Shadow(
                                  color: Colors.black26,
                                  offset: Offset(2, 2),
                                  blurRadius: 4,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class WaveformPainter extends CustomPainter {
  final List<double> wavePoints;

  WaveformPainter({required this.wavePoints});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.red.withOpacity(0.3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;

    final path = Path();
    final width = size.width;
    final height = size.height;
    final centerY = height / 2;
    final spacing = width / (wavePoints.length - 1);
    final amplitude = height * 0.1;

    path.moveTo(0, centerY + wavePoints[0] * amplitude);

    for (int i = 1; i < wavePoints.length; i++) {
      final x = spacing * i;
      final y = centerY + wavePoints[i] * amplitude;
      path.lineTo(x, y);
    }

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

class AppThemes {
  static ThemeData lightTheme() {
    return ThemeData(
      brightness: Brightness.light,
      primaryColor: const Color(0xFFFF4C4C),
      colorScheme: const ColorScheme.light(
        primary: Color(0xFFFF4C4C),
        secondary: Color(0xFF0078FF),
      ),
    );
  }

  static ThemeData darkTheme() {
    return ThemeData(
      brightness: Brightness.dark,
      primaryColor: const Color(0xFFD64040),
      colorScheme: const ColorScheme.dark(
        primary: Color(0xFFD64040),
        secondary: Color(0xFF0056B3),
      ),
    );
  }
}