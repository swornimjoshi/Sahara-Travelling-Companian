import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:socket_io_client/socket_io_client.dart' as IO;

class ChatScreen extends StatefulWidget {
  final String trekId;
  final String trekTitle;
  final String token;
  final String bookingId;
  final int trekCost;
  final String? groupId;
  final String? groupName;
  final bool isSolo;

  const ChatScreen({
    super.key,
    required this.trekId,
    required this.trekTitle,
    required this.token,
    required this.bookingId,
    required this.trekCost,
    this.groupId,
    this.groupName,
    this.isSolo = false,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final List<Map<String, dynamic>> _messages = [];
  final ScrollController _scrollController = ScrollController();
  late IO.Socket socket;
  bool _isLoading = true;
  bool _isPaymentProcessing = false;
  String? _currentUserId;

  @override
  void initState() {
    super.initState();
    _fetchCurrentUser();
    _connectSocket();
    _fetchMessages();
  }

  void _connectSocket() {
    String baseUrl = defaultTargetPlatform == TargetPlatform.android
        ? 'http://10.0.2.2:3000'
        : 'http://localhost:3000';

    socket = IO.io(baseUrl, <String, dynamic>{
      'transports': ['websocket'],
      'autoConnect': true,
    });

    socket.on('connect', (_) {
      print('Connected to socket');
      if (widget.groupId != null) {
        socket.emit('join_group', widget.groupId);
      } else if (widget.isSolo) {
        socket.emit('join_solo_trek', widget.trekId);
      } else {
        socket.emit('join_trek', widget.trekId);
      }
    });

    // Listen for group messages
    socket.on('new_group_message', (data) {
      final messageId = data['_id']?.toString();
      if (messageId != null && !_messages.any((m) => m['_id']?.toString() == messageId)) {
        setState(() {
          _messages.add(data);
        });
        _scrollToBottom();
      }
    });

    // Listen for solo trek messages
    socket.on('new_solo_message', (data) {
      final messageId = data['_id']?.toString();
      if (messageId != null && !_messages.any((m) => m['_id']?.toString() == messageId)) {
        setState(() {
          _messages.add(data);
        });
        _scrollToBottom();
      }
    });

    // Listen for trek messages (backward compatibility)
    socket.on('new_message', (data) {
      final messageId = data['_id']?.toString();
      if (messageId != null && !_messages.any((m) => m['_id']?.toString() == messageId)) {
        setState(() {
          _messages.add(data);
        });
        _scrollToBottom();
      }
    });

    socket.on('payment_notification', (data) {
      setState(() {
        _messages.add({
          'sender': {'username': 'System'},
          'content': data['message'],
          'messageType': 'payment',
          'createdAt': DateTime.now().toIso8601String(),
        });
      });
    });

    socket.connect();
  }

  Future<void> _fetchMessages() async {
    String baseUrl = defaultTargetPlatform == TargetPlatform.android
        ? 'http://10.0.2.2:3000'
        : 'http://localhost:3000';

    try {
      final Uri uri;
      if (widget.groupId != null) {
        uri = Uri.parse('$baseUrl/api/messages/group/${widget.groupId}');
      } else {
        uri = Uri.parse('$baseUrl/api/messages/${widget.trekId}');
      }

      final response = await http.get(
        uri,
        headers: {'Authorization': 'Bearer ${widget.token}'},
      );

      if (response.statusCode == 200) {
        final List<dynamic> messages = jsonDecode(response.body);
        setState(() {
          _messages.clear();
          _messages.addAll(messages.cast<Map<String, dynamic>>());
          _isLoading = false;
        });
        _scrollToBottom();
      } else if (response.statusCode == 403) {
        final errorData = jsonDecode(response.body);
        setState(() => _isLoading = false);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(errorData['message'] ?? 'You do not have access to this chat. Your booking must be approved first.'),
              backgroundColor: Colors.orange,
            ),
          );
          Navigator.pop(context);
        }
      } else {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to load messages. Please check your booking status.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _sendMessage() async {
    if (_messageController.text.trim().isEmpty) return;

    String baseUrl = defaultTargetPlatform == TargetPlatform.android
        ? 'http://10.0.2.2:3000'
        : 'http://localhost:3000';

    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/messages'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${widget.token}',
        },
        body: jsonEncode({
          if (widget.groupId != null) 'groupId': widget.groupId,
          if (widget.groupId == null) 'trekId': widget.trekId,
          'content': _messageController.text,
        }),
      );

      if (response.statusCode == 201) {
        final message = jsonDecode(response.body);
        // Add message to local state immediately for optimistic UI
        setState(() {
          _messages.add(message);
        });
        _scrollToBottom();
        
        if (widget.groupId != null) {
          socket.emit('send_group_message', {
            'groupId': widget.groupId,
            'message': message,
          });
        } else if (widget.isSolo) {
          socket.emit('send_solo_message', {
            'trekId': widget.trekId,
            'message': message,
          });
        } else {
          socket.emit('send_message', {
            'trekId': widget.trekId,
            'message': message,
          });
        }
        _messageController.clear();
      } else if (response.statusCode == 403) {
        final errorData = jsonDecode(response.body);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(errorData['message'] ?? 'Your booking must be approved before you can send messages.'),
              backgroundColor: Colors.orange,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to send message. Please try again.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _processPayment() async {
    setState(() => _isPaymentProcessing = true);

    String baseUrl = defaultTargetPlatform == TargetPlatform.android
        ? 'http://10.0.2.2:3000'
        : 'http://localhost:3000';

    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/payments/process'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${widget.token}',
        },
        body: jsonEncode({'bookingId': widget.bookingId}),
      );

      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);
        
