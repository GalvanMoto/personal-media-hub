import 'package:freezed_annotation/freezed_annotation.dart';

part 'app_failure.freezed.dart';

/// Structured, immutable failure hierarchy used across repositories and UI layers.
@freezed
sealed class AppFailure with _$AppFailure {
  const factory AppFailure.database({
    required String message,
    Object? cause,
  }) = DatabaseFailure;

  const factory AppFailure.platform({
    required String message,
    String? code,
    Object? cause,
  }) = PlatformFailure;

  const factory AppFailure.network({
    required String message,
    int? statusCode,
    Object? cause,
  }) = NetworkFailure;

  const factory AppFailure.permission({
    required String permission,
    required String message,
  }) = PermissionFailure;

  const factory AppFailure.unsupported({
    required String message,
  }) = UnsupportedFailure;

  const factory AppFailure.unexpected({
    required String message,
    Object? cause,
  }) = UnexpectedFailure;
}
