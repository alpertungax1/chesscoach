import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:chesscoach/application/providers.dart';
import 'package:chesscoach/ui/pages/desktop_shell_page.dart';
import 'package:chesscoach/util/user_facing_error.dart';

class AuthGatePage extends ConsumerStatefulWidget {
  const AuthGatePage({super.key});

  @override
  ConsumerState<AuthGatePage> createState() => _AuthGatePageState();
}

class _AuthGatePageState extends ConsumerState<AuthGatePage> {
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
          return const DesktopShellPage();
        }
        return _buildLoginView(context);
      },
      error: (error, _) =>
          _buildLoginView(context, errorText: describeAuthError(error)),
      loading: () => const ScaffoldPage(
        content: Center(child: ProgressRing()),
      ),
    );
  }

  Widget _buildLoginView(BuildContext context, {String? errorText}) {
    final controller = ref.read(authProvider.notifier);
    return NavigationView(
      content: ScaffoldPage(
        content: Center(
          child: Container(
            width: 460,
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: const Color(0xFF2A2A2A),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFF3A3A3A)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Profil girisi',
                  style: FluentTheme.of(context).typography.titleLarge,
                ),
                const SizedBox(height: 6),
                Text(
                  'Dashboard, oyunlar ve analizler artik profile bagli calisacak.',
                  style: FluentTheme.of(context).typography.caption,
                ),
                const SizedBox(height: 18),
                if (_registerMode) ...[
                  TextBox(
                    controller: _displayNameController,
                    placeholder: 'Gorunen isim',
                  ),
                  const SizedBox(height: 10),
                ],
                TextBox(
                  controller: _usernameController,
                  placeholder: 'Kullanici adi',
                ),
                const SizedBox(height: 10),
                TextBox(
                  controller: _passwordController,
                  placeholder: 'Sifre',
                  obscureText: true,
                ),
                const SizedBox(height: 10),
                ToggleSwitch(
                  checked: _rememberMe,
                  onChanged: (value) => setState(() => _rememberMe = value),
                  content: const Text('Beni hatirla'),
                ),
                if (errorText != null) ...[
                  const SizedBox(height: 12),
                  InfoBar(
                    title: Text(errorText),
                    severity: InfoBarSeverity.error,
                  ),
                ],
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () async {
                    if (_registerMode) {
                      await controller.registerLocal(
                        username: _usernameController.text,
                        password: _passwordController.text,
                        displayName: _displayNameController.text,
                        rememberMe: _rememberMe,
                      );
                    } else {
                      await controller.loginLocal(
                        username: _usernameController.text,
                        password: _passwordController.text,
                        rememberMe: _rememberMe,
                      );
                    }
                  },
                  child: Text(_registerMode ? 'Profil olustur' : 'Giris yap'),
                ),
                const SizedBox(height: 10),
                Button(
                  onPressed: () =>
                      setState(() => _registerMode = !_registerMode),
                  child: Text(
                    _registerMode
                        ? 'Mevcut profile don'
                        : 'Yeni profil olustur',
                  ),
                ),
                const SizedBox(height: 10),
                Button(
                  onPressed: () async {
                    await controller.loginWithGoogle(rememberMe: _rememberMe);
                  },
                  child: const Text('Google hesabi ile giris'),
                ),
                const SizedBox(height: 10),
                Text(
                  'Google girisi icin proje kokundeki google_oauth_client.json dosyasi kullanilir.',
                  style: FluentTheme.of(context).typography.caption,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
