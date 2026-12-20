import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studyflow/app/bootstrap/providers.dart';
import 'package:studyflow/app/shell/app_section.dart';
import 'package:studyflow/app/theme/studyflow_tokens.dart';
import 'package:studyflow/app/router/app_router.dart';
import 'package:studyflow/app/widgets/feature_placeholder.dart';
import 'package:studyflow/application/services/read_models.dart';
import 'package:studyflow/domain/review/review_event.dart';

class ReviewPage extends ConsumerWidget {
  const ReviewPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapshot = ref.watch(studySnapshotProvider);
    final today = ref.watch(todayProvider);
    return snapshot.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, stack) => Center(child: Text('$error')),
      data: (data) {
        final due = dueReviewCards(
          snapshot: data,
          zone: ref.watch(zoneIdProvider),
          today: today,
        );
        if (due.isEmpty) {
          final hasCards = data.cards.any(
            (card) => !card.isDeleted && !card.archived,
          );
          return Padding(
            padding: const EdgeInsets.all(StudyFlowTokens.space16),
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: hasCards
                    ? const FeaturePlaceholder(
                        icon: Icons.check_circle_outline,
                        title: '今天没有待复习的卡片',
                        reason: '已学过的卡片会在到期时出现在这里。',
                      )
                    : FeaturePlaceholder(
                        icon: Icons.style_outlined,
                        title: '还没有复习卡片',
                        reason: '在知识库写下问题和答案，到期的卡片会自动出现在这里。',
                        actionLabel: '去知识库新建卡片',
                        actionKey: const Key('empty-go-knowledge'),
                        onAction: () => context.go(AppSection.knowledge.path),
                      ),
              ),
            ),
          );
        }
        return ListView(
          padding: const EdgeInsets.all(StudyFlowTokens.space16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(StudyFlowTokens.space20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '待复习 ${due.length} 张',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: StudyFlowTokens.space8),
                    Text(
                      '先看问题回忆答案，再揭开答案并按掌握程度评分。',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: StudyFlowTokens.space16),
                    FilledButton(
                      key: const Key('start-review'),
                      onPressed: () => context.push(reviewSessionPath),
                      child: const Text('开始复习'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class ReviewSessionPage extends ConsumerStatefulWidget {
  const ReviewSessionPage({super.key});

  @override
  ConsumerState<ReviewSessionPage> createState() => _ReviewSessionPageState();
}

class _ReviewSessionPageState extends ConsumerState<ReviewSessionPage> {
  var _revealed = false;

  @override
  Widget build(BuildContext context) {
    final snapshot = ref.watch(studySnapshotProvider);
    final today = ref.watch(todayProvider);
    return snapshot.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, stack) => Center(child: Text('$error')),
      data: (data) {
        final due = dueReviewCards(
          snapshot: data,
          zone: ref.watch(zoneIdProvider),
          today: today,
        );
        if (due.isEmpty) {
          return const Center(child: Text('这一轮复习完成了'));
        }
        final card = due.first.card;
        return ListView(
          padding: const EdgeInsets.all(StudyFlowTokens.space16),
          children: [
            Text(card.front, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: StudyFlowTokens.space16),
            if (!_revealed)
              FilledButton(
                key: const Key('reveal-answer'),
                onPressed: () => setState(() => _revealed = true),
                child: const Text('显示答案'),
              )
            else ...[
              Text(card.back),
              const SizedBox(height: StudyFlowTokens.space16),
              Wrap(
                spacing: StudyFlowTokens.space8,
                children: [
                  for (final rating in ReviewRating.values)
                    FilledButton.tonal(
                      key: Key('rate-${rating.wire}'),
                      onPressed: () async {
                        await ref
                            .read(studyActionsProvider)
                            .reviewCard(cardId: card.id, rating: rating);
                        if (mounted) {
                          setState(() => _revealed = false);
                        }
                      },
                      child: Text(reviewRatingLabel(rating)),
                    ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}

String reviewRatingLabel(ReviewRating rating) {
  return switch (rating) {
    ReviewRating.again => '忘记',
    ReviewRating.hard => '困难',
    ReviewRating.good => '记得',
    ReviewRating.easy => '轻松',
  };
}
