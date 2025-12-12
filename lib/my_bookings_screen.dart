import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;
import 'package:http/http.dart' as http;
import 'chat_screen.dart';

class MyBookingsScreen extends StatefulWidget {
  final String token;

  const MyBookingsScreen({super.key, required this.token});

  @override
  State<MyBookingsScreen> createState() => _MyBookingsScreenState();
}

class _MyBookingsScreenState extends State<MyBookingsScreen> {
  List<dynamic> _bookings = [];
  bool _isLoading = true;
  String _errorMessage = '';
  String? _currentUserId;

  @override
  void initState() {
    super.initState();
    _fetchCurrentUser();
    _fetchBookings();
  }

  Future<void> _fetchCurrentUser() async {
    String baseUrl = defaultTargetPlatform == TargetPlatform.android
        ? 'http://10.0.2.2:3000'
        : 'http://localhost:3000';

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/auth/me'),
        headers: {
          'Authorization': 'Bearer ${widget.token}',
        },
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

  Future<void> _fetchBookings() async {
    String baseUrl = defaultTargetPlatform == TargetPlatform.android
        ? 'http://10.0.2.2:3000'
        : 'http://localhost:3000';

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/bookings/my'),
        headers: {
          'Authorization': 'Bearer ${widget.token}',
        },
      );

      if (response.statusCode == 200) {
        setState(() {
          _bookings = jsonDecode(response.body);
          _isLoading = false;
        });
      } else {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Failed to load bookings';
        });
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Error: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Bookings'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage.isNotEmpty
              ? Center(child: Text(_errorMessage))
              : _bookings.isEmpty
                  ? const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.inbox, size: 64, color: Colors.grey),
                          SizedBox(height: 16),
                          Text('No bookings yet'),
                        ],
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _fetchBookings,
                      child: ListView.builder(
                        itemCount: _bookings.length,
                        itemBuilder: (context, index) {
                          final booking = _bookings[index];
                          final trek = booking['trek'];
                          final trekType = trek['trekType'] ?? 'group';
                          final isApproved = booking['adminApproval'] == 'approved' || booking['status'] == 'confirmed';
                          final isPending = booking['adminApproval'] == 'pending' && booking['status'] == 'pending';

                          return Card(
                            margin: const EdgeInsets.all(8.0),
                            child: ListTile(
                              leading: Icon(
                                trekType == 'solo' ? Icons.person : Icons.group,
                                color: Colors.orange,
                              ),
                              title: Text(trek['title'] ?? 'Untitled Trek'),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('${trek['locationStart']} → ${trek['locationEnd']}'),
                                  Text('Cost: \$${trek['cost'] ?? 0}'),
                                  const SizedBox(height: 4),
                                  Chip(
                                    label: Text(
                                      isPending
                                          ? 'PENDING APPROVAL'
                                          : isApproved
                                              ? 'CONFIRMED'
                                              : booking['adminApproval'] == 'rejected'
                                                  ? 'REJECTED'
                                                  : 'CANCELLED',
                                      style: const TextStyle(fontSize: 10),
                                    ),
                                    backgroundColor: isPending
                                        ? Colors.orange[100]
                                        : isApproved
                                            ? Colors.green[100]
                                            : Colors.red[100],
                                  ),
                                ],
                              ),
                              trailing: isApproved && trekType == 'solo'
                                  ? IconButton(
                                      icon: const Icon(Icons.chat),
                                      onPressed: () {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (context) => ChatScreen(
                                              trekId: trek['_id'],
                                              trekTitle: trek['title'],
                                              token: widget.token,
                                              bookingId: booking['_id'],
                                              trekCost: trek['cost'] ?? 0,
                                              isSolo: true,
                                            ),
                                          ),
                                        );
                                      },
                                    )
                                  : isApproved && trekType == 'group'
                                      ? IconButton(
                                          icon: const Icon(Icons.group, color: Colors.green),
                                          tooltip: 'View Group',
                                          onPressed: () async {
                                            // Fetch groups for this trek and navigate to chat
                                            String baseUrl = defaultTargetPlatform == TargetPlatform.android
                                                ? 'http://10.0.2.2:3000'
                                                : 'http://localhost:3000';

                                            try {
                                              final response = await http.get(
                                                Uri.parse('$baseUrl/api/groups/trek/${trek['_id']}'),
                                                headers: {
                                                  'Authorization': 'Bearer ${widget.token}',
                                                },
                                              );

                                              if (response.statusCode == 200) {
                                                final groups = jsonDecode(response.body);
                                                if (groups.isNotEmpty) {
                                                  // Find group where user is a member
                                                  Map<String, dynamic>? userGroup;
                                                  if (_currentUserId != null) {
                                                    userGroup = groups.firstWhere(
                                                      (g) {
                                                        final members = g['members'] as List?;
                                                        if (members == null) return false;
                                                        return members.any(
                                                          (m) {
                                                            final memberId = m is Map ? m['_id'] : m;
                                                            return memberId.toString() == _currentUserId;
                                                          }
                                                        );
                                                      },
                                                      orElse: () => groups[0],
                                                    );
                                                  } else {
                                                    userGroup = groups[0];
                                                  }

                                                  if (mounted && userGroup != null) {
                                                    final groupId = userGroup['_id'];
                                                    final groupName = userGroup['name'];
                                                    Navigator.push(
                                                      context,
                                                      MaterialPageRoute(
                                                        builder: (context) => ChatScreen(
                                                          trekId: trek['_id'],
                                                          trekTitle: trek['title'],
                                                          token: widget.token,
                                                          bookingId: booking['_id'],
                                                          trekCost: trek['cost'] ?? 0,
                                                          groupId: groupId,
                                                          groupName: groupName,
                                                        ),
                                                      ),
                                                    );
                                                  }
                                                }
                                              }
                                            } catch (e) {
                                              if (mounted) {
                                                ScaffoldMessenger.of(context).showSnackBar(
                                                  SnackBar(content: Text('Error loading group: $e')),
                                                );
                                              }
                                            }
                                          },
                                        )
                                      : null,
                            ),
                          );
                        },
                      ),
                    ),
    );
  }
}

