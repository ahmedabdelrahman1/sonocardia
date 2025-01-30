import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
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
import 'pages/settings_page.dart';
import 'pages/forgot_password_page.dart';
import 'doctor pages/patient_analytics_page.dart';
import 'pages/chat_page.dart';
import 'package:logger/logger.dart';
import 'doctor pages/DoctorsPatients.dart';
import 'pages/update_assigned_doctor.dart';

final logger = Logger();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    logger.e('Firebase initialization failed: $e');
  }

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
      theme: AppThemes.lightTheme(),
      darkTheme: AppThemes.darkTheme(),
      themeMode: themeProvider.isDarkMode ? ThemeMode.dark : ThemeMode.light,
      home: FutureBuilder(
        future: Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        ),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.done) {
            return const LoginPage();
          }
          return const SplashScreen();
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
          '/forgetpass': (context) => ForgotPasswordPage(),
          '/patientAnalytics': (context) => PatientAnalyticsPage(),
          '/doctorsPatients': (context) => const DoctorsPatientsPage(),
          '/updateAssignedDoctor': (context) => UpdateAssignedDoctorPage(userId: settings.arguments as String),
          '/chat': (context) {
            final args = settings.arguments as Map<String, dynamic>;
            return ChatPage(
              chatId: args['chatId'],
              recipientName: args['recipientName'],
              recipientId: args['recipientId'], // Pass recipientId
            );
          },
        };

        final builder = routes[settings.name];
        if (builder != null) {
          return _createRoute(builder(context));
        }
        return null;
      },
    );
  }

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
}

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: CircularProgressIndicator(),
      ),
    );
  }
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