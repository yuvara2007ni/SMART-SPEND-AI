import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/advisor_chat_engine.dart';
import '../../core/utils/date_utils_ext.dart';
import '../../data/models/advisor_tip.dart';
import '../../data/models/chat_message.dart';
import '../../providers/advisor_provider.dart';
import '../../providers/chat_provider.dart';
import '../../widgets/confirm_dialog.dart';

/// Displays explainable, rule-based Smart Advisor cards and an offline AI Chatbox
/// backed directly by local SQLite transaction and budget data.
class AdvisorScreen extends StatelessWidget {
  const AdvisorScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final advisorProvider = context.watch<AdvisorProvider>();
    final chatProvider = context.watch<ChatProvider>();
    final monthKey = AppDateUtils.currentMonthKey();

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Smart Advisor'),
          actions: [
            IconButton(
              tooltip: 'Clear chat history',
              onPressed: chatProvider.messages.isEmpty
                  ? null
                  : () async {
                      final confirmed = await showConfirmDialog(
                        context,
                        title: 'Clear chat history?',
                        message:
                            'This will remove all saved messages from the offline AI Chatbox.',
                        confirmLabel: 'Clear',
                        isDestructive: true,
                      );
                      if (confirmed) {
                        await chatProvider.clearChat();
                      }
                    },
              icon: const Icon(Icons.delete_sweep_outlined),
            ),
            IconButton(
              tooltip: 'Refresh advice',
              onPressed: () {
                advisorProvider.evaluateMonth(monthKey);
                chatProvider.loadMessages();
              },
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(
                icon: Icon(Icons.lightbulb_outline_rounded),
                text: 'Insights',
              ),
              Tab(
                icon: Icon(Icons.chat_bubble_outline_rounded),
                text: 'AI Chat',
              ),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _InsightsTab(provider: advisorProvider, monthKey: monthKey),
            const _AdvisorChatTab(),
          ],
        ),
      ),
    );
  }
}

class _InsightsTab extends StatelessWidget {
  final AdvisorProvider provider;
  final String monthKey;

  const _InsightsTab({required this.provider, required this.monthKey});

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () => provider.evaluateMonth(monthKey),
      child: provider.isLoading && provider.tips.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              children: [
                Text(
                  'Rule-based suggestions for ${AppDateUtils.formatDisplayMonth(monthKey)} — every tip shows the exact numbers behind it.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: 16),
                ...provider.tips.map(
                  (tip) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _AdvisorTipCard(tip: tip),
                  ),
                ),
              ],
            ),
    );
  }
}

class _AdvisorChatTab extends StatefulWidget {
  const _AdvisorChatTab();

  @override
  State<_AdvisorChatTab> createState() => _AdvisorChatTabState();
}

