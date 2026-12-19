import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studyflow/app/bootstrap/providers.dart';
import 'package:studyflow/app/theme/studyflow_tokens.dart';
import 'package:studyflow/app/widgets/adaptive_form_sheet.dart';
import 'package:studyflow/app/widgets/feature_placeholder.dart';
import 'package:studyflow/application/services/read_models.dart';
import 'package:studyflow/core/result/result.dart';
import 'package:studyflow/domain/flashcards/flashcard.dart';

class KnowledgePage extends ConsumerStatefulWidget {
  const KnowledgePage({super.key});

  @override
  ConsumerState<KnowledgePage> createState() => _KnowledgePageState();
}

class _KnowledgePageState extends ConsumerState<KnowledgePage> {
  final _query = TextEditingController();
  var _archived = false;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = ref.watch(studySnapshotProvider);
    final zone = ref.watch(zoneIdProvider);
    return snapshot.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, stack) => Center(child: Text('$error')),
      data: (data) {
        return Stack(
          children: [
            ListView(
              padding: const EdgeInsets.fromLTRB(
                StudyFlowTokens.space16,
                StudyFlowTokens.space16,
                StudyFlowTokens.space16,
                88,
              ),
              children: [
                TextField(
                  key: const Key('card-search'),
                  controller: _query,
                  decoration: const InputDecoration(labelText: '搜索问题或答案'),
                  onChanged: (_) => setState(() {}),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _archived,
                  onChanged: (value) => setState(() => _archived = value),
                  title: const Text('包含已归档'),
                ),
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _query,
                  builder: (context, _, _) {
                    final cards = queryCards(
                      snapshot: data,
                      zone: zone,
                      query: _query.text,
                      includeArchived: _archived,
                    );
                    if (cards.isEmpty) {
                      return const FeaturePlaceholder(
                        title: '知识库还是空的',
                        reason: '首期卡片只保存纯文本的问题和答案。',
                        nextStep: '下一步：新建一张知识卡片。',
                      );
                    }
                    return Column(
                      children: [
                        for (final match in cards)
                          ListTile(
                            title: Text(match.card.front),
                            subtitle: Text(match.card.archived ? '已归档' : '学习中'),
                            onTap: () => _edit(context, match.card),
                          ),
                      ],
                    );
                  },
                ),
              ],
            ),
            Positioned(
              right: 16,
              bottom: 16,
              child: FloatingActionButton.extended(
                heroTag: 'add-card',
                onPressed: () => _edit(context, null),
                icon: const Icon(Icons.add),
                label: const Text('新建卡片'),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _edit(BuildContext context, Flashcard? card) {
    return showAdaptiveForm<void>(
      context: context,
      title: card == null ? '新建卡片' : '编辑卡片',
      builder: (context) => _CardForm(existing: card),
    );
  }
}

class _CardForm extends ConsumerStatefulWidget {
  const _CardForm({required this.existing});

  final Flashcard? existing;

  @override
  ConsumerState<_CardForm> createState() => _CardFormState();
}

class _CardFormState extends ConsumerState<_CardForm> {
  late final TextEditingController _front;
  late final TextEditingController _back;
  String? _error;

  @override
  void initState() {
    super.initState();
    _front = TextEditingController(text: widget.existing?.front ?? '');
    _back = TextEditingController(text: widget.existing?.back ?? '');
  }

  @override
  void dispose() {
    _front.dispose();
    _back.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const Key('card-front'),
          controller: _front,
          decoration: const InputDecoration(labelText: '问题'),
        ),
        TextField(
          key: const Key('card-back'),
          controller: _back,
          decoration: const InputDecoration(labelText: '答案'),
        ),
        FormSubmitFooter(
          error: _error,
          label: '保存',
          buttonKey: const Key('save-card'),
          onSubmit: _save,
        ),
        if (widget.existing != null)
          TextButton(
            onPressed: () async {
              await ref
                  .read(studyActionsProvider)
                  .archiveCard(widget.existing!.id);
              if (context.mounted) {
                Navigator.of(context).pop();
              }
            },
            child: const Text('归档'),
          ),
      ],
    );
  }

  Future<void> _save() async {
    final actions = ref.read(studyActionsProvider);
    final result = widget.existing == null
        ? await actions.createCard(front: _front.text, back: _back.text)
        : await actions.updateCard(
            id: widget.existing!.id,
            front: _front.text,
            back: _back.text,
          );
    if (!mounted) {
      return;
    }
    if (result case Failure(:final error)) {
      setState(() => _error = error.message);
      return;
    }
    Navigator.of(context).pop();
  }
}
