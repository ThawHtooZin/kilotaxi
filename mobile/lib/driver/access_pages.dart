import 'dart:typed_data';
import 'package:flutter/widgets.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import '../design/kilo_ui.dart';
import '../design/language_button.dart';
import '../design/navigation.dart';
import '../meter/meter_controller.dart';
import 'meter_page.dart';

class RolePage extends StatefulWidget {
  final MeterController controller;
  const RolePage({super.key, required this.controller});
  @override
  State<RolePage> createState() => _RolePageState();
}

class _RolePageState extends State<RolePage> {
  bool checking = false;
  Future<void> driver() async {
    if (checking) return;
    setState(() => checking = true);
    final session = await widget.controller.hasSession();
    if (!mounted) return;
    setState(() => checking = false);
    Navigator.of(context).push(
      kiloRoute(
        session
            ? MeterPage(controller: widget.controller)
            : LoginPage(controller: widget.controller),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => KPage(
    child: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
          child: Align(
            alignment: Alignment.centerRight,
            child: LanguageButton(controller: widget.controller),
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth >= 720) {
                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1100),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(32),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const KBrand(),
                                const SizedBox(height: 24),
                                Container(
                                  height: 220,
                                  clipBehavior: Clip.antiAlias,
                                  decoration: BoxDecoration(
                                    color: KiloColors.surface,
                                    borderRadius: BorderRadius.circular(24),
                                    border: Border.all(color: KiloColors.line),
                                  ),
                                  child: const KRouteArtwork(),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 32),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const KText(
                                  'Choose your role',
                                  size: 34,
                                  weight: FontWeight.w800,
                                ),
                                const SizedBox(height: 8),
                                const KText(
                                  'Select how you want to use Kilo Taxi.',
                                  color: KiloColors.muted,
                                  size: 16,
                                ),
                                const SizedBox(height: 24),
                                _RoleCard(
                                  icon: KSymbol.driver,
                                  title: 'Driver',
                                  subtitle: 'Sign in to use the taxi meter',
                                  onTap: checking ? null : driver,
                                  highlighted: true,
                                ),
                                const SizedBox(height: 12),
                                _RoleCard(
                                  icon: KSymbol.phone,
                                  title: 'Customer',
                                  subtitle: 'View the taxi hotline',
                                  onTap: () => Navigator.of(context).push(
                                    kiloRoute(
                                      CustomerPage(
                                        controller: widget.controller,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }
              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 500),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const KBrand(),
                        const SizedBox(height: 30),
                        Container(
                          height: 142,
                          width: double.infinity,
                          clipBehavior: Clip.antiAlias,
                          decoration: BoxDecoration(
                            color: KiloColors.surface,
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(color: KiloColors.line),
                          ),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              const KRouteArtwork(),
                              const Positioned(
                                left: 16,
                                top: 14,
                                child: KText(
                                  'TAXI METER',
                                  size: 11,
                                  color: KiloColors.muted,
                                  weight: FontWeight.w700,
                                  spacing: 1.8,
                                ),
                              ),
                              Positioned(
                                right: 18,
                                bottom: 14,
                                child: Container(
                                  width: 48,
                                  height: 48,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: KiloColors.amber,
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: const KIcon(
                                    KSymbol.taxi,
                                    size: 28,
                                    color: KiloColors.ink,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 30),
                        const KText(
                          'Choose your role',
                          size: 34,
                          weight: FontWeight.w800,
                          spacing: -.9,
                        ),
                        const SizedBox(height: 8),
                        const KText(
                          'Select how you want to use Kilo Taxi.',
                          color: KiloColors.muted,
                          size: 16,
                        ),
                        const SizedBox(height: 23),
                        _RoleCard(
                          icon: KSymbol.driver,
                          title: 'Driver',
                          subtitle: 'Sign in to use the taxi meter',
                          onTap: checking ? null : driver,
                          highlighted: true,
                        ),
                        const SizedBox(height: 12),
                        _RoleCard(
                          icon: KSymbol.phone,
                          title: 'Customer',
                          subtitle: 'View the taxi hotline',
                          onTap: () => Navigator.of(context).push(
                            kiloRoute(
                              CustomerPage(controller: widget.controller),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    ),
  );
}

class _RoleCard extends StatelessWidget {
  final KSymbol icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final bool highlighted;
  const _RoleCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.highlighted = false,
  });
  @override
  Widget build(BuildContext context) => KTap(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: KiloColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: highlighted
              ? KiloColors.amber.withValues(alpha: .65)
              : KiloColors.line,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: highlighted ? KiloColors.amber : KiloColors.raised,
              borderRadius: BorderRadius.circular(15),
            ),
            child: KIcon(
              icon,
              color: highlighted ? KiloColors.ink : KiloColors.text,
              size: 25,
            ),
          ),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                KText(title, size: 21, weight: FontWeight.w700),
                const SizedBox(height: 3),
                KText(subtitle, size: 13, color: KiloColors.muted),
              ],
            ),
          ),
          const KIcon(KSymbol.arrow, size: 21, color: KiloColors.muted),
        ],
      ),
    ),
  );
}

