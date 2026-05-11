import 'package:freezed_annotation/freezed_annotation.dart';

part 'top_up_request.freezed.dart';
part 'top_up_request.g.dart';

@freezed
class TopUpRequest with _$TopUpRequest {
  const factory TopUpRequest({
    String? id,
    required String userId,
    required double amountBs,
    required double amountUsd,
    @Default('bank_transfer') String method,
    // Bank transfer fields
    String? bankName,
    String? referenceNumber,
    // USDT fields
    String? walletAddress,
    String? txid,
    String? network,
    // Status
    @Default('pending') String status,
    String? reviewedBy,
    DateTime? reviewedAt,
    String? rejectionReason,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) = _TopUpRequest;

  factory TopUpRequest.fromJson(Map<String, dynamic> json) =>
      _$TopUpRequestFromJson(json);
}

@freezed
class ExchangeRate with _$ExchangeRate {
  const factory ExchangeRate({
    String? id,
    required double rateBsPerUsd,
    required String setBy,
    DateTime? createdAt,
  }) = _ExchangeRate;

  factory ExchangeRate.fromJson(Map<String, dynamic> json) =>
      _$ExchangeRateFromJson(json);
}
