import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:expense_tracker/core/network/api_client.dart';
import 'package:expense_tracker/core/network/api_endpoints.dart';
import 'package:expense_tracker/features/breakdown/models/ai_advisor_chat_model.dart';
import 'package:expense_tracker/features/breakdown/providers/breakdown_provider.dart';

class AiAdvisorChatState {
  final List<ChatMessage> messages;
  final bool isLoading;
  final String? errorMessage;
  final List<String> suggestions;

  const AiAdvisorChatState({
    required this.messages,
    this.isLoading = false,
    this.errorMessage,
    required this.suggestions,
  });

  AiAdvisorChatState copyWith({
    List<ChatMessage>? messages,
    bool? isLoading,
    String? errorMessage,
    List<String>? suggestions,
  }) {
    return AiAdvisorChatState(
      messages: messages ?? this.messages,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
      suggestions: suggestions ?? this.suggestions,
    );
  }
}

class AiAdvisorChatNotifier extends StateNotifier<AiAdvisorChatState> {
  final Ref _ref;

  static const List<String> defaultSuggestions = [
    'How is my budget looking this month?',
    'Which category has the highest spending?',
    'Tips to reduce my Food spending',
    'Which merchants do I spend the most at?',
  ];

  AiAdvisorChatNotifier(this._ref)
      : super(
          AiAdvisorChatState(
            messages: [
              ChatMessage(
                id: 'welcome',
                role: 'assistant',
                content:
                    "Hi Eric! I'm your personal **AI Financial Advisor**, connected directly to your BCA credit card transactions and budgets.\n\nAsk me anything about your spending, budget status, travel costs, or saving strategies. What would you like to explore?",
                suggestions: defaultSuggestions,
                timestamp: DateTime.now(),
              ),
            ],
            suggestions: defaultSuggestions,
          ),
        );

  /// Send user message to AI Advisor
  Future<void> sendMessage(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || state.isLoading) return;

    final userMessage = ChatMessage(
      id: 'u_${DateTime.now().millisecondsSinceEpoch}',
      role: 'user',
      content: trimmed,
      timestamp: DateTime.now(),
    );

    final pendingAssistantMessage = ChatMessage(
      id: 'pending_${DateTime.now().millisecondsSinceEpoch}',
      role: 'assistant',
      content: '',
      isPending: true,
      timestamp: DateTime.now(),
    );

    state = state.copyWith(
      messages: [...state.messages, userMessage, pendingAssistantMessage],
      isLoading: true,
      errorMessage: null,
    );

    try {
      // Build conversation history excluding welcome and pending
      final history = state.messages
          .where((m) => m.id != 'welcome' && !m.isPending && m != userMessage)
          .map((m) => m.toJson())
          .toList();

      final currentPeriod = _ref.read(selectedBreakdownPeriodProvider);

      final response = await ApiClient.instance.post(
        ApiEndpoints.aiAdvisorChat,
        data: {
          'message': trimmed,
          'history': history,
          'period': currentPeriod,
        },
      );

      final chatResponse = AiAdvisorChatResponse.fromJson(
        response.data as Map<String, dynamic>,
      );

      final finalAssistantMessage = ChatMessage(
        id: 'a_${DateTime.now().millisecondsSinceEpoch}',
        role: 'assistant',
        content: chatResponse.reply,
        suggestions: chatResponse.suggestions,
        timestamp: chatResponse.timestamp,
        isPending: false,
      );

      final updatedMessages = state.messages
          .where((m) => !m.isPending)
          .toList()
        ..add(finalAssistantMessage);

      state = state.copyWith(
        messages: updatedMessages,
        isLoading: false,
        suggestions: chatResponse.suggestions.isNotEmpty
            ? chatResponse.suggestions
            : defaultSuggestions,
      );
    } catch (e) {
      final errorAssistantMessage = ChatMessage(
        id: 'err_${DateTime.now().millisecondsSinceEpoch}',
        role: 'assistant',
        content:
            'Sorry Eric, something went wrong while analyzing your data. Please check your internet connection and try again.',
        timestamp: DateTime.now(),
        isPending: false,
      );

      final updatedMessages = state.messages
          .where((m) => !m.isPending)
          .toList()
        ..add(errorAssistantMessage);

      state = state.copyWith(
        messages: updatedMessages,
        isLoading: false,
        errorMessage: 'Failed to connect to AI Advisor',
      );
    }
  }

  /// Reset chat history to initial state
  void clearChat() {
    state = AiAdvisorChatState(
      messages: [
        ChatMessage(
          id: 'welcome_${DateTime.now().millisecondsSinceEpoch}',
          role: 'assistant',
          content:
              'Conversation cleared. What else would you like to ask about your spending or budget?',
          suggestions: defaultSuggestions,
          timestamp: DateTime.now(),
        ),
      ],
      suggestions: defaultSuggestions,
      isLoading: false,
      errorMessage: null,
    );
  }
}

final aiAdvisorChatProvider =
    StateNotifierProvider<AiAdvisorChatNotifier, AiAdvisorChatState>((ref) {
  return AiAdvisorChatNotifier(ref);
});
