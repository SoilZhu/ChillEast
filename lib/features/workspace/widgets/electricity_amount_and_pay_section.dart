import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../screens/campus_card_payment_sheet.dart';
import '../../../core/utils/l10n_extension.dart';

/// 电费充值金额选择与支付方式操作区
class ElectricityAmountAndPaySection extends StatelessWidget {
  final List<double> presetAmounts;
  final double? selectedAmount;
  final TextEditingController amountController;
  final bool isPaying;
  final Color themeColor;
  final ValueChanged<double> onSelectPreset;
  final ValueChanged<String> onAmountChanged;
  final VoidCallback onCampusCardPay;
  final ValueChanged<PaymentMethod> onThirdPartyPay;

  const ElectricityAmountAndPaySection({
    super.key,
    required this.presetAmounts,
    required this.selectedAmount,
    required this.amountController,
    required this.isPaying,
    required this.themeColor,
    required this.onSelectPreset,
    required this.onAmountChanged,
    required this.onCampusCardPay,
    required this.onThirdPartyPay,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.l10n.selectRechargeAmount,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: isDark ? Colors.white54 : Colors.black54,
          ),
        ),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 2.8,
          ),
          itemCount: presetAmounts.length,
          itemBuilder: (context, index) {
            final amount = presetAmounts[index];
            final isSelected = selectedAmount == amount;
            return InkWell(
              onTap: () => onSelectPreset(amount),
              child: Container(
                decoration: BoxDecoration(
                  color: isSelected
                      ? themeColor
                      : (isDark
                          ? Colors.white.withValues(alpha: 0.05)
                          : Colors.white),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: isSelected
                        ? themeColor
                        : (isDark
                            ? Colors.white.withValues(alpha: 0.1)
                            : Colors.grey.withValues(alpha: 0.3)),
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  context.l10n.amountYuan(amount.toStringAsFixed(0)),
                  style: TextStyle(
                    color: isSelected
                        ? Colors.white
                        : (isDark ? Colors.white70 : Colors.black54),
                    fontWeight:
                        isSelected ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 12),
        TextField(
          controller: amountController,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
            labelText: context.l10n.customAmount,
            labelStyle: TextStyle(
                color:
                    isDark ? themeColor.withValues(alpha: 0.8) : themeColor),
            prefixText: '¥ ',
            filled: isDark,
            fillColor: isDark ? Colors.white.withValues(alpha: 0.05) : null,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6),
              borderSide: BorderSide(color: themeColor.withValues(alpha: 0.3)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6),
              borderSide: BorderSide(color: themeColor.withValues(alpha: 0.4)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: const BorderRadius.all(Radius.circular(6)),
              borderSide: BorderSide(color: themeColor, width: 1.5),
            ),
          ),
          onChanged: onAmountChanged,
        ),
        const SizedBox(height: 40),
        Align(
          alignment: Alignment.centerRight,
          child: IntrinsicWidth(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 125,
                  height: 42,
                  child: ElevatedButton(
                    onPressed: isPaying ? null : onCampusCardPay,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: themeColor,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6)),
                    ),
                    child: isPaying
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                                color: Colors.white, strokeWidth: 2),
                          )
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.credit_card, size: 18),
                              const SizedBox(width: 6),
                              Text(
                                context.l10n.campusCardPayment,
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold, fontSize: 14),
                              ),
                            ],
                          ),
                  ),
                ),
                if (!kIsWeb) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    width: 125,
                    height: 42,
                    child: ElevatedButton(
                      onPressed: isPaying
                          ? null
                          : () => onThirdPartyPay(PaymentMethod.wechat),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF07C160),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(6)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SvgPicture.string(
                            kWechatSvg,
                            width: 18,
                            height: 18,
                            colorFilter: const ColorFilter.mode(
                                Colors.white, BlendMode.srcIn),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            context.l10n.wechatPay,
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: 125,
                    height: 42,
                    child: ElevatedButton(
                      onPressed: isPaying
                          ? null
                          : () => onThirdPartyPay(PaymentMethod.alipay),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1677FF),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(6)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SvgPicture.string(
                            kAlipaySvg,
                            width: 18,
                            height: 18,
                            colorFilter: const ColorFilter.mode(
                                Colors.white, BlendMode.srcIn),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            context.l10n.alipayPayment,
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 32),
      ],
    );
  }
}
