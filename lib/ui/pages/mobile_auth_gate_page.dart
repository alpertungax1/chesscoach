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
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Card(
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
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        'Mobil ChessCoach',
                        style: Theme.of(context)
                            .textTheme
                            .headlineMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Profilinle giris yap, oyunlarini yukle ve analiz akisini telefonda da surdur.',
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
                            style:
                                TextStyle(color: colorScheme.onErrorContainer),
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
                              _registerMode ? 'Profil olustur' : 'Giris yap'),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          onPressed: () =>
                              setState(() => _registerMode = !_registerMode),
                          child: Text(
                            _registerMode
                                ? 'Mevcut profile don'
                                : 'Yeni profil olustur',
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Mobilde su an yerel profil girisi destekleniyor. Google OAuth masaustu akisinda aktif.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
