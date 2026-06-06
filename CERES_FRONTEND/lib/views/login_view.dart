// lib/views/login_view.dart
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/simple_ui_controller.dart';
import 'package:teagfafdf/controllers/menu_app_controller.dart';
import 'package:teagfafdf/services/api_service.dart';
import 'package:teagfafdf/theme/app_theme.dart';
import 'package:teagfafdf/widgets/ui.dart';

class LoginView extends StatefulWidget {
  const LoginView({Key? key}) : super(key: key);

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  final TextEditingController nameController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _loadingLogin = false;
  String? _errorMessage;

  @override
  void dispose() {
    nameController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final simpleUIController = Get.find<SimpleUIController>();
    return GestureDetector(
      onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
      child: Scaffold(
        backgroundColor: AppColors.fundo,
        body: LayoutBuilder(
          builder: (context, c) {
            final wide = c.maxWidth > 900;
            if (wide) {
              return Row(
                children: [
                  Expanded(flex: 5, child: _brandPanel()),
                  Expanded(
                    flex: 4,
                    child: Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(40),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 420),
                          child: _formCard(simpleUIController),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            }
            return SingleChildScrollView(
              child: Column(
                children: [
                  SizedBox(height: 220, child: _brandPanel(compact: true)),
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: _formCard(simpleUIController),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _brandPanel({bool compact = false}) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: AppColors.gradVerde,
        borderRadius: compact
            ? const BorderRadius.only(
                bottomLeft: Radius.circular(36),
                bottomRight: Radius.circular(36))
            : null,
      ),
      child: Stack(
        children: [
          // Bolhas decorativas
          Positioned(
            top: -40,
            right: -30,
            child: _blob(160, AppColors.verdeAgua.withOpacity(0.18)),
          ),
          Positioned(
            bottom: -50,
            left: -40,
            child: _blob(200, AppColors.laranja.withOpacity(0.12)),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FadeIn(
                    child: Container(
                      padding: EdgeInsets.all(compact ? 14 : 22),
                      decoration: BoxDecoration(
                        color: AppColors.branco,
                        borderRadius: BorderRadius.circular(AppRadii.xl),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.2),
                            blurRadius: 24,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Image.asset(
                        'assets/assinaturaVer/Assinatura_Vertical-Ceres-1.png',
                        height: compact ? 110 : 180,
                      ),
                    ),
                  ),
                  if (!compact) ...[
                    const SizedBox(height: 28),
                    FadeIn(
                      delay: const Duration(milliseconds: 150),
                      child: const Text(
                        'Irrigação inteligente,\ncolheita no ponto certo.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          height: 1.35,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _blob(double size, Color color) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      );

  Widget _formCard(SimpleUIController simpleUIController) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FadeIn(
          child: Text('Entrar',
              style: TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.w700,
                  color: AppColors.marrom)),
        ),
        const SizedBox(height: 6),
        FadeIn(
          delay: const Duration(milliseconds: 80),
          child: Text(
            'Bem-vindo de volta! Acesse sua conta.',
            style: TextStyle(color: AppColors.textoFraco, fontSize: 14),
          ),
        ),
        const SizedBox(height: 28),
        FadeIn(
          delay: const Duration(milliseconds: 150),
          child: Form(
            key: _formKey,
            child: Column(
              children: [
                TextFormField(
                  controller: nameController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.person_outline),
                    hintText: 'E-mail',
                  ),
                  validator: (v) => (v == null || v.isEmpty)
                      ? 'Por favor, insira o e-mail'
                      : null,
                ),
                const SizedBox(height: 16),
                Obx(
                  () => TextFormField(
                    controller: passwordController,
                    obscureText: simpleUIController.isObscure.value,
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.lock_outline),
                      hintText: 'Senha',
                      suffixIcon: IconButton(
                        icon: Icon(simpleUIController.isObscure.value
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined),
                        onPressed: simpleUIController.isObscureActive,
                      ),
                    ),
                    validator: (v) {
                      if (v == null || v.isEmpty) return 'Por favor, insira a senha';
                      if (v.length < 6) return 'Mínimo de 6 caracteres';
                      return null;
                    },
                  ),
                ),
                const SizedBox(height: 18),
                if (_errorMessage != null) _errorBox(),
                _loginButton(),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _errorBox() => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.erro.withOpacity(0.08),
          border: Border.all(color: AppColors.erro.withOpacity(0.4)),
          borderRadius: BorderRadius.circular(AppRadii.md),
        ),
        child: Row(
          children: [
            const Icon(Icons.error_outline, color: AppColors.erro, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(_errorMessage!,
                  style: const TextStyle(color: AppColors.erro, fontSize: 13)),
            ),
          ],
        ),
      );

  Widget _loginButton() {
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: ElevatedButton(
        onPressed: _loadingLogin ? null : _handleLogin,
        child: _loadingLogin
            ? const SizedBox(
                height: 22,
                width: 22,
                child: CircularProgressIndicator(
                    color: Colors.white, strokeWidth: 2),
              )
            : const Text('Entrar', style: TextStyle(fontSize: 16)),
      ),
    );
  }

  Future<void> _handleLogin() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _loadingLogin = true;
      _errorMessage = null;
    });

    final email = nameController.text.contains('@')
        ? nameController.text.trim()
        : '${nameController.text.trim()}@ceres.com';

    try {
      final data = await ApiService.login(email, passwordController.text);
      final roleStr = data['user']['role'] as String? ?? '';
      final role = roleStr == 'administrador'
          ? UserRole.admin
          : (roleStr == 'tecnico' ? UserRole.tech : UserRole.user);

      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(
        context,
        '/home',
        (route) => false,
        arguments: role,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
        _loadingLogin = false;
      });
    }
  }
}
