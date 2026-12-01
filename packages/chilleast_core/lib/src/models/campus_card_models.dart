/// 校园卡充值支付方式
enum PaymentMethod {
  wechat,
  alipay,
}

/// 校园卡基本信息
class CampusCardInfo {
  final String name;
  final String idserial;
  final String balance;
  final String? openid;

  CampusCardInfo({
    required this.name,
    required this.idserial,
    required this.balance,
    this.openid,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'idserial': idserial,
        'balance': balance,
        'openid': openid,
      };

  factory CampusCardInfo.fromJson(Map<String, dynamic> json) => CampusCardInfo(
        name: (json['name'] ?? '').toString(),
        idserial: (json['idserial'] ?? '').toString(),
        balance: (json['balance'] ?? '0.00').toString(),
        openid: json['openid']?.toString(),
      );

  @override
  String toString() =>
      'CampusCardInfo(name: $name, idserial: $idserial, balance: $balance)';
}

/// 微信充值下单结果
class WeChatRechargeOrder {
  final String partnerjourno;
  final String mwebUrl;
  final String returnurl;
  final String? redirectUrl;
  final String? prepayId;

  WeChatRechargeOrder({
    required this.partnerjourno,
    required this.mwebUrl,
    required this.returnurl,
    this.redirectUrl,
    this.prepayId,
  });

  @override
  String toString() =>
      'WeChatRechargeOrder(partnerjourno: $partnerjourno, mwebUrl: $mwebUrl, returnurl: $returnurl)';
}

/// 微信支付订单状态查询结果
class WeChatPayStatusResult {
  final bool isSuccess;
  final bool isPending;
  final String? message;

  WeChatPayStatusResult({
    required this.isSuccess,
    required this.isPending,
    this.message,
  });

  @override
  String toString() =>
      'WeChatPayStatusResult(isSuccess: $isSuccess, isPending: $isPending, message: $message)';
}

/// 校园卡付款码结果
class CampusCardPaymentCode {
  final String qrBase64;
  final String paycode;
  final String? info;
  final String? openid;

  const CampusCardPaymentCode({
    required this.qrBase64,
    required this.paycode,
    this.info,
    this.openid,
  });

  Map<String, dynamic> toJson() => {
        'qrBase64': qrBase64,
        'paycode': paycode,
        'info': info,
        'openid': openid,
      };

  factory CampusCardPaymentCode.fromJson(Map<String, dynamic> json) =>
      CampusCardPaymentCode(
        qrBase64: (json['qrBase64'] ?? '').toString(),
        paycode: (json['paycode'] ?? '').toString(),
        info: json['info']?.toString(),
        openid: json['openid']?.toString(),
      );
}
