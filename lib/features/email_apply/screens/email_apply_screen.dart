import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_state_views.dart';
import '../providers/email_apply_provider.dart';

class EmailApplyScreen extends ConsumerStatefulWidget {
  const EmailApplyScreen({super.key});

  @override
  ConsumerState<EmailApplyScreen> createState() => _EmailApplyScreenState();
}

class _EmailApplyScreenState extends ConsumerState<EmailApplyScreen> {
  final _formKey = GlobalKey<FormState>();
  final _accountController = TextEditingController();
  final _passwordController = TextEditingController();

  String _selectedPurpose = 'personal';
  bool _obscurePassword = true;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _accountController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _showResultBottomSheet(EmailApplySubmitResult result) {
    final colors = context.appColors;
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final accent = result.success
        ? colors.success
        : (result.isAlreadyApplied ? colors.info : colors.danger);
    final icon = result.success
        ? Icons.check_circle_outline_rounded
        : (result.isAlreadyApplied
            ? Icons.mark_email_read_outlined
            : Icons.error_outline_rounded);
    final title = result.success
        ? '申请已提交'
        : (result.isAlreadyApplied ? '已拥有校园邮箱' : '提交未通过');

    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: colors.surfaceElevated,
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.sheet),
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xl,
            AppSpacing.md,
            AppSpacing.xl,
            AppSpacing.xl,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: colors.borderSubtle,
                  borderRadius: AppRadius.button,
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: accent, size: 28),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                title,
                textAlign: TextAlign.center,
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                result.message,
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(
                  color: colors.textMuted,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.of(sheetContext).pop(),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    backgroundColor: colors.brandPrimary,
                    foregroundColor: cs.onPrimary,
                    shape: const RoundedRectangleBorder(
                      borderRadius: AppRadius.button,
                    ),
                  ),
                  child: const Text('知道了'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _submit(EmailApplyFormState formState) async {
    if (_isSubmitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isSubmitting = true);

    try {
      final result = await ref
          .read(emailApplyGatewayProvider)
          .submitApplication(
            formState: formState,
            accountPrefix: _accountController.text.trim(),
            password: _passwordController.text,
            purposeName: _selectedPurpose,
          );
      if (!mounted) return;
      await _showResultBottomSheet(result);
    } catch (e) {
      if (!mounted) return;
      await _showResultBottomSheet(
        EmailApplySubmitResult(
          success: false,
          message: '提交失败：$e',
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.appColors;
    final cs = theme.colorScheme;
    final formAsync = ref.watch(emailApplyFormStateProvider);

    return PopScope(
      canPop: !_isSubmitting,
      child: Theme(
        data: theme.copyWith(
          inputDecorationTheme: InputDecorationTheme(
            filled: false,
            floatingLabelBehavior: FloatingLabelBehavior.auto,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.md,
            ),
            border: OutlineInputBorder(
              borderRadius: AppRadius.button,
              borderSide: BorderSide(color: colors.borderSubtle, width: 1),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: AppRadius.button,
              borderSide: BorderSide(color: colors.borderSubtle, width: 1),
            ),
            disabledBorder: OutlineInputBorder(
              borderRadius: AppRadius.button,
              borderSide: BorderSide(color: colors.borderSubtle, width: 0.7),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: AppRadius.button,
              borderSide: BorderSide(color: colors.brandPrimary, width: 1.5),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: AppRadius.button,
              borderSide: BorderSide(color: colors.danger, width: 1),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: AppRadius.button,
              borderSide: BorderSide(color: colors.danger, width: 1.5),
            ),
          ),
        ),
        child: Scaffold(
          appBar: AppBar(
            title: const Text('电子邮箱申请'),
            actions: [
              IconButton(
                tooltip: '刷新',
                icon: const Icon(Icons.refresh_rounded),
                onPressed: () {
                  ref.invalidate(emailApplyFormStateProvider);
                },
              ),
            ],
          ),
          body: formAsync.when(
            loading: () => Center(
              child: CircularProgressIndicator(color: colors.brandPrimary),
            ),
            error: (err, _) => AppErrorState(
              message: '加载电子邮箱申请表失败\n$err',
              retryLabel: '重试',
              onRetry: () => ref.invalidate(emailApplyFormStateProvider),
            ),
            data: (formState) {
              final purposes = formState.purposes.isNotEmpty
                  ? formState.purposes
                  : const [
                      EmailApplyPurpose(
                        id: 'personal',
                        name: 'personal',
                        displayName: '个人使用',
                      ),
                    ];
              final effectivePurpose =
                  purposes.any((p) => p.name == _selectedPurpose)
                      ? _selectedPurpose
                      : purposes.first.name;

              return Form(
                key: _formKey,
                child: AbsorbPointer(
                  absorbing: _isSubmitting,
                  child: ListView(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(
                          top: AppSpacing.xs,
                          bottom: AppSpacing.lg,
                        ),
                        child: Text(
                          formState.hasPermission
                              ? '每个账号只能申请一个校园电子邮箱，申请信息将提交至学校办事大厅审核。'
                              : '当前账号暂无电子邮箱申请权限，请确认是否已开通或已申请过邮箱。',
                          style: theme.textTheme.bodySmall?.copyWith(
                            height: 1.6,
                            color: formState.hasPermission
                                ? colors.textMuted
                                : colors.danger,
                          ),
                        ),
                      ),
                      DropdownButtonFormField<String>(
                        initialValue: effectivePurpose,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: '申请用途 *',
                        ),
                        items: purposes
                            .map(
                              (p) => DropdownMenuItem<String>(
                                value: p.name,
                                child: Text(
                                  p.displayName,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(growable: false),
                        onChanged: (value) {
                          if (value != null) {
                            setState(() => _selectedPurpose = value);
                          }
                        },
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      TextFormField(
                        controller: _accountController,
                        autocorrect: false,
                        decoration: InputDecoration(
                          labelText: '邮箱账号前缀 *',
                          hintText: '例如：zhangsan2025',
                          suffixText: formState.userInfo.emailDomain,
                          helperText: formState.accountRuleHint,
                          helperMaxLines: 4,
                        ),
                        validator: (val) =>
                            validateEmailAccountPrefix(val ?? ''),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      TextFormField(
                        controller: _passwordController,
                        obscureText: _obscurePassword,
                        autocorrect: false,
                        decoration: InputDecoration(
                          labelText: '初始密码 *',
                          helperText: formState.passwordRuleHint,
                          helperMaxLines: 4,
                          suffixIcon: IconButton(
                            tooltip: _obscurePassword ? '显示密码' : '隐藏密码',
                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                            onPressed: () => setState(
                              () => _obscurePassword = !_obscurePassword,
                            ),
                          ),
                        ),
                        validator: (val) => validateEmailPassword(
                          val ?? '',
                          accountPrefix: _accountController.text,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      Align(
                        alignment: Alignment.centerRight,
                        child: FilledButton(
                          onPressed: (!formState.hasPermission || _isSubmitting)
                              ? null
                              : () => _submit(formState),
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.xl,
                              vertical: AppSpacing.md,
                            ),
                            shape: const RoundedRectangleBorder(
                              borderRadius: AppRadius.button,
                            ),
                          ),
                          child: _isSubmitting
                              ? SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: cs.onPrimary,
                                  ),
                                )
                              : const Text('申请'),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