class CustomerPage extends StatelessWidget {
  final MeterController controller;
  const CustomerPage({super.key, required this.controller});
  Future<void> dial(String phone) async {
    await launchUrl(
      Uri(scheme: 'tel', path: phone),
      mode: LaunchMode.externalApplication,
    );
  }

  @override
  Widget build(BuildContext context) => KPage(
    color: const Color(0xffffffff),
    child: AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final phone = (controller.settings['hotline'] as String? ?? '').trim();
        return Stack(
          children: [
            Center(
              child: phone.isEmpty
                  ? KTap(
                      onTap: () => controller.refreshFleet(),
                      child: const KText(
                        'Phone number unavailable',
                        color: Color(0xff53616b),
                        size: 17,
                      ),
                    )
                  : KTap(
                      label: 'Call $phone',
                      onTap: () => dial(phone),
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: KText(
                          phone,
                          size: 30,
                          color: KiloColors.ink,
                          weight: FontWeight.w700,
                          numeric: true,
                        ),
                      ),
                    ),
            ),
            Positioned(
              left: 16,
              top: 12,
              child: KTap(
                label: 'Back',
                onTap: () => Navigator.of(context).pop(),
                child: const Padding(
                  padding: EdgeInsets.all(12),
                  child: KIcon(KSymbol.back, color: KiloColors.ink),
                ),
              ),
            ),
            Positioned(
              right: 16,
              top: 12,
              child: LanguageButton(controller: controller),
            ),
          ],
        );
      },
    ),
  );
}

class LoginPage extends StatefulWidget {
  final MeterController controller;
  const LoginPage({super.key, required this.controller});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final phone = TextEditingController();
  final password = TextEditingController();
  bool showPassword = false;
  bool busy = false;
  String error = '';
  String notice = '';

