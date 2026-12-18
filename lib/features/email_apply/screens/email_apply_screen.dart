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
  EmailApplySubmitResult? _submitResult;

  @override
  void dispose() {
    _accountController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit(EmailApplyFormState formState) async {
    if (_isSubmitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _isSubmitting = true;
      _submitResult = null;
    });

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
      setState(() {
        _submitResult = result;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitResult = EmailApplySubmitResult(
          success: false,
          message: '提交失败：$e',
        );
      });
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final formAsync = ref.watch(emailApplyFormStateProvider);
    final cs = Theme.of(context).colorScheme;

    return AppPageScaffold(
      title: '电子邮箱申请',
      actions: [
        IconButton(
          tooltip: '刷新',
          icon: const Icon(Icons.refresh_rounded),
          onPressed: () {
            setState(() => _submitResult = null);
            ref.invalidate(emailApplyFormStateProvider);
          },
        ),
      ],
      body: formAsync.when(
        loading: () => const AppLoadingState(label: '正在连接办事大厅...'),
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
          final effectivePurpose = purposes.any((p) => p.name == _selectedPurpose)
              ? _selectedPurpose
              : purposes.first.name;

          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                if (_submitResult != null) ...[
                  _ResultBanner(result: _submitResult!),
                  const SizedBox(height: AppSpacing.lg),
                ],
                if (!formState.hasPermission) ...[
                  AppCard(
                    child: Row(
                      children: [
                        Icon(Icons.info_outline_rounded, color: cs.error),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Text(
                            '当前账号暂无电子邮箱申请权限。',
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  color: cs.error,
                                ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                ],
                const AppSectionHeader(title: '申请人信息'),
                const SizedBox(height: AppSpacing.sm),
                AppCard(
                  child: Column(
                    children: [
                      _InfoRow(label: '姓名', value: formState.userInfo.name),
                      const Divider(height: AppSpacing.lg),
                      _InfoRow(label: '学号/工号', value: formState.userInfo.studentId),
                      if (formState.userInfo.departmentName.isNotEmpty) ...[
                        const Divider(height: AppSpacing.lg),
                        _InfoRow(
                          label: '所属学院/部门',
                          value: formState.userInfo.departmentName,
                        ),
                      ],
                      if (formState.userInfo.mobilePhone.isNotEmpty) ...[
                        const Divider(height: AppSpacing.lg),
                        _InfoRow(
                          label: '联系电话',
                          value: formState.userInfo.mobilePhone,
                        ),
                      ],
                      const Divider(height: AppSpacing.lg),
                      _InfoRow(
                        label: '邮箱后缀',
                        value: formState.userInfo.emailDomain,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                const AppSectionHeader(title: '邮箱配置'),
                const SizedBox(height: AppSpacing.sm),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DropdownButtonFormField<String>(
                        initialValue: effectivePurpose,
                        decoration: const InputDecoration(
                          labelText: '申请用途',
                          border: OutlineInputBorder(
                            borderRadius: AppRadius.button,
                          ),
                        ),
                        isExpanded: true,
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
                          labelText: '邮箱账号前缀',
                          hintText: '例如：zhangsan2025',
                          suffixText: formState.userInfo.emailDomain,
                          border: const OutlineInputBorder(
                            borderRadius: AppRadius.button,
                          ),
                        ),
                        validator: (val) =>
                            validateEmailAccountPrefix(val ?? ''),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        formState.accountRuleHint,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: cs.onSurfaceVariant,
                            ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      TextFormField(
                        controller: _passwordController,
                        obscureText: _obscurePassword,
                        autocorrect: false,
                        decoration: InputDecoration(
                          labelText: '初始密码',
                          border: const OutlineInputBorder(
                            borderRadius: AppRadius.button,
                          ),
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
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        formState.passwordRuleHint,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: cs.onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                FilledButton.icon(
                  onPressed: (!formState.hasPermission || _isSubmitting)
                      ? null
                      : () => _submit(formState),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    shape: const RoundedRectangleBorder(
                      borderRadius: AppRadius.button,
                    ),
                  ),
                  icon: _isSubmitting
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: cs.onPrimary,
                          ),
                        )
                      : const Icon(Icons.send_rounded),
                  label: Text(_isSubmitting ? '提交中...' : '提交申请'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: cs.onSurfaceVariant,
              ),
        ),
        const SizedBox(width: AppSpacing.lg),
        Expanded(
          child: Text(
            value.isNotEmpty ? value : '—',
            textAlign: TextAlign.end,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
          ),
        ),
      ],
    );
  }
}

class _ResultBanner extends StatelessWidget {
  const _ResultBanner({required this.result});

  final EmailApplySubmitResult result;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bgColor = result.success
        ? cs.primaryContainer
        : (result.isAlreadyApplied
            ? cs.secondaryContainer
            : cs.errorContainer);
    final fgColor = result.success
        ? cs.onPrimaryContainer
        : (result.isAlreadyApplied
            ? cs.onSecondaryContainer
            : cs.onErrorContainer);
    final icon = result.success
        ? Icons.check_circle_outline_rounded
        : (result.isAlreadyApplied
            ? Icons.mark_email_read_outlined
            : Icons.error_outline_rounded);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: AppRadius.card,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: fgColor),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  result.success
                      ? '申请已提交'
                      : (result.isAlreadyApplied ? '已拥有校园邮箱' : '提交未通过'),
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: fgColor,
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  result.message,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: fgColor,
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
