import 'package:flutter/material.dart';

import '../core/app_controller.dart';
import '../main.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.controller});
  final AppController controller;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _login = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;
  bool _showPassword = false;
  String? _error;

  @override
  void dispose() {
    _login.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await widget.controller.signIn(_login.text, _password.text);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 36, 24, 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    width: 68,
                    height: 68,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: ink, borderRadius: BorderRadius.circular(21)),
                    child: const Icon(Icons.account_balance_wallet_rounded, color: Colors.white, size: 31),
                  ),
                  const SizedBox(height: 26),
                  const Text('UNDIRUV PRO', style: TextStyle(fontSize: 27, fontWeight: FontWeight.w900, letterSpacing: -0.8)),
                  const SizedBox(height: 7),
                  const Text('Yig‘uvchilar uchun mobil ilova', style: TextStyle(color: muted, fontSize: 14)),
                  const SizedBox(height: 34),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text('Tizimga kirish', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 7),
                          const Text('Administrator bergan login va parolni kiriting.', style: TextStyle(color: muted, fontSize: 12)),
                          const SizedBox(height: 23),
                          const Text('Login', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _login,
                            textInputAction: TextInputAction.next,
                            autocorrect: false,
                            decoration: const InputDecoration(
                              hintText: 'Masalan: qodirjonov',
                              prefixIcon: Icon(Icons.person_outline_rounded),
                            ),
                          ),
                          const SizedBox(height: 17),
                          const Text('Parol', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _password,
                            obscureText: !_showPassword,
                            onSubmitted: (_) => _submit(),
                            decoration: InputDecoration(
                              hintText: 'Parolingiz',
                              prefixIcon: const Icon(Icons.lock_outline_rounded),
                              suffixIcon: IconButton(
                                onPressed: () => setState(() => _showPassword = !_showPassword),
                                icon: Icon(_showPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                              ),
                            ),
                          ),
                          if (_error != null) ...[
                            const SizedBox(height: 14),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFF1F0),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: const Color(0xFFFBC7C3)),
                              ),
                              child: Text(_error!, style: const TextStyle(color: Color(0xFFB42318), fontSize: 12)),
                            ),
                          ],
                          const SizedBox(height: 22),
                          FilledButton(
                            onPressed: _loading ? null : _submit,
                            child: _loading
                                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                : const Text('Kirish'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 19),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(widget.controller.online ? Icons.cloud_done_outlined : Icons.cloud_off_outlined, size: 16, color: muted),
                      const SizedBox(width: 7),
                      Text(
                        widget.controller.online ? 'Internet aloqasi mavjud' : 'Offline rejim · oldin kirilgan qurilma',
                        style: const TextStyle(fontSize: 11, color: muted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 13),
                  const Text(
                    'Xavfsizlik: birinchi kirish internet orqali amalga oshiriladi. Offline foydalanish avval shu qurilmada tasdiqlangan xodim sessiyasi uchun cheklangan muddat ishlaydi.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 10, color: muted, height: 1.45),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
