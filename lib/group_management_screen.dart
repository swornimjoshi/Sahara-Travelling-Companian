import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'chat_screen.dart';

class GroupManagementScreen extends StatefulWidget {
  final String token;
  final String role;

  const GroupManagementScreen({super.key, required this.token, required this.role});

  @override
  State<GroupManagementScreen> createState() => _GroupManagementScreenState();
}

class _GroupManagementScreenState extends State<GroupManagementScreen> {
  List<dynamic> _groups = [];
  List<dynamic> _treks = [];
  bool _isLoading = true;
  String _errorMessage = '';

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  Future<void> _fetchData() async {
    String baseUrl = defaultTargetPlatform == TargetPlatform.android
        ? 'http://10.0.2.2:3000'
        : 'http://localhost:3000';

    try {
      // Fetch groups for guide
      final groupsResponse = await http.get(
        Uri.parse('$baseUrl/api/groups/guide'),
        headers: {
          'Authorization': 'Bearer ${widget.token}',
        },
      );

      if (groupsResponse.statusCode == 200) {
        setState(() {
          _groups = jsonDecode(groupsResponse.body);
        });
      }

      // Fetch treks assigned to guide
      final treksResponse = await http.get(
        Uri.parse('$baseUrl/api/treks'),
        headers: {
          'Authorization': 'Bearer ${widget.token}',
        },
      );

      if (treksResponse.statusCode == 200) {
        setState(() {
          _treks = jsonDecode(treksResponse.body);
          _isLoading = false;
        });
      } else {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Failed to load data';
        });
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Error: $e';
      });
    }
  }

  Future<void> _createGroup(String trekId, String trekTitle) async {
    final nameController = TextEditingController();
    final maxMembersController = TextEditingController();

    final result = await showDialog<Map<String, String>>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Create Group'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Trek: $trekTitle'),
            const SizedBox(height: 16),
            TextField(
              controller: nameController,
              decoration: const InputDecoration(
                labelText: 'Group Name',
                hintText: 'e.g., Group A, Morning Group',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: maxMembersController,
              decoration: const InputDecoration(
                labelText: 'Max Members',
                hintText: '10',
              ),
              keyboardType: TextInputType.number,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (nameController.text.isNotEmpty && maxMembersController.text.isNotEmpty) {
                Navigator.pop(ctx, {
                  'name': nameController.text,
                  'maxMembers': maxMembersController.text,
                });
              }
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );

    if (result != null) {
      String baseUrl = defaultTargetPlatform == TargetPlatform.android
          ? 'http://10.0.2.2:3000'
          : 'http://localhost:3000';

      try {
        final response = await http.post(
          Uri.parse('$baseUrl/api/groups'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer ${widget.token}',
          },
          body: jsonEncode({
            'name': result['name'],
            'trekId': trekId,
            'maxMembers': int.parse(result['maxMembers']!),
          }),
        );

        if (response.statusCode == 201) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Group created successfully!')),
            );
            _fetchData();
          }
        } else {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Failed: ${response.body}')),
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
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Group Management'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'My Groups', icon: Icon(Icons.group)),
              Tab(text: 'My Treks', icon: Icon(Icons.hiking)),
            ],
          ),
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _errorMessage.isNotEmpty
                ? Center(child: Text(_errorMessage))
                : TabBarView(
                    children: [
                      // Groups Tab
                      _groups.isEmpty
                          ? const Center(child: Text('No groups created yet'))
                          : RefreshIndicator(
                              onRefresh: _fetchData,
                              child: ListView.builder(
                                itemCount: _groups.length,
                                itemBuilder: (context, index) {
                                  final group = _groups[index];
                                  final trek = group['trek'];
                                  final members = group['members'] as List?;
                                  final memberCount = members?.length ?? 0;
                                  final maxMembers = group['maxMembers'] ?? 0;

                                  return Card(
                                    margin: const EdgeInsets.all(8.0),
                                    child: ListTile(
                                      leading: const Icon(Icons.group, color: Colors.orange),
                                      title: Text(group['name'] ?? 'Unnamed Group'),
                                      subtitle: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text('Trek: ${trek['title'] ?? 'N/A'}'),
                                          Text('Members: $memberCount/$maxMembers'),
                                          Text('Status: ${group['status'] ?? 'open'}'),
                                        ],
                                      ),
                                      trailing: IconButton(
                                        icon: const Icon(Icons.chat),
                                        onPressed: () {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (context) => ChatScreen(
                                                trekId: trek['_id'],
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
                                      ),
                                      onTap: () {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (context) => ChatScreen(
                                              trekId: trek['_id'],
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
                                    ),
                                  );
                                },
                              ),
                            ),
                      // Treks Tab
                      _treks.isEmpty
                          ? const Center(child: Text('No treks assigned'))
                          : RefreshIndicator(
                              onRefresh: _fetchData,
                              child: ListView.builder(
                                itemCount: _treks.length,
                                itemBuilder: (context, index) {
                                  final trek = _treks[index];
                                  final trekId = trek['_id'];
                                  final trekTitle = trek['title'] ?? 'Untitled Trek';

                                  // Check if groups exist for this trek
                                  final existingGroups = _groups.where((g) => g['trek']['_id'] == trekId).toList();

                                  return Card(
                                    margin: const EdgeInsets.all(8.0),
                                    child: ListTile(
                                      leading: const Icon(Icons.hiking, color: Colors.orange),
                                      title: Text(trekTitle),
                                      subtitle: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text('${trek['locationStart']} → ${trek['locationEnd']}'),
                                          Text('Groups: ${existingGroups.length}'),
                                        ],
                                      ),
                                      trailing: ElevatedButton.icon(
                                        icon: const Icon(Icons.add),
                                        label: const Text('Create Group'),
                                        onPressed: () => _createGroup(trekId, trekTitle),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                    ],
                  ),
      ),
    );
  }
}




