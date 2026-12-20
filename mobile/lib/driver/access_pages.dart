import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:url_launcher/url_launcher.dart';
import '../data/local_store.dart';
import '../design/kilo_ui.dart';
import '../design/navigation.dart';
import '../meter/meter_controller.dart';
import '../services/fleet_service.dart';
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
    child: Center(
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
                onTap: () => Navigator.of(
                  context,
                ).push(kiloRoute(CustomerPage(controller: widget.controller))),
              ),
            ],
          ),
        ),
      ),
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
  late final TextEditingController server;
  bool showPassword = false;
  bool showServer = false;
  bool busy = false;
  bool testingServer = false;
  String error = '';
  String serverStatus = '';

  @override
  void initState() {
    super.initState();
    server = TextEditingController(
      text: widget.controller.settings['api_url'] as String? ?? '',
    );
  }

  @override
  void dispose() {
    phone.dispose();
    password.dispose();
    server.dispose();
    super.dispose();
  }

  Future<String> saveServerAddress() async {
    final address = widget.controller.fleet.normalizeBase(server.text);
    server.text = address;
    if (widget.controller.settings['api_url'] != address) {
      await widget.controller.updateSettings({'api_url': address});
    }
    return address;
  }

  Future<void> testServer() async {
    if (busy || testingServer) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      testingServer = true;
      error = '';
      serverStatus = '';
    });
    try {
      final address = await saveServerAddress();
      await widget.controller.fleet.contact(address);
      if (mounted) setState(() => serverStatus = 'Fleet server connected.');
    } catch (failure) {
      if (mounted) setState(() => error = friendlyError(failure));
    } finally {
      if (mounted) setState(() => testingServer = false);
    }
  }

  Future<void> submit() async {
    if (busy || testingServer) return;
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
      if (kDebugMode && showServer) await saveServerAddress();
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

  Future<void> preview() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = '';
    });
    final demo = MeterController(
      LocalStore(databaseName: 'kilo_taxi_preview.db'),
      FleetService(),
      preview: true,
    );
    try {
      await demo.initialize();
      if (!mounted) {
        demo.dispose();
        await demo.store.close();
        return;
      }
      await Navigator.of(context).push(kiloRoute(MeterPage(controller: demo)));
      demo.dispose();
      await demo.store.close();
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
              KRoundButton(
                KSymbol.back,
                'Back',
                onTap: () => Navigator.of(context).pop(),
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
              if (kDebugMode) ...[
                const SizedBox(height: 20),
                KTap(
                  onTap: () => setState(() => showServer = !showServer),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: KText(
                      showServer
                          ? 'Hide development server'
                          : 'Development server',
                      color: KiloColors.amber,
                      size: 14,
                      weight: FontWeight.w600,
                    ),
                  ),
                ),
                if (showServer) ...[
                  const KText(
                    'On a physical phone, use your Mac’s LAN address and include /api/v1.',
                    color: KiloColors.muted,
                    size: 14,
                  ),
                  const SizedBox(height: 12),
                  KField(
                    label: 'API address',
                    hint: 'http://192.168.x.x:8000/api/v1',
                    controller: server,
                    icon: KSymbol.route,
                    keyboard: TextInputType.url,
                  ),
                  const SizedBox(height: 8),
                  KTap(
                    onTap: busy || testingServer ? null : testServer,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: KText(
                        testingServer ? 'Testing…' : 'Save and test connection',
                        color: KiloColors.amber,
                        size: 14,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (serverStatus.isNotEmpty)
                    KText(serverStatus, color: KiloColors.muted, size: 14),
                ],
                Center(
                  child: KTap(
                    onTap: busy ? null : preview,
                    child: const Padding(
                      padding: EdgeInsets.all(10),
                      child: KText(
                        'Preview meter design',
                        color: KiloColors.muted,
                        size: 14,
                      ),
                    ),
                  ),
                ),
              ],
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
