import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:chesscoach/application/providers.dart';
import 'package:chesscoach/ui/pages/my_home_page.dart';
import 'package:chesscoach/util/user_facing_error.dart';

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
      data: (profile) => Navigator(
        pages: <Page<void>>[
          if (profile != null)
            const MaterialPage<void>(
              key: ValueKey<String>('mobile-home'),
              child: MyHomePage(),
            )
          else
            MaterialPage<void>(
              key: const ValueKey<String>('mobile-auth'),
              child: _buildLoginView(context),
            ),
        ],
        onDidRemovePage: (page) {},
      ),
      error: (error, _) => Navigator(
        pages: <Page<void>>[
          MaterialPage<void>(
            key: const ValueKey<String>('mobile-auth-error'),
            child: _buildLoginView(
              context,
              errorText: describeAuthError(error),
            ),
          ),
        ],
        onDidRemovePage: (page) {},
      ),
      loading: () => Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: const Center(child: CircularProgressIndicator()),
      ),
    );
  }

  Widget _buildLoginView(BuildContext context, {String? errorText}) {
    final controller = ref.read(authProvider.notifier);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: scheme.surface,
        elevation: 0,
        titleSpacing: 12,
        title: const _AuthBrand(),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: scheme.outlineVariant),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: scheme.shadow.withValues(alpha: 0.06),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    _registerMode ? 'Yeni profil olustur' : 'Profil girisi',
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Kimlik bilgileri kaydedildikten sonra masa, analiz ve arsiv ekranlari bu profile baglanir.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (_registerMode) ...<Widget>[
                    _ShellTextField(
                      controller: _displayNameController,
                      label: 'Gorunen isim',
                    ),
                    const SizedBox(height: 8),
                  ],
                  _ShellTextField(
                    controller: _usernameController,
                    label: 'Kullanici adi',
                  ),
                  const SizedBox(height: 8),
                  _ShellTextField(
                    controller: _passwordController,
                    label: 'Sifre',
                    obscureText: true,
                  ),
                  const SizedBox(height: 10),
                  SwitchListTile.adaptive(
                    value: _rememberMe,
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: scheme.primary,
                    activeTrackColor: scheme.primary.withValues(alpha: 0.4),
                    title: Text(
                      'Beni hatirla',
                      style: TextStyle(color: scheme.onSurface),
                    ),
                    subtitle: Text(
                      _rememberMe
                          ? 'Profil bu cihazda acilis icin hazir tutulur.'
                          : 'Her acilista giris istenir.',
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                    onChanged: (value) => setState(() => _rememberMe = value),
                  ),
                  if (errorText != null) ...<Widget>[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: scheme.errorContainer,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: scheme.error),
                      ),
                      child: Text(
                        errorText,
                        style: TextStyle(color: scheme.onErrorContainer),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: scheme.primary,
                        foregroundColor: scheme.onPrimary,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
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
                        _registerMode ? 'Profil olustur' : 'Giris yap',
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: scheme.onSurface,
                        backgroundColor: scheme.surface,
                        side: BorderSide(color: scheme.outlineVariant),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () async {
                        await controller.loginWithGoogle(
                          rememberMe: _rememberMe,
                        );
                        final cloudResult = await ref
                            .read(cloudBackupControllerProvider.notifier)
                            .restoreAfterGoogleLogin();
                        if (!context.mounted) {
                          return;
                        }
                        String message = cloudResult.message;
                        if (!cloudResult.restored && !cloudResult.backupFound) {
                          final syncMessage = await ref
                              .read(deviceSyncControllerProvider.notifier)
                              .syncAfterGoogleLogin();
                          message = syncMessage ?? cloudResult.message;
                        }
                        if (!context.mounted) {
                          return;
                        }
                        if (message.trim().isNotEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(message)),
                          );
                        }
                      },
                      child: const Text('Google hesabi ile giris'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: () => setState(
                      () => _registerMode = !_registerMode,
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: scheme.onSurfaceVariant,
                      padding: EdgeInsets.zero,
                    ),
                    child: Text(
                      _registerMode
                          ? 'Mevcut profile don'
                          : 'Yeni profil olustur',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Google girisi icin proje kokundeki google_oauth_client.json dosyasi kullanilir.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.4,
                    ),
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

class _AuthBrand extends StatelessWidget {
  const _AuthBrand();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: scheme.primaryContainer,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Icon(
            Icons.sports_esports_rounded,
            color: scheme.primary,
            size: 18,
          ),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'ChessCoach',
              style: TextStyle(
                color: scheme.onSurface,
                fontWeight: FontWeight.w700,
                fontSize: 16,
              ),
            ),
            Text(
              'Mobil Training Workspace',
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ShellTextField extends StatelessWidget {
  const _ShellTextField({
    required this.controller,
    required this.label,
    this.obscureText = false,
  });

  final TextEditingController controller;
  final String label;
  final bool obscureText;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return TextField(
      controller: controller,
      obscureText: obscureText,
      style: TextStyle(color: scheme.onSurface),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: scheme.onSurfaceVariant),
        filled: true,
        fillColor: scheme.surface,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: scheme.primary),
        ),
      ),
    );
  }
}
