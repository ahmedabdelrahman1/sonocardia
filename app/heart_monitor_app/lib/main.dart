import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart'; // Import Firebase Core
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart'; // For custom fonts
import 'firebase_options.dart'; // Import Firebase Options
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
import 'pages/settings_page.dart';
import 'pages/forgot_password_page.dart';
import 'doctor pages/patient_analytics_page.dart'; // Import the Patient Analytics Page
import 'pages/chat_page.dart'; // Import the Chat Page

void main() async {
  // Ensure Flutter is initialized
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase with the correct options
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Run the app
  runApp(
    ChangeNotifierProvider(
      create: (_) => ThemeProvider(),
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
      theme: _buildLightTheme(),
      darkTheme: _buildDarkTheme(),
      themeMode: themeProvider.isDarkMode ? ThemeMode.dark : ThemeMode.light,
      initialRoute: '/login',
      onGenerateRoute: (settings) {
        switch (settings.name) {
          case '/login':
            return _createRoute(const LoginPage());
          case '/register':
            return _createRoute(const RegistrationPage());
          case '/home':
            return _createRoute(const HomePage());
          case '/record':
            return _createRoute(const RecordingPage());
          case '/profile':
            return _createRoute(const ProfilePage());
          case '/history':
            return _createRoute(const HistoryPage());
          case '/DoctorConsultation':
            return _createRoute(const DoctorConsultationPage());
          case '/doctorDashboard':
            return _createRoute(const DoctorDashboardPage());
          case '/detailedPatient':
            return _createRoute(const PatientDetailsPage());
          case '/managePatients':
            return _createRoute(const ManagePatientsPage());
          case '/settings':
            return _createRoute(const SettingsPage());
          case '/forgetpass':
            return _createRoute(ForgotPasswordPage());
          case '/patientAnalytics':
            return _createRoute(PatientAnalyticsPage());
          case '/chat':
            return _createRoute(const ChatPage(recipientName: 'Dr. Smith'));
          default:
            return null;
        }
      },
    );
  }

  // Custom page transition
  PageRouteBuilder _createRoute(Widget page) {
    return PageRouteBuilder(
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        const begin = Offset(1.0, 0.0);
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

  // Light Theme
  ThemeData _buildLightTheme() {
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
        titleTextStyle: GoogleFonts.poppins(
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
      ),
      textTheme: GoogleFonts.poppinsTextTheme(
        const TextTheme(
          bodyLarge: TextStyle(color: Color(0xFF495057)), // Charcoal Gray
          bodyMedium: TextStyle(color: Color(0xFF495057)), // Charcoal Gray
          titleLarge: TextStyle(color: Color(0xFF495057)), // Charcoal Gray
          titleMedium: TextStyle(color: Color(0xFF495057)), // Charcoal Gray
        ),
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

  // Dark Theme
  ThemeData _buildDarkTheme() {
    return ThemeData(
      brightness: Brightness.dark,
      primaryColor: const Color(0xFFD64040), // Deep Heart Red
      colorScheme: const ColorScheme.dark(
        primary: Color(0xFFD64040), // Deep Heart Red
        secondary: Color(0xFF0056B3), // Midnight Blue
        surface: Color(0xFF121212), // Dark Charcoal
        background: Color.fromARGB(255, 18, 18, 18), // Dark Charcoal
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
        titleTextStyle: GoogleFonts.poppins(
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
      ),
      textTheme: GoogleFonts.poppinsTextTheme(
        const TextTheme(
          bodyLarge: TextStyle(color: Color(0xFFB0B0B0)), // Soft Gray
          bodyMedium: TextStyle(color: Color(0xFFB0B0B0)), // Soft Gray
          titleLarge: TextStyle(color: Color(0xFFB0B0B0)), // Soft Gray
          titleMedium: TextStyle(color: Color(0xFFB0B0B0)), // Soft Gray
        ),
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