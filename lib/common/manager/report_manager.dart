import 'package:get/get.dart';
import 'package:nimiro/common/controller/base_controller.dart';
import 'package:nimiro/common/manager/session_manager.dart';
import 'package:nimiro/common/service/api/post_service.dart';
import 'package:nimiro/common/service/api/user_service.dart';
import 'package:nimiro/languages/languages_keys.dart';
import 'package:nimiro/model/general/status_model.dart';

/// Sends a report immediately when the user taps "Report".
///
/// The detailed report sheet is intentionally skipped: one tap submits the
/// report with the first configured reason (or the localized "Report" label)
/// and a fixed non-empty description, because the API rejects empty values.
class ReportManager {
  ReportManager._();

  /// Prevents a double tap from sending two requests while one is in flight.
  static bool _sending = false;

  static const String _description = 'Quick report';

  /// First real reason configured on the server, otherwise the localized
  /// "Report" label. The report reasons list can be empty on some installs.
  static String get _reason {
    final reasons = SessionManager.instance.getSettings()?.reportReason ?? [];
    for (final reason in reasons) {
      final title = reason.title?.trim();
      if (title != null && title.isNotEmpty) return title;
    }
    return LKey.report.tr;
  }

  static Future<void> reportPost(int? postId) async {
    if (postId == null || postId == -1) return;
    await _send(() => PostService.instance.reportPost(
          postId: postId,
          reason: _reason,
          description: _description,
        ));
  }

  static Future<void> reportUser(int? userId) async {
    if (userId == null || userId == -1) return;
    await _send(() => UserService.instance.reportPost(
          userId: userId,
          reason: _reason,
          description: _description,
        ));
  }

  static Future<void> _send(Future<StatusModel> Function() request) async {
    if (_sending) return;
    _sending = true;
    BaseController.share.showLoader();
    try {
      final model = await request();
      BaseController.share.stopLoader();
      BaseController.share.showSnackBar(
        model.status == true ? LKey.reportSubmitted.tr : model.message,
      );
    } catch (_) {
      BaseController.share.stopLoader();
      BaseController.share.showSnackBar(LKey.somethingWentWrong.tr);
    } finally {
      _sending = false;
    }
  }
}
