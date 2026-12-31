import 'package:flutter/material.dart';
import 'app_background.dart';
import 'ui_helpers.dart';
import 'selection_menu.dart';
import 'supabase_service.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  double opacity = 0;
  final emailCtrl = TextEditingController();
  final passCtrl = TextEditingController();
  final passFocus = FocusNode();
  bool loading = false;
  String? error;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 250),
        () => setState(() => opacity = 1));
  }

  @override
  void dispose() {
    emailCtrl.dispose();
    passCtrl.dispose();
    passFocus.dispose();
    super.dispose();
  }

  // ✅ تحقق محلي قبل ما نتكلم مع السيرفر
  String? _validate() {
    final email = emailCtrl.text.trim();
    final pass = passCtrl.text.trim();
    if (email.isEmpty) return 'من فضلك أدخل الإيميل';
    if (!email.contains('@')) return 'الإيميل غير صحيح';
    if (pass.isEmpty) return 'من فضلك أدخل كلمة المرور';
    return null;
  }

  Future<void> _login() async {
    if (loading) return; // ✅ يمنع الضغط المتكرر أثناء التحميل

    final validationError = _validate();
    if (validationError != null) {
      setState(() => error = validationError);
      return;
    }

    setState(() { loading = true; error = null; });
    final err = await SupabaseService.signIn(
        emailCtrl.text.trim(), passCtrl.text.trim());
    if (err != null) {
      setState(() { error = err; loading = false; });
      return;
    }

    // ✅ لو تحميل الصلاحية فشل (مثلاً نت اتقطع لحظة تسجيل الدخول)، بيرجع
    // false ودلوقتي بيتم افتراض "متطوع" مؤقتًا. بدل ما نسيب المستخدم في
    // صلاحيات ناقصة من غير تفسير، بننبهه بلطف إنه يرجع يسجل دخول تاني
    // لو حس إن في صفحات ناقصاله.
    final roleLoaded = await SupabaseService.loadRole();
    if (!mounted) return;
    if (!roleLoaded) {
      showErrorSnack(context,
          'تم تسجيل الدخول، لكن تعذر تحميل صلاحياتك بالكامل. لو حسيت إن في صفحات ناقصة، جرب تسجّل خروج ودخول تاني.');
    }
    Navigator.pushReplacement(context,
        MaterialPageRoute(builder: (_) => const SelectionMenu()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          iconTheme: const IconThemeData(color: Colors.white)),
      body: AppBackground(
        child: SafeArea(
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 900),
            opacity: opacity,
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 25),
                child: Column(
                  children: [
                    const SizedBox(height: 10),
                    const Text("Welcome Back",
                        style: TextStyle(color: Colors.white, fontSize: 30,
                            fontWeight: FontWeight.w800)),
                    const SizedBox(height: 35),
                    buildGlassCard(
                      child: Column(
                        children: [
                          buildModernTextField(
                            "Email Address",
                            Icons.email_outlined,
                            controller: emailCtrl,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.email],
                            onSubmitted: (_) => passFocus.requestFocus(),
                          ),
                          const SizedBox(height: 18),
                          Focus(
                            focusNode: passFocus,
                            child: PasswordField(
                              hint: "Password",
                              controller: passCtrl,
                              textInputAction: TextInputAction.done,
                              autofillHints: const [AutofillHints.password],
                              onSubmitted: (_) => _login(),
                            ),
                          ),
                          if (error != null) ...[
                            const SizedBox(height: 10),
                            Text(error!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Colors.red)),
                          ],
                          const SizedBox(height: 28),
                          // ✅ ارتفاع الزرار ثابت دايمًا، الـ spinner جواه مش بدل منه
                          buildActionButton("LOGIN", _login, loading: loading),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
