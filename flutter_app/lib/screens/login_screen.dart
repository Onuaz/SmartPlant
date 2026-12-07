import 'package:flutter/material.dart';
import '../services/api_service.dart';

class LoginScreen extends StatefulWidget {
  final Future<void> Function(String username, String password) onLogin;
  const LoginScreen({super.key, required this.onLogin});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final user = TextEditingController(text: 'admin');
  final pass = TextEditingController();
  bool busy = false;

  @override
  void dispose() {
    user.dispose();
    pass.dispose();
    super.dispose();
  }

  Future<void> signIn() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await widget.onLogin(user.text, pass.text);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$error'.replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const CircleAvatar(radius: 46, child: Icon(Icons.spa_rounded, size: 48)),
                const Padding(
                  padding: EdgeInsets.only(top: 16, bottom: 5),
                  child: Text('SmartPlant',
                      style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800)),
                ),
                const Text('IoT Plant Watering System'),
                const SizedBox(height: 9),
                Text('Raspberry Pi: ${ApiService.baseUrl}',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 28),
                TextField(
                  controller: user,
                  enabled: !busy,
                  decoration: const InputDecoration(
                    labelText: 'Username', border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: pass,
                  enabled: !busy,
                  obscureText: true,
                  onSubmitted: (_) => signIn(),
                  decoration: const InputDecoration(
                    labelText: 'Raspberry Pi dashboard password',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: busy ? null : signIn,
                    child: busy
                        ? const SizedBox(
                            width: 20, height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Log in'),
                  ),
                ),
                const SizedBox(height: 8),
                const Text('Use admin and the same password as the Pi web dashboard.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12)),
              ]),
            ),
          ),
        ),
      );
}