  @override
  void dispose() {
    phone.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy) return;
    if (phone.text.trim().isEmpty || password.text.isEmpty) {
      setState(() => error = 'Enter your phone number and password.');
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      busy = true;
      error = '';
    });
    try {
      await widget.controller.signIn(phone.text.trim(), password.text);
      if (!mounted) return;
      Navigator.of(
        context,
      ).pushReplacement(kiloRoute(MeterPage(controller: widget.controller)));
    } catch (failure) {
      if (mounted) setState(() => error = friendlyError(failure));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => KPage(
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        24,
        16,
        24,
        28 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  KRoundButton(
                    KSymbol.back,
                    'Back',
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  LanguageButton(controller: widget.controller),
                ],
              ),
              const SizedBox(height: 32),
              const KBrand(compact: true),
              const SizedBox(height: 25),
              const KText(
                'Driver sign in',
                size: 34,
                weight: FontWeight.w800,
                spacing: -.8,
              ),
              const SizedBox(height: 8),
              const KText(
                'Use the phone number and password provided by your admin.',
                size: 16,
                color: KiloColors.muted,
              ),
              const SizedBox(height: 28),
              KField(
                label: 'Phone number',
                hint: '09…',
                controller: phone,
                icon: KSymbol.phone,
                keyboard: TextInputType.phone,
              ),
              const SizedBox(height: 18),
              KField(
                label: 'Password',
                hint: 'Enter password',
                controller: password,
                icon: KSymbol.lock,
                obscure: !showPassword,
                action: () => setState(() => showPassword = !showPassword),
                onSubmitted: submit,
              ),
              if (error.isNotEmpty) ...[
                const SizedBox(height: 15),
                KText(error, color: KiloColors.red, size: 14),
              ],
              const SizedBox(height: 24),
              KButton(
                busy ? 'Please wait…' : 'Sign in',
                onTap: busy ? null : submit,
                icon: KSymbol.arrow,
              ),
              const SizedBox(height: 12),
              KButton(
                'Register as a driver',
                color: KiloColors.surface,
                foreground: KiloColors.text,
                onTap: busy
                    ? null
                    : () async {
                        final registered = await Navigator.of(context)
                            .push<bool>(
                              PageRouteBuilder<bool>(
                                pageBuilder:
                                    (_, animation, secondaryAnimation) =>
                                        DriverRegistrationPage(
                                          controller: widget.controller,
                                        ),
                              ),
                            );
                        if (registered == true && mounted) {
                          setState(() {
                            error = '';
                            notice =
                                'Registration submitted. Awaiting admin approval.';
                          });
                        }
                      },
              ),
              if (notice.isNotEmpty) ...[
                const SizedBox(height: 12),
                KText(notice, color: KiloColors.green, size: 14),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}

class DriverRegistrationPage extends StatefulWidget {
  final MeterController controller;
  const DriverRegistrationPage({super.key, required this.controller});
  @override
  State<DriverRegistrationPage> createState() => _DriverRegistrationPageState();
}

class _DriverRegistrationPageState extends State<DriverRegistrationPage> {
  final name = TextEditingController();
  final phone = TextEditingController();
  final vehicle = TextEditingController();
  final plate = TextEditingController();
  final password = TextEditingController();
  final confirmation = TextEditingController();
  Uint8List? photo;
  String photoName = '';
  bool busy = false;
  bool visible = false;
  String error = '';

  Future<void> choosePhoto() async {
    try {
      final image = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
      );
      if (image == null) return;
      final bytes = await image.readAsBytes();
      if (!mounted) return;
      if (bytes.length > 5 * 1024 * 1024) {
        setState(() => error = 'Profile photo must be under 5 MB.');
        return;
      }
      setState(() {
        photo = bytes;
        photoName = image.name;
        error = '';
      });
    } catch (_) {
      if (mounted) setState(() => error = 'Could not open the photo library.');
    }
  }

  @override
  void dispose() {
    for (final field in [name, phone, vehicle, plate, password, confirmation]) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> submit() async {
    if (busy) return;
    if (photo == null) {
      setState(() => error = 'Add a profile photo to continue.');
      return;
    }
    if (name.text.trim().isEmpty ||
        phone.text.trim().isEmpty ||
        password.text.length < 8 ||
        password.text != confirmation.text) {
      setState(
        () => error =
            'Enter your name and phone number, and matching passwords of at least 8 characters.',
      );
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      busy = true;
      error = '';
    });
    try {
      await widget.controller.fleet.register(
        widget.controller.settings['api_url'] as String,
        name: name.text.trim(),
        phone: phone.text.trim(),
        password: password.text,
        confirmation: confirmation.text,
        photo: photo!,
        photoName: photoName,
        vehicleModel: vehicle.text.trim().isEmpty ? null : vehicle.text.trim(),
        registration: plate.text.trim().isEmpty ? null : plate.text.trim(),
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (failure) {
      if (mounted) setState(() => error = friendlyError(failure));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => KPage(
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        24,
        16,
        24,
        28 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  KRoundButton(
                    KSymbol.back,
                    'Back',
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  LanguageButton(controller: widget.controller),
                ],
              ),
              const SizedBox(height: 24),
              const KBrand(compact: true),
              const SizedBox(height: 20),
              const KText(
                'Driver registration',
                size: 32,
                weight: FontWeight.w800,
              ),
              const SizedBox(height: 8),
              const KText(
                'Your admin will review your registration before you can sign in.',
                color: KiloColors.muted,
                size: 15,
              ),
              const SizedBox(height: 22),
              const KText('Profile photo (required)', weight: FontWeight.w700),
              const SizedBox(height: 8),
              KTap(
                onTap: busy ? null : choosePhoto,
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: KiloColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: KiloColors.line),
                  ),
                  child: Row(
                    children: [
                      ClipOval(
                        child: SizedBox.square(
                          dimension: 64,
                          child: photo == null
                              ? const ColoredBox(
                                  color: KiloColors.raised,
                                  child: Center(
                                    child: KIcon(
                                      KSymbol.driver,
                                      color: KiloColors.amber,
                                    ),
                                  ),
                                )
                              : Image.memory(photo!, fit: BoxFit.cover),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: KText(
                          photo == null
                              ? 'Choose profile photo'
                              : 'Change profile photo',
                          color: KiloColors.amber,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              KField(
                label: 'Full name',
                hint: 'Your name',
                controller: name,
                icon: KSymbol.driver,
              ),
              const SizedBox(height: 14),
              KField(
                label: 'Phone number',
                hint: '09…',
                controller: phone,
                icon: KSymbol.phone,
                keyboard: TextInputType.phone,
              ),
              const SizedBox(height: 14),
              KField(
                label: 'Vehicle model (optional)',
                hint: 'Vehicle model',
                controller: vehicle,
                icon: KSymbol.taxi,
              ),
              const SizedBox(height: 14),
              KField(
                label: 'Vehicle registration (optional)',
                hint: 'Registration number',
                controller: plate,
                icon: KSymbol.taxi,
              ),
              const SizedBox(height: 14),
              KField(
                label: 'Password',
                hint: 'At least 8 characters',
                controller: password,
                icon: KSymbol.lock,
                obscure: !visible,
                action: () => setState(() => visible = !visible),
              ),
              const SizedBox(height: 14),
              KField(
                label: 'Confirm password',
                hint: 'Enter password again',
                controller: confirmation,
                icon: KSymbol.lock,
                obscure: !visible,
                onSubmitted: submit,
              ),
              if (error.isNotEmpty) ...[
                const SizedBox(height: 12),
                KText(error, color: KiloColors.red, size: 14),
              ],
              const SizedBox(height: 20),
              KButton(
                busy ? 'Please wait…' : 'Submit registration',
                icon: KSymbol.arrow,
                onTap: busy ? null : submit,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class KField extends StatefulWidget {
  final String label;
  final String hint;
  final TextEditingController controller;
  final KSymbol icon;
  final TextInputType? keyboard;
  final bool obscure;
  final VoidCallback? action;
  final VoidCallback? onSubmitted;
  const KField({
    super.key,
    required this.label,
    required this.hint,
    required this.controller,
    required this.icon,
    this.keyboard,
    this.obscure = false,
    this.action,
    this.onSubmitted,
  });
  @override
  State<KField> createState() => _KFieldState();
}

class _KFieldState extends State<KField> {
  final focus = FocusNode();
  @override
  void initState() {
    super.initState();
    focus.addListener(changed);
    widget.controller.addListener(changed);
  }

  void changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    focus.removeListener(changed);
    widget.controller.removeListener(changed);
    focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      KText(
        widget.label,
        size: 14,
        color: KiloColors.muted,
        weight: FontWeight.w600,
      ),
      const SizedBox(height: 8),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
        decoration: BoxDecoration(
          color: KiloColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: focus.hasFocus ? KiloColors.amber : KiloColors.line,
          ),
        ),
        child: Row(
          children: [
            KIcon(widget.icon, size: 21, color: KiloColors.muted),
            const SizedBox(width: 12),
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: focus.requestFocus,
                child: Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    if (widget.controller.text.isEmpty)
                      KText(widget.hint, color: KiloColors.muted, size: 17),
                    EditableText(
                      controller: widget.controller,
                      focusNode: focus,
                      style: const TextStyle(
                        color: KiloColors.text,
                        fontSize: 17,
                      ),
                      cursorColor: KiloColors.amber,
                      backgroundCursorColor: KiloColors.muted,
                      selectionColor: KiloColors.amber.withValues(alpha: .35),
                      keyboardType: widget.keyboard,
                      obscureText: widget.obscure,
                      autocorrect: false,
                      enableSuggestions: false,
                      onSubmitted: (_) => widget.onSubmitted?.call(),
                    ),
                  ],
                ),
              ),
            ),
            if (widget.action != null)
              KTap(
                label: 'Show or hide password',
                onTap: widget.action,
                child: const Padding(
                  padding: EdgeInsets.all(6),
                  child: KIcon(KSymbol.eye, size: 21, color: KiloColors.muted),
                ),
              ),
          ],
        ),
      ),
    ],
  );
}