        // The server now creates the payment message and sends it via socket
        // We can add it locally if provided in response
        if (responseData['paymentMessage'] != null) {
          setState(() {
            final messageId = responseData['paymentMessage']['_id']?.toString();
            if (messageId != null && !_messages.any((m) => m['_id']?.toString() == messageId)) {
              _messages.add(responseData['paymentMessage']);
            }
          });
          _scrollToBottom();
        }

        // Show success message
        if (mounted) {
          String message = 'Payment Successful!';
          if (responseData['allPaymentsComplete'] == true && responseData['trekCompleted'] == true) {
            message = 'Payment Successful! All members have paid. Trek is now ready!';
          } else if (responseData['remainingPayments'] != null) {
            message = 'Payment Successful! ${responseData['remainingPayments']} payment(s) remaining.';
          }
          
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(message),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Payment failed: $e')),
        );
      }
    } finally {
      setState(() => _isPaymentProcessing = false);
    }
  }

  Future<void> _fetchCurrentUser() async {
    String baseUrl = defaultTargetPlatform == TargetPlatform.android
        ? 'http://10.0.2.2:3000'
        : 'http://localhost:3000';

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/auth/me'),
        headers: {'Authorization': 'Bearer ${widget.token}'},
      );

      if (response.statusCode == 200) {
        final user = jsonDecode(response.body);
        setState(() {
          _currentUserId = user['_id'];
        });
      }
    } catch (e) {
      // Ignore errors
    }
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      Future.delayed(const Duration(milliseconds: 100), () {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      });
    }
  }

  @override
  void dispose() {
    if (widget.groupId != null) {
      socket.emit('leave_group', widget.groupId);
    }
    socket.disconnect();
    socket.dispose();
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: widget.isSolo
                    ? const Color(0xFF3498DB).withOpacity(0.1)
                    : const Color(0xFFE67E22).withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                widget.isSolo ? Icons.person : Icons.group,
                color: widget.isSolo ? const Color(0xFF3498DB) : const Color(0xFFE67E22),
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.groupName ?? widget.trekTitle,
                    style: const TextStyle(fontSize: 18),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (widget.isSolo)
                    Text(
                      'Solo Trek - Guide Chat',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[600],
                        fontWeight: FontWeight.normal,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.payment),
            tooltip: 'Make Payment',
            onPressed: _isPaymentProcessing ? null : _showPaymentDialog,
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _messages.isEmpty
                    ? const Center(
                        child: Text(
                          'No messages yet. Start the conversation!',
                          style: TextStyle(color: Colors.grey),
                        ),
                      )
                    : ListView.builder(
                        controller: _scrollController,
                        itemCount: _messages.length,
                        itemBuilder: (context, index) {
                          final message = _messages[index];
                          final isPayment = message['messageType'] == 'payment';

                          return Padding(
                            padding: const EdgeInsets.all(8.0),
                            child: isPayment
                                ? _buildPaymentMessage(message)
                                : _buildTextMessage(message),
                          );
                        },
                      ),
          ),
          _buildMessageInput(),
        ],
      ),
    );
  }

  Widget _buildTextMessage(Map<String, dynamic> message) {
    // Check if message is from current user by comparing sender ID
    final senderId = message['sender']?['_id']?.toString();
    final isMe = _currentUserId != null && senderId == _currentUserId;
    final senderName = message['sender']?['username'] ?? 'Unknown';
    final isGuide = message['sender']?['role'] == 'guide';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        mainAxisAlignment: isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isMe) ...[
            CircleAvatar(
              radius: 16,
              backgroundColor: isGuide
                  ? const Color(0xFFE67E22).withOpacity(0.2)
                  : const Color(0xFF3498DB).withOpacity(0.2),
              child: Icon(
                isGuide ? Icons.person : Icons.person_outline,
                size: 16,
                color: isGuide ? const Color(0xFFE67E22) : const Color(0xFF3498DB),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: isMe
                    ? const Color(0xFFE67E22)
                    : Colors.grey[100],
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(18),
                  topRight: const Radius.circular(18),
                  bottomLeft: Radius.circular(isMe ? 18 : 4),
                  bottomRight: Radius.circular(isMe ? 4 : 18),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!isMe)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        senderName,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                          color: isMe ? Colors.white70 : Colors.grey[700],
                        ),
                      ),
                    ),
                  Text(
                    message['content'] ?? '',
                    style: TextStyle(
                      color: isMe ? Colors.white : const Color(0xFF2C3E50),
                      fontSize: 15,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (isMe) ...[
            const SizedBox(width: 8),
            CircleAvatar(
              radius: 16,
              backgroundColor: const Color(0xFF3498DB).withOpacity(0.2),
              child: const Icon(
                Icons.person,
                size: 16,
                color: Color(0xFF3498DB),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPaymentMessage(Map<String, dynamic> message) {
    return Container(
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: Colors.green[100],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.green),
      ),
      child: Row(
        children: [
          const Icon(Icons.check_circle, color: Colors.green),
          const SizedBox(width: 8),
          Expanded(child: Text(message['content'])),
        ],
      ),
    );
  }

  Widget _buildMessageInput() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        child: Row(
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.grey[100],
                  borderRadius: BorderRadius.circular(24),
                ),
                child: TextField(
                  controller: _messageController,
                  decoration: InputDecoration(
                    hintText: 'Type a message...',
                    hintStyle: TextStyle(color: Colors.grey[500]),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                  ),
                  maxLines: null,
                  textCapitalization: TextCapitalization.sentences,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              decoration: BoxDecoration(
                color: const Color(0xFFE67E22),
                shape: BoxShape.circle,
              ),
              child: IconButton(
                icon: const Icon(Icons.send, color: Colors.white),
                onPressed: _sendMessage,
                tooltip: 'Send message',
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showPaymentDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Make Payment'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Trek: ${widget.trekTitle}'),
            const SizedBox(height: 10),
            Text('Amount: \$${widget.trekCost}', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            const SizedBox(height: 20),
            if (_isPaymentProcessing)
              const CircularProgressIndicator()
            else
              const Text('This is a mock payment. No real money will be charged.'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: _isPaymentProcessing
                ? null
                : () {
                    Navigator.pop(ctx);
                    _processPayment();
                  },
            child: const Text('Pay Now'),
          ),
        ],
      ),
    );
  }
}