class _AdvisorChatTabState extends State<_AdvisorChatTab> {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  int _lastMessageCount = 0;

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _controller.text).trim();
    if (text.isEmpty) return;
    if (preset == null) _controller.clear();
    await context.read<ChatProvider>().sendMessage(text);
    _scrollToBottom();
  }

  @override
  Widget build(BuildContext context) {
    final chat = context.watch<ChatProvider>();
    final scheme = Theme.of(context).colorScheme;

    if (chat.messages.length != _lastMessageCount) {
      _lastMessageCount = chat.messages.length;
      _scrollToBottom();
    }

    return Column(
      children: [
        if (chat.errorMessage != null)
          MaterialBanner(
            backgroundColor: AppColors.expenseContainer,
            content: Text(
              chat.errorMessage!,
              style: const TextStyle(color: AppColors.onExpenseContainer),
            ),
            actions: [
              TextButton(
                onPressed: chat.clearError,
                child: const Text('Dismiss'),
              ),
            ],
          ),
        Expanded(
          child: chat.isLoading
              ? const Center(child: CircularProgressIndicator())
              : chat.messages.isEmpty
                  ? _ChatEmptyState(onPickPrompt: _send)
                  : ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                      itemCount:
                          chat.messages.length + (chat.isSending ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index == chat.messages.length && chat.isSending) {
                          return const _TypingBubble();
                        }
                        return _MessageBubble(message: chat.messages[index]);
                      },
                    ),
        ),
        if (chat.messages.isNotEmpty)
          SizedBox(
            height: 44,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: AdvisorChatEngine.quickPrompts.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final prompt = AdvisorChatEngine.quickPrompts[index];
                return ActionChip(
                  label: Text(
                    prompt,
                    style: const TextStyle(fontSize: 12),
                  ),
                  onPressed: chat.isSending ? null : () => _send(prompt),
                );
              },
            ),
          ),
        Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          decoration: BoxDecoration(
            color: scheme.surface,
            border: Border(
              top: BorderSide(color: scheme.outlineVariant),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    textInputAction: TextInputAction.send,
                    minLines: 1,
                    maxLines: 3,
                    enabled: !chat.isSending,
                    onSubmitted: (_) => _send(),
                    decoration: InputDecoration(
                      hintText: 'Ask about expenses, budget, savings...',
                      filled: true,
                      fillColor: scheme.surfaceContainerLow,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  tooltip: 'Send message',
                  onPressed: chat.isSending ? null : () => _send(),
                  icon: chat.isSending
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.send_rounded),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ChatEmptyState extends StatelessWidget {
  final ValueChanged<String> onPickPrompt;

  const _ChatEmptyState({required this.onPickPrompt});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const SizedBox(height: 16),
        CircleAvatar(
          radius: 30,
          backgroundColor: scheme.primaryContainer,
          child: Icon(
            Icons.smart_toy_outlined,
            size: 32,
            color: scheme.onPrimaryContainer,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Smart Spend AI Chat',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 6),
        Text(
          'Ask questions about your expenses, budgets, and savings. Works 100% offline using your saved SQLite records.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
        ),
        const SizedBox(height: 20),
        Text(
          'Try asking:',
          style: Theme.of(context).textTheme.labelLarge,
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: AdvisorChatEngine.quickPrompts
              .map(
                (p) => ActionChip(
                  avatar: const Icon(Icons.auto_awesome_rounded, size: 16),
                  label: Text(p),
                  onPressed: () => onPickPrompt(p),
                ),
              )
              .toList(),
        ),
      ],
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final ChatMessage message;

  const _MessageBubble({required this.message});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isUser = message.isUser;
    final bgColor = isUser ? scheme.primary : scheme.surfaceContainerLow;
    final textColor = isUser ? scheme.onPrimary : scheme.onSurface;
    final timeText = _formatTime(message.createdAt);

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.80,
        ),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(isUser ? 18 : 4),
            bottomRight: Radius.circular(isUser ? 4 : 18),
          ),
          border: isUser ? null : Border.all(color: scheme.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment:
              isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Text(
              message.message,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: textColor,
                    height: 1.4,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
            ),
            if (timeText.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                timeText,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: isUser
                          ? scheme.onPrimary.withValues(alpha: 0.78)
                          : scheme.onSurfaceVariant,
                      fontSize: 10,
                    ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _formatTime(String iso) {
    final dt = DateTime.tryParse(iso);
    if (dt == null) return '';
    final h = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final m = dt.minute.toString().padLeft(2, '0');
    final suffix = dt.hour >= 12 ? 'PM' : 'AM';
    return '$h:$m $suffix';
  }
}

class _TypingBubble extends StatelessWidget {
  const _TypingBubble();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(18),
            topRight: Radius.circular(18),
            bottomRight: Radius.circular(18),
            bottomLeft: Radius.circular(4),
          ),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 8),
            Text(
              'Checking your records...',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AdvisorTipCard extends StatelessWidget {
  final AdvisorTip tip;

  const _AdvisorTipCard({required this.tip});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (accent, icon, label) = switch (tip.severity) {
      'danger' => (AppColors.expense, Icons.warning_amber_rounded, 'Urgent'),
      'warning' => (AppColors.warning, Icons.trending_up_rounded, 'Watch'),
      'positive' => (
          AppColors.income,
          Icons.check_circle_outline_rounded,
          'On track'
        ),
      _ => (scheme.primary, Icons.info_outline_rounded, 'Info'),
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: accent, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    tip.title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      color: accent,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(tip.message, style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                tip.figuresUsed,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
