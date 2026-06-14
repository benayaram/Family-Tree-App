import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'providers/auth_provider.dart';
import 'providers/family_provider.dart';
import 'providers/chat_provider.dart';
import 'screens/login_screen.dart';
import 'screens/tree_view_screen.dart';
import 'services/notification_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => FamilyProvider()),
        ChangeNotifierProvider(create: (_) => ChatProvider()),
      ],
      child: const FamilyTreeApp(),
    ),
  );
}

class FamilyTreeApp extends StatelessWidget {
  const FamilyTreeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Family Tree & Memory Hub',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.dark,
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF0A0E1A), // Cosmic Dark
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF10B981), // Emerald Green Accent
          secondary: Color(0xFFF59E0B), // Gold/Amber Accent
          surface: Color(0xFF151F32), // Deep Slate Navy
          error: Color(0xFFEF4444),
        ),
        fontFamily: 'Outfit', // Premium font style setup
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF151F32), // Deep Slate Navy AppBar
          elevation: 0,
          centerTitle: false,
        ),
      ),
      home: const AuthWrapper(),
    );
  }
}

class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  bool _checked = false;
  bool _notificationsInitialized = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<AuthProvider>(context, listen: false).checkAuth().then((_) {
        setState(() => _checked = true);
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_checked) {
      return const Scaffold(
        backgroundColor: Color(0xFF0A0E1A),
        body: Center(
          child: CircularProgressIndicator(color: Color(0xFF10B981)),
        ),
      );
    }

    final authProvider = Provider.of<AuthProvider>(context);
    if (authProvider.isAuthenticated) {
      if (!_notificationsInitialized) {
        _notificationsInitialized = true;
        NotificationService.initialize();
      }
      return const TreeViewScreen();
    } else {
      _notificationsInitialized = false;
      return const LoginScreen();
    }
  }
}
