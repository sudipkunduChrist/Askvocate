import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_status_badge.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../domain/assistant_models.dart';

/// One bubble in the Legal Assistant conversation.
class AssistantMessageView extends StatelessWidget {
  const AssistantMessageView({
    super.key,
    required this.message,
    required this.onFindLawyers,
    required this.onClarification,
    required this.onLawyerTap,
  });

  final AssistantMessage message;
  final ValueChanged<String> onFindLawyers;
  final void Function(String messageId, String answer) onClarification;
  final ValueChanged<AssistantLawyer> onLawyerTap;

  @override
  Widget build(BuildContext context) {
    return message.isUser
        ? _UserBubble(message: message)
        : _AssistantBubble(
            message: message,
            onFindLawyers: onFindLawyers,
            onClarification: onClarification,
            onLawyerTap: onLawyerTap,
          );
  }
}

class _UserBubble extends StatelessWidget {
  const _UserBubble({required this.message});

  final AssistantMessage message;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    return Align(
      alignment: Alignment.centerRight,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * 0.82,
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm + 2,
              ),
              decoration: BoxDecoration(
                color: scheme.primary,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(AppRadius.lg),
                  topRight: Radius.circular(AppRadius.lg),
                  bottomLeft: Radius.circular(AppRadius.lg),
                  bottomRight: Radius.circular(4),
                ),
              ),
              child: Text(
                message.text,
                style: context.text.bodyMedium?.copyWith(
                  color: scheme.onPrimary,
                  height: 1.4,
                ),
              ),
            ),
          ),
          if (message.timestamp.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              message.timestamp,
              style: context.text.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontSize: 11,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AssistantBubble extends StatelessWidget {
  const _AssistantBubble({
    required this.message,
    required this.onFindLawyers,
    required this.onClarification,
    required this.onLawyerTap,
  });

  final AssistantMessage message;
  final ValueChanged<String> onFindLawyers;
  final void Function(String messageId, String answer) onClarification;
  final ValueChanged<AssistantLawyer> onLawyerTap;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final semantic = context.semantic;
    final result = message.matchingResult;
    final canFind =
        message.recommendationQuery.trim().isNotEmpty &&
        result is! AssistantMatchSuccess &&
        (result is! AssistantMatchClarification ||
            message.matchingError != null);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: semantic.heroSurface,
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.auto_awesome_rounded,
            size: 17,
            color: semantic.accent,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'ASKVOCATE LEGAL GUIDE',
                style: context.text.labelSmall?.copyWith(
                  color: scheme.primary,
                  letterSpacing: 0.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 5),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.lg),
                decoration: BoxDecoration(
                  color: scheme.surface,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(AppRadius.lg),
                    topRight: Radius.circular(AppRadius.lg),
                    bottomRight: Radius.circular(AppRadius.lg),
                    bottomLeft: Radius.circular(4),
                  ),
                  border: Border.all(color: scheme.outline),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      message.text,
                      style: context.text.bodyMedium?.copyWith(height: 1.5),
                    ),
                    if (canFind) ...[
                      const SizedBox(height: AppSpacing.md),
                      AppButton(
                        label: message.matchingError == null
                            ? 'Find matching lawyers'
                            : 'Retry finding lawyers',
                        icon: Icons.person_search_rounded,
                        size: AppButtonSize.small,
                        expand: true,
                        onPressed: message.isMatching
                            ? null
                            : () => onFindLawyers(message.id),
                      ),
                    ],
                    if (message.isMatching) ...[
                      const SizedBox(height: AppSpacing.sm),
                      const _InlineMatchingLoading(),
                    ],
                    if (message.matchingError != null) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        message.matchingError!,
                        style: context.text.bodySmall?.copyWith(
                          color: scheme.error,
                        ),
                      ),
                    ],
                    if (result is AssistantMatchClarification) ...[
                      const SizedBox(height: AppSpacing.md),
                      _InlineClarificationBox(
                        key: ValueKey<String>(
                          '${message.id}:${result.question}',
                        ),
                        question: result.question,
                        enabled: !message.isMatching,
                        onContinue: (answer) =>
                            onClarification(message.id, answer),
                      ),
                    ],
                    if (result is AssistantMatchSuccess) ...[
                      const SizedBox(height: AppSpacing.md),
                      _InlineResults(result: result, onLawyerTap: onLawyerTap),
                    ],
                  ],
                ),
              ),
              if (message.timestamp.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(
                  message.timestamp,
                  style: context.text.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Typing indicator shown while waiting for the assistant reply.
class AssistantTypingBubble extends StatelessWidget {
  const AssistantTypingBubble({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: context.semantic.heroSurface,
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.auto_awesome_rounded,
            size: 17,
            color: context.semantic.accent,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(color: scheme.outline),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2.2),
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  'Preparing a response…',
                  style: context.text.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _InlineMatchingLoading extends StatelessWidget {
  const _InlineMatchingLoading();

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    return Row(
      children: [
        const SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(strokeWidth: 2.2),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            'Finding matching lawyers…',
            style: context.text.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

class _InlineClarificationBox extends StatefulWidget {
  const _InlineClarificationBox({
    super.key,
    required this.question,
    required this.enabled,
    required this.onContinue,
  });

  final String question;
  final bool enabled;
  final ValueChanged<String> onContinue;

  @override
  State<_InlineClarificationBox> createState() =>
      _InlineClarificationBoxState();
}

class _InlineClarificationBoxState extends State<_InlineClarificationBox> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (!widget.enabled) return;
    final answer = _controller.text.trim();
    if (answer.length < 2) {
      setState(() {
        _error = 'Please answer this question to continue';
      });
      return;
    }
    setState(() => _error = null);
    widget.onContinue(answer);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.question,
            style: context.text.bodyMedium?.copyWith(
              color: scheme.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Theme(
            data: theme.copyWith(
              inputDecorationTheme: theme.inputDecorationTheme.copyWith(
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: 10,
                ),
              ),
            ),
            child: AppTextField(
              controller: _controller,
              hint: 'Your answer',
              maxLines: 3,
              maxLength: 1000,
              enabled: widget.enabled,
              textCapitalization: TextCapitalization.sentences,
              errorText: _error,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              onSubmitted: (_) => _submit(),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppButton(
            label: 'Continue matching',
            size: AppButtonSize.small,
            expand: true,
            onPressed: widget.enabled ? _submit : null,
          ),
        ],
      ),
    );
  }
}

class _InlineResults extends StatelessWidget {
  const _InlineResults({required this.result, required this.onLawyerTap});

  final AssistantMatchSuccess result;
  final ValueChanged<AssistantLawyer> onLawyerTap;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final semantic = context.semantic;
    final lawyers = result.lawyers;
    final domain = result.detectedDomain.trim().isEmpty
        ? 'Recommended advocates'
        : result.detectedDomain;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: semantic.infoContainer,
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Row(
            children: [
              Icon(
                Icons.auto_awesome_rounded,
                size: 17,
                color: semantic.onInfoContainer,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  domain,
                  style: context.text.titleSmall?.copyWith(
                    color: semantic.onInfoContainer,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (lawyers.isEmpty)
          Text(
            'No matching lawyers found. Share more details about your case '
            'to try again.',
            style: context.text.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          )
        else
          Text(
            '${lawyers.length} matching '
            '${lawyers.length == 1 ? 'lawyer' : 'lawyers'} found',
            style: context.text.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        for (final lawyer in lawyers) ...[
          const SizedBox(height: AppSpacing.md),
          _AssistantLawyerCard(
            lawyer: lawyer,
            onTap: lawyer.id.isEmpty ? null : () => onLawyerTap(lawyer),
          ),
        ],
      ],
    );
  }
}

class _AssistantLawyerCard extends StatelessWidget {
  const _AssistantLawyerCard({required this.lawyer, required this.onTap});

  final AssistantLawyer lawyer;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final semantic = context.semantic;
    final rating = lawyer.rating > 0 ? lawyer.rating.toStringAsFixed(1) : 'New';
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 21,
            backgroundColor: scheme.primaryContainer,
            child: Text(
              lawyer.initials,
              style: context.text.titleSmall?.copyWith(
                color: scheme.onPrimaryContainer,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        lawyer.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.titleSmall,
                      ),
                    ),
                    if (lawyer.isVerified) ...[
                      const SizedBox(width: 4),
                      Tooltip(
                        message: 'Verified advocate',
                        child: Icon(
                          Icons.verified_rounded,
                          size: 15,
                          color: scheme.primary,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  lawyer.specialty,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Icon(Icons.star_rounded, size: 15, color: semantic.accent),
                    const SizedBox(width: 2),
                    Text(
                      lawyer.reviewCount > 0
                          ? '$rating (${lawyer.reviewCount})'
                          : rating,
                      style: context.text.labelSmall,
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Icon(
                      Icons.location_on_outlined,
                      size: 14,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 2),
                    Expanded(
                      child: Text(
                        lawyer.location,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (lawyer.yearsExperience > 0)
                      AppStatusBadge(
                        label: '${lawyer.yearsExperience} yrs exp',
                        kind: AppStatusKind.info,
                      ),
                    if (lawyer.consultationFee > 0)
                      Text(
                        '₹${lawyer.consultationFee}',
                        style: context.text.labelMedium,
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (onTap != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Icon(
                Icons.chevron_right_rounded,
                color: scheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }
}
