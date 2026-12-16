import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/services/analytics_service.dart';
import '../../../core/state/auth_state.dart';
import '../../../core/utils/secure_storage_helper.dart';
import '../../../core/utils/l10n_extension.dart';
import 'package:logger/logger.dart';

class LoginScreen extends ConsumerStatefulWidget {
  final VoidCallback? onClose;
  const LoginScreen({super.key, this.onClose});

  /// 带有下往上淡入动画的路由
  static Route route() {
    return PageRouteBuilder(
      pageBuilder: (context, animation, secondaryAnimation) => const LoginScreen(),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        const begin = Offset(0.0, 0.1); 
        const end = Offset.zero;
        const curve = Curves.easeOutCubic;

        var tween = Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
        var offsetAnimation = animation.drive(tween);
        
        var fadeTween = Tween<double>(begin: 0.0, end: 1.0);
        var fadeAnimation = animation.drive(fadeTween);

        return FadeTransition(
          opacity: fadeAnimation,
          child: SlideTransition(
            position: offsetAnimation,
            child: child,
          ),
        );
      },
      transitionDuration: const Duration(milliseconds: 400),
    );
  }

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final Logger _logger = Logger();
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  late final TapGestureRecognizer _userAgreementRecognizer;
  late final TapGestureRecognizer _privacyPolicyRecognizer;
  bool _obscurePassword = true;
  bool _agreedToTerms = false;

  @override
  void initState() {
    super.initState();
    _userAgreementRecognizer = TapGestureRecognizer()
      ..onTap = () => _openLegalRoute('/user_agreement');
    _privacyPolicyRecognizer = TapGestureRecognizer()
      ..onTap = () => _openLegalRoute('/privacy_policy');
    _loadStoredCredentials();
  }

  void _openLegalRoute(String route) {
    if (!mounted) return;
    GoRouter.maybeOf(context)?.push(route);
  }

  Future<void> _loadStoredCredentials() async {
    try {
      final storage = ref.read(secureStorageHelperProvider);
      final username = await storage.getUsername();
      final password = await storage.getPassword();
      
      if (mounted && username != null && password != null) {
        setState(() {
          _usernameController.text = username;
          _passwordController.text = password;
        });
      }
    } catch (e) {
      _logger.e('Failed to load stored credentials: $e');
    }
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    _userAgreementRecognizer.dispose();
    _privacyPolicyRecognizer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authStateProvider);
    final theme = Theme.of(context);

    // 标准 MD2 输入框装饰样式
    InputDecoration md2InputDecoration(String label, IconData icon) => InputDecoration(
      labelText: label,
      labelStyle: TextStyle(
        color: Theme.of(context).brightness == Brightness.dark ? Colors.white70 : const Color(0xFF5F6368), 
        fontWeight: FontWeight.w400, 
        fontSize: 14
      ),
      floatingLabelStyle: TextStyle(color: theme.primaryColor, fontWeight: FontWeight.bold, fontSize: 16),
      floatingLabelBehavior: FloatingLabelBehavior.auto,
      prefixIcon: Icon(icon, size: 20),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(4),
        borderSide: BorderSide(
          color: Theme.of(context).brightness == Brightness.dark ? Colors.white24 : const Color(0xFFDADCE0), 
          width: 1
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(4),
        borderSide: BorderSide(
          color: Theme.of(context).brightness == Brightness.dark ? Colors.white24 : const Color(0xFFDADCE0), 
          width: 1
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(4),
        borderSide: BorderSide(color: theme.primaryColor, width: 2),
      ),
      filled: true,
      fillColor: Theme.of(context).brightness == Brightness.dark ? Colors.white.withValues(alpha: 0.05) : Colors.white,
    );

    final isAuthenticating = authState.status == AuthStatus.authenticating;

    return PopScope(
      canPop: !isAuthenticating,
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: AppBar(
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          elevation: 0,
          surfaceTintColor: Theme.of(context).scaffoldBackgroundColor,
          automaticallyImplyLeading: false,
          leading: IconButton(
            icon: Icon(
              Icons.close, 
              color: isAuthenticating 
                  ? (Theme.of(context).brightness == Brightness.dark ? Colors.grey[700] : Colors.grey[300]) 
                  : (Theme.of(context).brightness == Brightness.dark ? Colors.white70 : const Color(0xFF5F6368))
            ),
            onPressed: isAuthenticating ? null : () {
              if (widget.onClose != null) {
                widget.onClose!();
              } else {
                Navigator.pop(context);
              }
            },
          ),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: AutofillGroup(
            child: Form(
              key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 24),
                Text(
                  context.l10n.loginTitle,
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).brightness == Brightness.dark ? Colors.white : const Color(0xFF202124),
                    letterSpacing: -0.5,
                  ),
                  textAlign: TextAlign.left,
                ),
                const SizedBox(height: 12),
                Text(
                  context.l10n.loginSubtitle,
                  style: TextStyle(
                    fontSize: 14,
                    color: Theme.of(context).brightness == Brightness.dark ? Colors.white70 : const Color(0xFF5F6368),
                    height: 1.5,
                  ),
                  textAlign: TextAlign.left,
                ),
              const SizedBox(height: 48),
              
              // 用户名输入框
              TextFormField(
                controller: _usernameController,
                decoration: md2InputDecoration(context.l10n.studentId, Icons.person_outline),
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.username],
                validator: (value) {
                  if (value == null || value.isEmpty) return context.l10n.studentIdHint;
                  return null;
                },
                enabled: authState.status != AuthStatus.authenticating,
              ),
              const SizedBox(height: 24),
              
              // 密码输入框
              TextFormField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.password],
                onFieldSubmitted: (_) {
                  if (authState.status != AuthStatus.authenticating) {
                    _handleLogin();
                  }
                },
                decoration: md2InputDecoration(context.l10n.password, Icons.lock_outline).copyWith(
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                      size: 20,
                    ),
                    onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                  ),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) return context.l10n.passwordHint;
                  return null;
                },
                enabled: authState.status != AuthStatus.authenticating,
              ),
              
              const SizedBox(height: 12),
              if (authState.errorMessage != null)
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Text(
                    authState.errorMessage!,
                    style: const TextStyle(color: Colors.red, fontSize: 13),
                  ),
                ),
              
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: isAuthenticating ? null : () {
                    context.push('/webview', extra: {
                      'title': context.l10n.forgotPassword,
                      'url': 'https://sso.hunau.edu.cn/authn/reset_pwd.html',
                      'showWebBack': true,
                    });
                  },
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    foregroundColor: theme.primaryColor,
                  ),
                  child: Text(
                    context.l10n.forgotPassword,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                ),
              ),

              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 24,
                    height: 24,
                    child: Checkbox(
                      key: const Key('login_agreement_checkbox'),
                      value: _agreedToTerms,
                      activeColor: theme.primaryColor,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                      onChanged: isAuthenticating
                          ? null
                          : (value) => setState(() => _agreedToTerms = value ?? false),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: GestureDetector(
                      onTap: isAuthenticating
                          ? null
                          : () => setState(() => _agreedToTerms = !_agreedToTerms),
                      child: Text.rich(
                        TextSpan(
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.4,
                            color: theme.brightness == Brightness.dark
                                ? Colors.white70
                                : const Color(0xFF5F6368),
                          ),
                          children: [
                            TextSpan(text: context.l10n.loginAgreementPrefix),
                            TextSpan(
                              text: context.l10n.userAgreementLinkText,
                              style: TextStyle(
                                color: theme.primaryColor,
                                fontWeight: FontWeight.w500,
                              ),
                              recognizer: _userAgreementRecognizer,
                            ),
                            TextSpan(text: context.l10n.loginAgreementAnd),
                            TextSpan(
                              text: context.l10n.privacyPolicyLinkText,
                              style: TextStyle(
                                color: theme.primaryColor,
                                fontWeight: FontWeight.w500,
                              ),
                              recognizer: _privacyPolicyRecognizer,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 28),
              
              // 登录按钮 (缩小并右对齐)
              Align(
                alignment: Alignment.centerRight,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (authState.status == AuthStatus.authenticating)
                      const Padding(
                        padding: EdgeInsets.only(right: 16),
                        child: SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                    ElevatedButton.icon(
                      onPressed: authState.status == AuthStatus.authenticating ? null : _handleLogin,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: theme.primaryColor,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: theme.primaryColor.withValues(alpha: 0.12),
                        disabledForegroundColor: theme.primaryColor.withValues(alpha: 0.38),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        minimumSize: const Size(88, 36), // MD2 标准紧凑型按钮高度
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                        elevation: 0,
                      ),
                      icon: const Icon(Icons.login_rounded, size: 18),
                      label: Text(
                        context.l10n.loginButton,
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                      ),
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
  );
}
  
  Future<void> _handleLogin() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_agreedToTerms) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(context.l10n.loginAgreementRequired)),
        );
      return;
    }
    
    final username = _usernameController.text.trim();
    final password = _passwordController.text;

    await AnalyticsService.grantPrivacyConsent();

    try {
      await ref.read(authStateProvider.notifier).login(username, password);
      
      // 登录成功后告知系统密码管理器保存/更新凭据
      TextInput.finishAutofillContext();

      // 登录成功后，如果是推入式路由则关闭当前页
      if (mounted && Navigator.canPop(context)) {
        Navigator.pop(context);
      }
    } catch (e) {
      // 错误已由 authStateProvider 处理
    }
  }
}
