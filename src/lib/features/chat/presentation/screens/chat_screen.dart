import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../shared/theme/rumbo_colors.dart';
import '../../../plans/presentation/models/plan.dart';
import '../../domain/entities/message_entity.dart';
import '../bloc/chat_bloc.dart';
import '../bloc/chat_event.dart';
import '../bloc/chat_state.dart';

class ChatScreen extends StatefulWidget {
  final Plan? plan;
  final String? planId;
  final String? currentUserId;
  final String? planTitle;

  const ChatScreen({super.key, required Plan this.plan})
    : planId = null,
      currentUserId = null,
      planTitle = null;

  const ChatScreen.forPlan({
    super.key,
    required String this.planId,
    required String this.currentUserId,
    required String this.planTitle,
  }) : plan = null;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _controller = TextEditingController();

  @override
  void initState() {
    super.initState();

    final planId = widget.planId;

    if (planId != null) {
      context.read<ChatBloc>().add(ChatOpened(planId));
    }
  }

  void _sendMessage() {
    final bloc = context.read<ChatBloc>();
    final state = bloc.state;
    final text = _controller.text.trim();

    if (state is! ChatLoaded ||
        state.isSending ||
        state.isRefreshing ||
        text.isEmpty) {
      return;
    }

    bloc.add(ChatMessageSent(text));
  }

  void _refresh() {
    context.read<ChatBloc>().add(const ChatRefreshed());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.planTitle ?? widget.plan?.titulo ?? 'Chat del plan';

    // Compatibilidad temporal con la navegación anterior.
    if (widget.planId == null) {
      return Scaffold(
        appBar: AppBar(title: Text(title)),
        body: const Center(
          child: Text('Abre el chat desde un plan autorizado.'),
        ),
      );
    }

    return BlocConsumer<ChatBloc, ChatState>(
      listener: (context, state) {
        if (state is ChatLoaded) {
          if (state.sendSucceeded) {
            _controller.clear();
          }

          final error = state.errorMessage;

          if (error != null) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(error)));
          }
        }
      },
      builder: (context, state) {
        final busy =
            state is ChatLoading ||
            (state is ChatLoaded && (state.isSending || state.isRefreshing));

        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Text(
                  'Chat del grupo',
                  style: TextStyle(fontSize: 11.5, color: RumboColors.musgo),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'Actualizar mensajes',
                onPressed: busy ? null : _refresh,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          body: _buildBody(context, state),
        );
      },
    );
  }

  Widget _buildBody(BuildContext context, ChatState state) {
    if (state is ChatInitial || state is ChatLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (state is ChatUnauthorized) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.lock_outline, size: 48),
              SizedBox(height: 16),
              Text(
                'No tienes acceso a este chat.',
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 8),
              Text(
                'Debes ser el organizador del plan o tener '
                'una inscripción confirmada.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    if (state is ChatError) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 48),
              const SizedBox(height: 16),
              Text(state.message, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _refresh,
                icon: const Icon(Icons.refresh),
                label: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      );
    }

    if (state is ChatLoaded) {
      return Column(
        children: [
          if (state.isRefreshing) const LinearProgressIndicator(),

          Expanded(
            child: state.messages.isEmpty
                ? const Center(child: Text('No hay mensajes todavía.'))
                : ListView.builder(
                    reverse: true,
                    padding: const EdgeInsets.all(16),
                    itemCount: state.messages.length,
                    itemBuilder: (context, index) {
                      final message =
                          state.messages[state.messages.length - 1 - index];

                      return _buildMessage(context, message);
                    },
                  ),
          ),

          _buildComposer(state),
        ],
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildMessage(BuildContext context, MessageEntity message) {
    final isMine = message.userId == widget.currentUserId;

    final time = TimeOfDay.fromDateTime(
      message.sentAt.toLocal(),
    ).format(context);

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
        constraints: const BoxConstraints(maxWidth: 300),
        decoration: BoxDecoration(
          color: isMine
              ? RumboColors.monte
              : Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: isMine
              ? null
              : Border.all(color: Theme.of(context).dividerColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!isMine)
              Text(
                message.senderName,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.bold,
                  color: RumboColors.guayacan,
                ),
              ),
            Text(
              message.content,
              style: TextStyle(color: isMine ? Colors.white : null),
            ),
            const SizedBox(height: 4),
            Text(
              time,
              style: TextStyle(
                fontSize: 10,
                color: isMine ? Colors.white70 : RumboColors.musgo,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildComposer(ChatLoaded state) {
    final disabled = state.isSending || state.isRefreshing;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _controller,
                enabled: !disabled,
                textInputAction: TextInputAction.send,
                decoration: const InputDecoration(
                  hintText: 'Escribe al grupo…',
                  border: OutlineInputBorder(),
                ),
                onSubmitted: (_) => _sendMessage(),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              tooltip: 'Enviar mensaje',
              onPressed: disabled ? null : _sendMessage,
              icon: state.isSending
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.send),
            ),
          ],
        ),
      ),
    );
  }
}
