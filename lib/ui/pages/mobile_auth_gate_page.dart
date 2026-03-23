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
        backgroundColor: Color(0xFF202020),
        body: Center(child: CircularProgressIndicator()),
      ),
    );
  }

  Widget _buildLoginView(BuildContext context, {String? errorText}) {
    final controller = ref.read(authProvider.notifier);
    final modeLabel = _registerMode ? 'Kayit' : 'Giris';

    return Scaffold(
      backgroundColor: const Color(0xFF202020),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              decoration: const BoxDecoration(
                color: Color(0xFF1A1A1A),
                border: Border(
                  bottom: BorderSide(color: Color(0xFF353535)),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Row(
                    children: <Widget>[
                      Expanded(child: _AuthBrand()),
                      _HeaderChip(label: 'Profil', value: 'Yerel'),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1F1F1F),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFF343434)),
                    ),
                    child: Row(
                      children: <Widget>[
                        const Icon(
                          Icons.login_rounded,
                          color: Color(0xFF3FC9BC),
                          size: 16,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Auth workspace • $modeLabel',
                            style: const TextStyle(
                              color: Color(0xFFE8E8E8),
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                              height: 1.0,
                            ),
                          ),
                        ),
                        _HeaderChip(
                          label: 'Hatirla',
                          value: _rememberMe ? 'Acik' : 'Kapali',
                          accent: _rememberMe,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 20,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: Column(
                      children: <Widget>[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFF252525),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFF363636)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: <Widget>[
                                  _HeaderChip(
                                    label: 'Workspace',
                                    value: 'Hazir',
                                  ),
                                  const _HeaderChip(
                                    label: 'Akis',
                                    value: 'Yerel + Google',
                                  ),
                                  _HeaderChip(
                                    label: 'Mod',
                                    value: modeLabel,
                                    accent: true,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _registerMode
                                    ? 'Profilunu olustur ve masaya gec.'
                                    : 'Giris yap ve ayni masaustu duzeninde devam et.',
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineSmall
                                    ?.copyWith(
                                      color: const Color(0xFFE8E8E8),
                                      fontWeight: FontWeight.w800,
                                      fontSize: 24,
                                      height: 0.96,
                                    ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                'Dashboard, oyunlar, analiz arsivi ve antrenor katmani profil bazli calisir. Mobilde de ayni workspace mantigi korunur.',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(
                                      color: const Color(0xFF98A2B3),
                                      fontSize: 12,
                                      height: 1.28,
                                    ),
                              ),
                              const SizedBox(height: 8),
                              const _AuthNoteCard(
                                title: 'Workspace omurgasi',
                                body:
                                    'Giris sonrasi masa, analiz ve arsiv ayni profil baglami uzerinden acilir.',
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFF292929),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFF363636)),
                            boxShadow: const <BoxShadow>[
                              BoxShadow(
                                color: Color(0x10000000),
                                blurRadius: 10,
                                offset: Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                _registerMode
                                    ? 'Yeni profil olustur'
                                    : 'Profil girisi',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleLarge
                                    ?.copyWith(
                                      color: const Color(0xFFE8E8E8),
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                'Kimlik bilgileri kaydedildikten sonra masa, analiz ve arsiv ekranlari bu profile baglanir.',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                      color: const Color(0xFF98A2B3),
                                      height: 1.4,
                                    ),
                              ),
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: <Widget>[
                                  _HeaderChip(
                                    label: 'Yontem',
                                    value: modeLabel,
                                  ),
                                  const _HeaderChip(
                                    label: 'Google',
                                    value: 'Hazir',
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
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
                                activeThumbColor: const Color(0xFF3FC9BC),
                                activeTrackColor: const Color(0xFF3FC9BC)
                                    .withValues(alpha: 0.4),
                                title: const Text(
                                  'Beni hatirla',
                                  style: TextStyle(color: Color(0xFFD0D5DD)),
                                ),
                                onChanged: (value) =>
                                    setState(() => _rememberMe = value),
                              ),
                              if (errorText != null) ...<Widget>[
                                const SizedBox(height: 10),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF3A2323),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: const Color(0xFF7A2E2E),
                                    ),
                                  ),
                                  child: Text(
                                    errorText,
                                    style: const TextStyle(
                                      color: Color(0xFFF4B4B4),
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 14),
                              SizedBox(
                                width: double.infinity,
                                child: FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: const Color(0xFF3FC9BC),
                                    foregroundColor: const Color(0xFF0E1F1D),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  onPressed: () async {
                                    if (_registerMode) {
                                      await controller.registerLocal(
                                        username: _usernameController.text,
                                        password: _passwordController.text,
                                        displayName:
                                            _displayNameController.text,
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
                                        : 'Giris yap',
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              SizedBox(
                                width: double.infinity,
                                child: OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: const Color(0xFFE8E8E8),
                                    backgroundColor: const Color(0xFF242424),
                                    side: const BorderSide(
                                      color: Color(0xFF3A3A3A),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  onPressed: () async {
                                    await controller.loginWithGoogle(
                                      rememberMe: _rememberMe,
                                    );
                                    await ref
                                        .read(
                                          deviceSyncControllerProvider.notifier,
                                        )
                                        .syncAfterGoogleLogin();
                                  },
                                  child: const Text('Google hesabi ile giris'),
                                ),
                              ),
                              const SizedBox(height: 10),
                              const _AuthNoteCard(
                                title: 'Google akisi',
                                body:
                                    'Native Google girisi cihaz uzerinde hesap seciciyi acarak ayni workspace profilini doldurur.',
                              ),
                              const SizedBox(height: 8),
                              TextButton(
                                onPressed: () => setState(
                                  () => _registerMode = !_registerMode,
                                ),
                                style: TextButton.styleFrom(
                                  foregroundColor: const Color(0xFF98A2B3),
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
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                      color: const Color(0xFF98A2B3),
                                      height: 1.4,
                                    ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFF252525),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFF363636)),
                          ),
                          child: const Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'Workspace notlari',
                                style: TextStyle(
                                  color: Color(0xFFE8E8E8),
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              SizedBox(height: 8),
                              Text(
                                'Mobil uygulama giristen sonra masaustu dashboard ile ayni bilgi mimarisiyle ilerler.',
                                style: TextStyle(
                                  color: Color(0xFF98A2B3),
                                  height: 1.45,
                                ),
                              ),
                              SizedBox(height: 6),
                              Text(
                                'PGN importu, analiz workspace ve gelisim panelleri ayni profil uzerinden acilir.',
                                style: TextStyle(
                                  color: Color(0xFF98A2B3),
                                  height: 1.45,
                                ),
                              ),
                              SizedBox(height: 10),
                              _AuthNoteCard(
                                title: 'Senkron mantigi',
                                body:
                                    'Yerel veya Google ile acilan profil ayni mobil shell ve ayni dashboard bilgi mimarisine baglanir.',
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AuthBrand extends StatelessWidget {
  const _AuthBrand();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: const Color(0xFF223836),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF31514D)),
          ),
          child: const Icon(
            Icons.sports_esports_rounded,
            color: Color(0xFF55D6CA),
            size: 18,
          ),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: const <Widget>[
            Text(
              'ChessCoach',
              style: TextStyle(
                color: Color(0xFFE8E8E8),
                fontWeight: FontWeight.w700,
                fontSize: 16,
              ),
            ),
            Text(
              'Desktop Training Workspace',
              style: TextStyle(
                color: Color(0xFF98A2B3),
                fontSize: 12,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _HeaderChip extends StatelessWidget {
  const _HeaderChip({
    required this.label,
    required this.value,
    this.accent = false,
  });

  final String label;
  final String value;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: accent ? const Color(0xFF213836) : const Color(0xFF353535),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: accent ? const Color(0xFF3FC9BC) : const Color(0xFF474747),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF98A2B3),
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              color: accent ? const Color(0xFFB7F0EA) : const Color(0xFFE8E8E8),
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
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
    return TextField(
      controller: controller,
      obscureText: obscureText,
      style: const TextStyle(color: Color(0xFFE8E8E8)),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Color(0xFF98A2B3)),
        filled: true,
        fillColor: const Color(0xFF242424),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFF3A3A3A)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFF3FC9BC)),
        ),
      ),
    );
  }
}

class _AuthNoteCard extends StatelessWidget {
  const _AuthNoteCard({
    required this.title,
    required this.body,
  });

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFF353535),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF434343)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: const TextStyle(
              color: Color(0xFFE8E8E8),
              fontWeight: FontWeight.w700,
              fontSize: 12,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            body,
            style: const TextStyle(
              color: Color(0xFFD0D5DD),
              fontSize: 11,
              height: 1.28,
            ),
          ),
        ],
      ),
    );
  }
}
