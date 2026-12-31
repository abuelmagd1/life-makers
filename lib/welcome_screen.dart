import 'package:flutter/material.dart';
import 'colors.dart';
import 'app_background.dart';
import 'sign_in_screen.dart';

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  double opacity = 0;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 300),
        () => setState(() => opacity = 1));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 900),
            opacity: opacity,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Spacer(flex: 2),
                    Hero(
                      tag: 'logo',
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                              color: Colors.white.withValues(alpha: 0.2),
                              width: 1.5),
                          boxShadow: [
                            BoxShadow(
                                color: Colors.blueAccent.withValues(alpha: 0.25),
                                blurRadius: 40,
                                spreadRadius: 2)
                          ],
                        ),
                        child: ClipOval(
                          child: Image.asset(
                            "assets/images/logo.jpeg",
                            height: 150, width: 150, fit: BoxFit.cover,
                            errorBuilder: (c, e, s) => Container(
                              width: 150, height: 150,
                              color: accentBlue.withValues(alpha: 0.2),
                              child: const Icon(Icons.volunteer_activism,
                                  size: 70, color: Colors.white),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 25),
                    const Text("صناع حياة المحمودية",
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 28,
                            fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    const Text("welcome to your second home",
                        style: TextStyle(color: Colors.white70, fontSize: 14)),
                    const Spacer(flex: 2),
                    _buildBtn("SIGN IN", () => Navigator.push(context,
                        MaterialPageRoute(builder: (_) => const SignInScreen()))),
                    const SizedBox(height: 40), // ✅ شيلنا الـ TextButton
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBtn(String text, VoidCallback onTap) {
    return Container(
      width: double.infinity, height: 55,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(15),
        gradient: const LinearGradient(
            colors: [Color(0xFF4C6FFF), Color(0xFF6A5CFF)]),
        boxShadow: [BoxShadow(
            color: Colors.blueAccent.withValues(alpha: 0.25),
            blurRadius: 25, offset: const Offset(0, 10))],
      ),
      child: ElevatedButton(
        onPressed: onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        ),
        child: Text(text,
            style: const TextStyle(
                color: Colors.white, fontSize: 15,
                fontWeight: FontWeight.bold, letterSpacing: 1)),
      ),
    );
  }
}
