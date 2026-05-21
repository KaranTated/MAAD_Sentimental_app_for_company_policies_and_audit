import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'providers/compliance_rules_provider.dart';
import 'services/auth_service.dart';
import 'screens/login_screen.dart';
import 'screens/admin_dashboard_screen.dart';
import 'screens/auditor_dashboard_screen.dart';
import 'screens/report_screen.dart';
import 'screens/history_screen.dart';
import 'screens/analytics_screen.dart';
import 'screens/team_management_screen.dart';
import 'screens/notifications_screen.dart';
import 'screens/firebase_setup_error.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  bool firebaseInitialized = false;
  Object? initializationError;

  try {
    // SENTINEL: Initialize Firebase Production Suite
    final app = await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    
    firebaseInitialized = true;
  } catch (e) {
    initializationError = e;
  }

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthService()),
        ChangeNotifierProvider(create: (_) => ComplianceRulesProvider()),
      ],
      child: SentinelApp(
        initializationError: initializationError,
        isInitialized: firebaseInitialized,
      ),
    ),
  );
}

class SentinelApp extends StatelessWidget {
  final Object? initializationError;
  final bool isInitialized;

  const SentinelApp({
    super.key, 
    this.initializationError, 
    this.isInitialized = false
  });

  @override
  Widget build(BuildContext context) {
    if (!isInitialized && initializationError != null) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData.dark(),
        home: FirebaseSetupErrorScreen(error: initializationError!),
      );
    }

    final baseTheme = ThemeData.dark(useMaterial3: true);
    
    return MaterialApp(
      title: 'The Sentinel',
      theme: ThemeData(
        brightness: Brightness.dark,
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF00FF9D),
          onPrimary: Colors.black,
          secondary: Color(0xFF00B8D4),
          onSecondary: Colors.white,
          surface: Color(0xFF1A1D21),
          error: Color(0xFFFF5252),
          onSurface: Colors.white,
          outline: Colors.white10,
        ),
        scaffoldBackgroundColor: const Color(0xFF0F1113),
        cardTheme: CardThemeData(
          color: const Color(0xFF1A1D21),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Colors.white10, width: 1),
          ),
        ),
        textTheme: GoogleFonts.outfitTextTheme(baseTheme.textTheme).copyWith(
          titleLarge: GoogleFonts.outfit(fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 1),
          headlineMedium: GoogleFonts.outfit(fontWeight: FontWeight.bold, color: Colors.white),
          bodyMedium: GoogleFonts.inter(color: Colors.white70, fontSize: 14),
          labelSmall: GoogleFonts.spaceMono(color: const Color(0xFF00FF9D), letterSpacing: 2),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF00FF9D),
            foregroundColor: Colors.black,
            elevation: 8,
            shadowColor: const Color(0xFF00FF9D).withOpacity(0.4),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            textStyle: GoogleFonts.outfit(fontWeight: FontWeight.w900, fontSize: 14, letterSpacing: 1.5),
          ),
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: const Color(0xFF0F1113),
          elevation: 0,
          centerTitle: true,
          titleTextStyle: GoogleFonts.outfit(
            fontSize: 16, 
            fontWeight: FontWeight.w900, 
            color: Colors.white,
            letterSpacing: 2,
          ),
        ),
        useMaterial3: true,
      ),
      initialRoute: '/',
      onGenerateRoute: (settings) {
        final auth = Provider.of<AuthService>(context, listen: false);
        final user = auth.userData;

        // Public Routes
        if (settings.name == '/') {
          return MaterialPageRoute(builder: (_) => const LoginScreen());
        }

        // Administrative Routes (Protected)
        final bool isAdminRoute = ['/analytics', '/management'].contains(settings.name);
        if (isAdminRoute) {
          if (user == null || user.role.toUpperCase() != 'ADMIN') {
            return MaterialPageRoute(
              builder: (_) => Scaffold(
                appBar: AppBar(title: const Text('ACCESS DENIED')),
                body: const Center(child: Text('SECURITY CLEARANCE LEVEL INSUFFICIENT')),
              )
            );
          }
        }

        // Standard Workspace Routes
        Widget builder;
        switch (settings.name) {
          case '/admin': builder = const AdminDashboardScreen(); break;
          case '/auditor': builder = const AuditorDashboardScreen(); break;
          case '/report': builder = const ReportScreen(); break;
          case '/history': builder = const HistoryScreen(); break;
          case '/analytics': builder = const AnalyticsScreen(); break;
          case '/management': builder = const TeamManagementScreen(); break;
          case '/notifications': builder = const NotificationsScreen(); break;
          default: builder = const LoginScreen();
        }

        return MaterialPageRoute(builder: (_) => builder, settings: settings);
      },


      debugShowCheckedModeBanner: false,
    );
  }
}
