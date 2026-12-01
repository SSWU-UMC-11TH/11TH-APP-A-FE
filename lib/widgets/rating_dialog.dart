import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../data/models/rating_request.dart';
import '../data/services/rating_api_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import 'movie_rating_input.dart';
import 'movielog_button.dart';

// 등록·수정이 함께 쓰는 Dialog. 저장은 onSubmit으로 받아 Dialog 안에서 실행한다.
// 저장까지 끝나면 true, 취소하면 false를 반환한다.
class RatingDialog extends StatefulWidget {
  const RatingDialog({
    super.key,
    this.initialScore = 0,
    this.initialComment,
    this.showAddToFavorite = false,
    required this.onSubmit,
  });

  final int initialScore;
  final String? initialComment;
  // 상세 화면에서 아직 즐겨찾기하지 않은 영화일 때만 체크박스를 보여준다(Challenge).
  final bool showAddToFavorite;
  // 예외를 던지면 저장 실패로 보고 입력을 유지한 채 다시 시도하게 한다.
  // 체크박스가 보이지 않으면 addToFavorites는 항상 false다.
  final Future<void> Function(int score, String? comment, bool addToFavorites)
  onSubmit;

  @override
  State<RatingDialog> createState() => _RatingDialogState();
}

class _RatingDialogState extends State<RatingDialog> {
  static const _maxCommentLength = 500;

  late int _score = widget.initialScore;
  // build마다 새로 만들면 setState 때 입력이 초기화되므로 State에서 한 번만 만든다.
  late final _commentController = TextEditingController(
    text: widget.initialComment ?? '',
  );
  bool _isSubmitting = false;
  bool _addToFavorites = false;
  String? _errorText;

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _onConfirm() async {
    final trimmed = _commentController.text.trim();
    if (trimmed.length > _maxCommentLength) {
      setState(() => _errorText = '코멘트는 500자 이하로 입력해 주세요.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorText = null;
    });

    try {
      await widget.onSubmit(
        _score,
        trimmed.isEmpty ? null : trimmed,
        widget.showAddToFavorite && _addToFavorites,
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      // 실패해도 _isSubmitting을 되돌려야 버튼이 로딩 상태로 멈추지 않는다.
      setState(() {
        _isSubmitting = false;
        _errorText = _messageOf(error);
      });
    }
  }

  String _messageOf(Object error) {
    if (error is DioException) return writeErrorMessage(error);
    if (error is StateError) return error.message;
    return '저장하지 못했습니다. 잠시 후 다시 시도해 주세요.';
  }

  @override
  Widget build(BuildContext context) {
    // 저장 중에는 뒤로 가기로 닫히지 않게 막는다. 바깥 탭은 barrierDismissible로 막는다.
    return PopScope(
      canPop: !_isSubmitting,
      child: Dialog(
        backgroundColor: AppColors.warmWhite,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '영화는 어떠셨나요?',
                textAlign: TextAlign.center,
                style: AppTextStyles.titleSmall.copyWith(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 24),
              Center(
                child: MovieRatingInput(
                  rating: _score.toDouble(),
                  enabled: !_isSubmitting,
                  onChanged: (value) =>
                      setState(() => _score = validateServerScore(value)),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _commentController,
                enabled: !_isSubmitting,
                maxLines: 3,
                maxLength: _maxCommentLength,
                decoration: InputDecoration(
                  hintText: '코멘트를 남겨보세요 (선택)',
                  hintStyle: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.gray,
                  ),
                  filled: true,
                  fillColor: AppColors.surfaceLow,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                ),
              ),
              if (widget.showAddToFavorite)
                CheckboxListTile(
                  value: _addToFavorites,
                  onChanged: _isSubmitting
                      ? null
                      : (value) =>
                            setState(() => _addToFavorites = value ?? false),
                  title: const Text(
                    '즐겨찾기에도 추가',
                    style: AppTextStyles.bodyLarge,
                  ),
                  activeColor: AppColors.violet,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                ),
              if (_errorText != null) ...[
                const SizedBox(height: 4),
                Text(
                  _errorText!,
                  style: AppTextStyles.labelMedium.copyWith(
                    color: AppColors.error,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: MovieLogButton(
                      label: '취소',
                      width: double.infinity,
                      onPressed: _isSubmitting
                          ? null
                          : () => Navigator.pop(context, false),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: MovieLogButton(
                      label: '확인',
                      width: double.infinity,
                      isLoading: _isSubmitting,
                      // 별점을 고르기 전에는 코멘트가 있어도 확인할 수 없다.
                      onPressed: _score > 0 ? _onConfirm : null,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
