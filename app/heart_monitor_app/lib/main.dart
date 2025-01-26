import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart'; // Import Firebase Core
import 'firebase_options.dart'; // Import Firebase Options (generated file)
import 'package:provider/provider.dart'; // For state management (if using Provider)
import 'theme_provider.dart'; // Import your ThemeProvider (if using themes)
import 'pages/login_page.dart'; // Import your LoginPage
import 'pages/registration_page.dart'; // Import your RegistrationPage
import 'pages/home_page.dart'; // Import your HomePage
import 'pages/recording_page.dart'; // Import your RecordingPage
import 'pages/profile_page.dart'; // Import your ProfilePage
import 'pages/history_page.dart'; // Import your HistoryPage
import 'pages/Doctor_Consultation.dart'; // Import your DoctorConsultationPage
import 'doctor pages/Doctor_Dashboard.dart'; // Import your DoctorDashboardPage
import 'doctor pages/Detailed_Patient.dart'; // Import your PatientDetailsPage
import 'doctor pages/Manage_Patients.dart'; // Import your ManagePatientsPage
import 'pages/settings_page.dart'; // Import your SettingsPage
import 'pages/forgot_password_page.dart'; // Import your ForgotPasswordPage
import 'doctor pages/patient_analytics_page.dart'; // Import your PatientAnalyticsPage
import 'pages/chat_page.dart'; // Import your ChatPage
import 'package:logger/logger.dart'; // For logging
import 'doctor pages/DoctorsPatients.dart'; // Import your DoctorsPatientsPage

final logger = Logger();

void main() async {
  // Ensure Flutter is initialized
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase with error handling
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    logger.e('Firebase initialization failed: $e');
  }

  // Run the app
  runApp(
    ChangeNotifierProvider(
      create: (_) => ThemeProvider(), // Provide your ThemeProvider
      child: const HeartMonitorApp(),
    ),
  );
}

class HeartMonitorApp extends StatelessWidget {
  const HeartMonitorApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Heart Monitor App',
      theme: AppThemes.lightTheme(), // Light theme
      darkTheme: AppThemes.darkTheme(), // Dark theme
      themeMode: themeProvider.isDarkMode ? ThemeMode.dark : ThemeMode.light, // Theme mode
      home: FutureBuilder(
        future: Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        ),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.done) {
            return const LoginPage(); // Navigate to LoginPage after initialization
          }
          return const SplashScreen(); // Show splash screen while initializing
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
          '/detailedPatient': (context) => const PatientDetailsPage(),
          '/managePatients': (context) => const ManagePatientsPage(),
          '/settings': (context) => const SettingsPage(),
          '/forgetpass': (context) =>  ForgotPasswordPage(),
          '/patientAnalytics': (context) =>  PatientAnalyticsPage(),
          '/chat': (context) => const ChatPage(recipientName: 'Dr. Smith'),
          '/doctorsPatients': (context) => const DoctorsPatientsPage(),
        };

        final builder = routes[settings.name];
        if (builder != null) {
          return _createRoute(builder(context));
        }
        return null;
      },
    );
  }

  // Custom page transition (slide from right to left)
  PageRouteBuilder _createRoute(Widget page) {
    return PageRouteBuilder(
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        const begin = Offset(1.0, 0.0); // Slide from right to left
        const end = Offset.zero;
        const curve = Curves.easeInOut;
        var tween = Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
        var offsetAnimation = animation.drive(tween);

        return SlideTransition(
          position: offsetAnimation,
          child: child,
        );
      },
    );
  }
}

// Splash Screen
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: CircularProgressIndicator(),
      ),
    );
  }
}

// Theme Definitions
class AppThemes {
  static ThemeData lightTheme() {
    return ThemeData(
      brightness: Brightness.light,
      primaryColor: const Color(0xFFFF4C4C), // Heart Red
      colorScheme: const ColorScheme.light(
        primary: Color(0xFFFF4C4C), // Heart Red
        secondary: Color(0xFF0078FF), // Vital Blue
        surface: Color(0xFFF8F9FA), // Soft White
        background: Color(0xFFF8F9FA), // Soft White
        onPrimary: Colors.white, // Text on primary color
        onSecondary: Colors.white, // Text on secondary color
        onSurface: Color(0xFF495057), // Charcoal Gray
        onBackground: Color(0xFF495057), // Charcoal Gray
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: const Color(0xFFFF4C4C), // Heart Red
        foregroundColor: Colors.white, // White text/icons
        elevation: 0,
        centerTitle: true,
        titleTextStyle: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
      ),
      textTheme: const TextTheme(
        bodyLarge: TextStyle(color: Color(0xFF495057)), // Charcoal Gray
        bodyMedium: TextStyle(color: Color(0xFF495057)), // Charcoal Gray
        titleLarge: TextStyle(color: Color(0xFF495057)), // Charcoal Gray
        titleMedium: TextStyle(color: Color(0xFF495057)), // Charcoal Gray
      ),
      cardTheme: CardTheme(
        color: Colors.white,
        elevation: 3,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      buttonTheme: const ButtonThemeData(
        buttonColor: Color(0xFFFF4C4C), // Heart Red
        textTheme: ButtonTextTheme.primary,
      ),
      dividerTheme: const DividerThemeData(
        color: Color(0xFFE9ECEF), // Light Gray
        thickness: 1,
      ),
    );
  }

  static ThemeData darkTheme() {
    return ThemeData(
      brightness: Brightness.dark,
      primaryColor: const Color(0xFFD64040), // Deep Heart Red
      colorScheme: const ColorScheme.dark(
        primary: Color(0xFFD64040), // Deep Heart Red
        secondary: Color(0xFF0056B3), // Midnight Blue
        surface: Color(0xFF121212), // Dark Charcoal
        background: Color(0xFF121212), // Dark Charcoal
        onPrimary: Colors.white, // Text on primary color
        onSecondary: Colors.white, // Text on secondary color
        onSurface: Color(0xFFB0B0B0), // Soft Gray
        onBackground: Color(0xFFB0B0B0), // Soft Gray
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: const Color(0xFFD64040), // Deep Heart Red
        foregroundColor: Colors.white, // White text/icons
        elevation: 0,
        centerTitle: true,
        titleTextStyle: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
      ),
      textTheme: const TextTheme(
        bodyLarge: TextStyle(color: Color(0xFFB0B0B0)), // Soft Gray
        bodyMedium: TextStyle(color: Color(0xFFB0B0B0)), // Soft Gray
        titleLarge: TextStyle(color: Color(0xFFB0B0B0)), // Soft Gray
        titleMedium: TextStyle(color: Color(0xFFB0B0B0)), // Soft Gray
      ),
      cardTheme: CardTheme(
        color: const Color(0xFF303030), // Light Gray Highlights
        elevation: 3,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      buttonTheme: const ButtonThemeData(
        buttonColor: Color(0xFFD64040), // Deep Heart Red
        textTheme: ButtonTextTheme.primary,
      ),
      dividerTheme: const DividerThemeData(
        color: Color(0xFF303030), // Light Gray Highlights
        thickness: 1,
      ),
    );
  }
}