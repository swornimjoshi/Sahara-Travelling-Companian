import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'chat_screen.dart';

class BrowseGroupsScreen extends StatefulWidget {
  final String token;

  const BrowseGroupsScreen({super.key, required this.token});

  @override
  State<BrowseGroupsScreen> createState() => _BrowseGroupsScreenState();
}

class _BrowseGroupsScreenState extends State<BrowseGroupsScreen> {
  List<dynamic> _treks = [];
  Map<String, List<dynamic>> _trekGroups = {};
  bool _isLoading = true;
  String _errorMessage = '';
  String? _currentUserId;

  @override
  void initState() {
    super.initState();
    _fetchCurrentUser();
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
        await _fetchTreks();
      } else {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Failed to load user info';
        });
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Error: $e';
      });
    }
  }

  Future<void> _fetchTreks() async {
    String baseUrl = defaultTargetPlatform == TargetPlatform.android
        ? 'http://10.0.2.2:3000'
        : 'http://localhost:3000';

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/treks'),
        headers: {
          'Authorization': 'Bearer ${widget.token}',
        },
      );

      if (response.statusCode == 200) {
        final treks = jsonDecode(response.body);
        setState(() {
          _treks = treks;
        });

        // Fetch groups for each trek
        for (var trek in treks) {
          await _fetchGroupsForTrek(trek['_id']);
        }

        setState(() {
          _isLoading = false;
        });
      } else {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Failed to load treks';
        });
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Error: $e';
      });
    }
  }

  Future<void> _fetchGroupsForTrek(String trekId) async {
    String baseUrl = defaultTargetPlatform == TargetPlatform.android
        ? 'http://10.0.2.2:3000'
        : 'http://localhost:3000';

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/groups/trek/$trekId'),
        headers: {
          'Authorization': 'Bearer ${widget.token}',
        },
      );

      if (response.statusCode == 200) {
        setState(() {
          _trekGroups[trekId] = jsonDecode(response.body);
        });
      } else if (response.statusCode == 403) {
        // User doesn't have approved booking, don't show groups for this trek
        setState(() {
          _trekGroups[trekId] = [];
        });
      }
    } catch (e) {
      // Ignore errors for individual treks
    }
  }

  Future<void> _joinGroup(String groupId, String groupName) async {
    String baseUrl = defaultTargetPlatform == TargetPlatform.android
        ? 'http://10.0.2.2:3000'
        : 'http://localhost:3000';

    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/groups/$groupId/join'),
        headers: {
          'Authorization': 'Bearer ${widget.token}',
        },
      );

      if (response.statusCode == 200) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Joined $groupName successfully!')),
          );
          _fetchTreks(); // Refresh to update group status
        }
      } else {
        final error = jsonDecode(response.body);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(error['message'] ?? 'Failed to join group'),
              backgroundColor: response.statusCode == 403 ? Colors.orange : Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  bool _isUserInGroup(Map<String, dynamic> group) {
    if (_currentUserId == null) return false;
    final members = group['members'] as List?;
    if (members == null) return false;
    return members.any((member) {
      final memberId = member is Map ? member['_id'] : member;
      return memberId.toString() == _currentUserId;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Browse Groups'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage.isNotEmpty
              ? Center(child: Text(_errorMessage))
              : RefreshIndicator(
                  onRefresh: _fetchTreks,
                  child: ListView.builder(
                    itemCount: _treks.length,
                    itemBuilder: (context, index) {
                      final trek = _treks[index];
                      final trekId = trek['_id'];
                      final groups = _trekGroups[trekId] ?? [];

                      if (groups.isEmpty) {
                        return const SizedBox.shrink();
                      }

                      return Card(
                        margin: const EdgeInsets.all(8.0),
                        child: ExpansionTile(
                          leading: const Icon(Icons.hiking, color: Colors.orange),
                          title: Text(trek['title'] ?? 'Untitled Trek'),
                          subtitle: Text('${groups.length} group(s) available'),
                          children: groups.map<Widget>((group) {
                            final members = group['members'] as List?;
                            final memberCount = members?.length ?? 0;
                            final maxMembers = group['maxMembers'] ?? 0;
                            final isFull = memberCount >= maxMembers;
                            final isMember = _isUserInGroup(group);

                            return ListTile(
                              leading: const Icon(Icons.group),
                              title: Text(group['name'] ?? 'Unnamed Group'),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Members: $memberCount/$maxMembers'),
                                  Text('Status: ${group['status'] ?? 'open'}'),
                                  if (group['guide'] != null)
                                    Text('Guide: ${group['guide']['username'] ?? 'N/A'}'),
                                ],
                              ),
                              trailing: isMember
                                  ? ElevatedButton.icon(
                                      icon: const Icon(Icons.chat),
                                      label: const Text('Open Chat'),
                                      onPressed: () {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (context) => ChatScreen(
                                              trekId: trekId,
                                              trekTitle: trek['title'] ?? 'Group Chat',
                                              token: widget.token,
                                              bookingId: '',
                                              trekCost: trek['cost'] ?? 0,
                                              groupId: group['_id'],
                                              groupName: group['name'],
                                            ),
                                          ),
                                        );
                                      },
                                    )
                                  : ElevatedButton(
                                      onPressed: isFull
                                          ? null
                                          : () => _joinGroup(group['_id'], group['name']),
                                      child: Text(isFull ? 'Full' : 'Join'),
                                    ),
                            );
                          }).toList(),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}

