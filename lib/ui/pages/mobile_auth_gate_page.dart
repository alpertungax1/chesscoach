import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:chesscoach/application/providers.dart';
import 'package:chesscoach/ui/pages/my_home_page.dart';

class MobileAuthGatePage extends ConsumerStatefulWidget {
  const MobileAuthGatePage({super.key});

  @override
  ConsumerState<MobileAuthGatePage> createState() => _MobileAuthGatePageState();
}

class _MobileAuthGatePageState extends ConsumerState<MobileAuthGatePage> {
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _displayNameController = TextEditingController();
  bool _registerMode = false;
  bool _rememberMe = true;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    _displayNameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);

    return authState.when(
      data: (profile) {
        if (profile != null) {
          return const MyHomePage();
        }
        return _buildLoginView(context);
      },
      error: (error, _) =>
          _buildLoginView(context, errorText: error.toString()),
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
    );
  }

  Widget _buildLoginView(BuildContext context, {String? errorText}) {
    final controller = ref.read(authProvider.notifier);
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              Color(0xFF08111A),
              Color(0xFF102235),
              Color(0xFFF5F7F4),
            ],
            stops: <double>[0, 0.42, 0.42],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(28),
                        color: const Color(0xFF0F172A),
                        boxShadow: const <BoxShadow>[
                          BoxShadow(
                            color: Color(0x33000000),
                            blurRadius: 36,
                            offset: Offset(0, 18),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: const <Widget>[
                              _Badge(label: 'Mobil analiz'),
                              _Badge(label: 'Google + yerel profil'),
                            ],
                          ),
                          const SizedBox(height: 18),
                          Text(
                            'Her oyundan sonra net kararlar ureten mobil satranc atolyen.',
                            style: Theme.of(context)
                                .textTheme
                                .headlineMedium
                                ?.copyWith(
                                  color: const Color(0xFFF9F3E7),
                                  fontWeight: FontWeight.w900,
                                  height: 1.05,
                                  letterSpacing: -1.1,
                                ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Google ile hizli giris yapin ya da yerel profilinizle devam edin. Acilis, motor ve koc akisi mobilde ayni kimlikle ilerlesin.',
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(
                                  color: const Color(0xFFD9D3C6),
                                  height: 1.5,
                                ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    Card(
                      elevation: 0,
                      color: colorScheme.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(28),
                        side: BorderSide(color: colorScheme.outlineVariant),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              _registerMode
                                  ? 'Yeni profil olustur'
                                  : 'Mobil ChessCoach girisi',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleLarge
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Masaustu dilini koruyan daha hizli bir mobil akis.',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                            const SizedBox(height: 20),
                            if (_registerMode) ...<Widget>[
                              TextField(
                                controller: _displayNameController,
                                decoration: const InputDecoration(
                                  labelText: 'Gorunen isim',
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],
                            TextField(
                              controller: _usernameController,
                              decoration: const InputDecoration(
                                labelText: 'Kullanici adi',
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _passwordController,
                              obscureText: true,
                              decoration: const InputDecoration(
                                labelText: 'Sifre',
                              ),
                            ),
                            const SizedBox(height: 12),
                            SwitchListTile.adaptive(
                              value: _rememberMe,
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Beni hatirla'),
                              onChanged: (value) =>
                                  setState(() => _rememberMe = value),
                            ),
                            if (errorText != null) ...<Widget>[
                              const SizedBox(height: 8),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: colorScheme.errorContainer,
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Text(
                                  errorText,
                                  style: TextStyle(
                                    color: colorScheme.onErrorContainer,
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 16),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton(
                                onPressed: () async {
                                  if (_registerMode) {
                                    await controller.registerLocal(
                                      username: _usernameController.text,
                                      password: _passwordController.text,
                                      displayName: _displayNameController.text,
                                      rememberMe: _rememberMe,
                                    );
                                    return;
                                  }
                                  await controller.loginLocal(
                                    username: _usernameController.text,
                                    password: _passwordController.text,
                                    rememberMe: _rememberMe,
                                  );
                                },
                                child: Text(
                                  _registerMode
                                      ? 'Profil olustur'
                                      : 'Yerel giris yap',
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed: () async {
                                  await controller.loginWithGoogle(
                                    rememberMe: _rememberMe,
                                  );
                                },
                                icon: const Icon(Icons.account_circle_outlined),
                                label: const Text('Google ile devam et'),
                              ),
                            ),
                            const SizedBox(height: 10),
                            SizedBox(
                              width: double.infinity,
                              child: TextButton(
                                onPressed: () => setState(
                                    () => _registerMode = !_registerMode),
                                child: Text(
                                  _registerMode
                                      ? 'Mevcut profile don'
                                      : 'Yeni profil olustur',
                                ),
                              ),
                            ),
                          ],
                        ),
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

class _Badge extends StatelessWidget {
  const _Badge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0x3322C55E),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0x665EEAD4)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Text(
          label,
          style: const TextStyle(
            color: Color(0xFFE6F8F4),
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
