import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'create_trek_screen.dart';
import 'login_screen.dart';
import 'chat_screen.dart';
import 'trek_details_screen.dart';
import 'sos_alerts_screen.dart';
import 'group_management_screen.dart';
import 'browse_groups_screen.dart';
import 'admin_approval_screen.dart';
import 'admin_trek_approval_screen.dart';
import 'my_bookings_screen.dart';

class HomeScreen extends StatefulWidget {
  final String token;
  final String role;

  const HomeScreen({super.key, required this.token, required this.role});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<dynamic> _treks = [];
  List<dynamic> _filteredTreks = [];
  bool _isLoading = true;
  String _errorMessage = '';
  String? _selectedFilter; // null = all, 'solo' = solo, 'group' = group

  @override
  void initState() {
    super.initState();
    _fetchTreks();
  }

  void _applyFilter() {
    if (_selectedFilter == null) {
      _filteredTreks = _treks;
    } else {
      _filteredTreks = _treks.where((trek) => trek['trekType'] == _selectedFilter).toList();
    }
  }

  void _setFilter(String? filter) {
    setState(() {
      _selectedFilter = filter;
      _applyFilter();
    });
  }

  Future<void> _fetchTreks() async {
    String baseUrl = 'http://localhost:3000';
    if (defaultTargetPlatform == TargetPlatform.android) {
      baseUrl = 'http://10.0.2.2:3000';
    }

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/treks'),
        headers: {
          'Authorization': 'Bearer ${widget.token}',
        },
      );
      if (response.statusCode == 200) {
        setState(() {
          _treks = jsonDecode(response.body);
          _applyFilter();
          _isLoading = false;
        });
      } else {
        // Handle error
        setState(() {
          _isLoading = false;
          _errorMessage = 'Failed to load treks: ${response.statusCode}';
        });
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Error: $e';
      });
    }
  }

  Future<Map<String, dynamic>?> _getExistingBooking(String trekId) async {
    String baseUrl = 'http://localhost:3000';
    if (defaultTargetPlatform == TargetPlatform.android) {
      baseUrl = 'http://10.0.2.2:3000';
    }

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/bookings/my'),
        headers: {
          'Authorization': 'Bearer ${widget.token}',
        },
      );

      if (response.statusCode == 200) {
        final bookings = jsonDecode(response.body) as List;
        final existingBooking = bookings.firstWhere(
          (b) => b['trek']['_id'] == trekId,
          orElse: () => null,
        );
        return existingBooking;
      }
    } catch (e) {
      // Ignore errors
    }
    return null;
  }

  Future<void> _openChatForTrek(String trekId, Map<String, dynamic> trek, Map<String, dynamic>? booking) async {
    String baseUrl = 'http://localhost:3000';
    if (defaultTargetPlatform == TargetPlatform.android) {
      baseUrl = 'http://10.0.2.2:3000';
    }

    final trekType = trek['trekType'] ?? 'group';
    
    if (trekType == 'solo') {
      // Open solo chat directly
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ChatScreen(
            trekId: trekId,
            trekTitle: trek['title'],
            token: widget.token,
            bookingId: booking?['_id'] ?? '',
            trekCost: trek['cost'],
            isSolo: true,
          ),
        ),
      );
    } else {
      // For group treks, fetch groups and open chat
      try {
        final response = await http.get(
          Uri.parse('$baseUrl/api/groups/trek/$trekId'),
          headers: {
            'Authorization': 'Bearer ${widget.token}',
          },
        );

        if (response.statusCode == 200) {
          final groups = jsonDecode(response.body) as List;
          if (groups.isNotEmpty) {
            // Find group where user is a member, or use first group
            Map<String, dynamic>? userGroup;
            
            // Try to find user's group
            for (var group in groups) {
              final members = group['members'] as List?;
              if (members != null && members.isNotEmpty) {
                userGroup = group;
                break;
              }
            }
            
            if (userGroup == null && groups.isNotEmpty) {
              userGroup = groups[0];
            }

            if (userGroup != null && mounted) {
              final groupId = userGroup['_id'] as String?;
              final groupName = userGroup['name'] as String?;
              if (groupId != null && groupName != null) {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => ChatScreen(
                      trekId: trekId,
                      trekTitle: trek['title'],
                      token: widget.token,
                      bookingId: booking?['_id'] ?? '',
                      trekCost: trek['cost'],
                      groupId: groupId,
                      groupName: groupName,
                    ),
                  ),
                );
              }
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
    }
  }

  Future<void> _bookTrek(String trekId, Map<String, dynamic> trek) async {
    // Check if user already has an approved booking for this trek
    final existingBooking = await _getExistingBooking(trekId);
    
    if (existingBooking != null) {
      final isApproved = existingBooking['adminApproval'] == 'approved' && 
                         existingBooking['status'] == 'confirmed';
      
      if (isApproved) {
        // Open chat directly without showing message
        await _openChatForTrek(trekId, trek, existingBooking);
        return;
      }
    }

    String baseUrl = 'http://localhost:3000';
    if (defaultTargetPlatform == TargetPlatform.android) {
      baseUrl = 'http://10.0.2.2:3000';
    }

    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/bookings'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${widget.token}',
        },
        body: jsonEncode({'trekId': trekId}),
      );

      if (response.statusCode == 201) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Request sent! Waiting for guide approval...'),
              duration: Duration(seconds: 3),
            ),
          );
          _fetchTreks(); // Refresh to show updated status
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFE67E22).withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.hiking,
                color: Color(0xFFE67E22),
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'Sahara Treks',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          if (widget.role == 'user') ...[
            Container(
              margin: const EdgeInsets.only(right: 4),
              decoration: BoxDecoration(
                color: _selectedFilter == 'solo'
                    ? const Color(0xFF3498DB).withOpacity(0.1)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
              ),
              child: IconButton(
                icon: Icon(
                  Icons.person,
                  color: _selectedFilter == 'solo'
                      ? const Color(0xFF3498DB)
                      : Colors.grey[600],
                  size: 22,
                ),
                tooltip: 'Solo Treks',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: () => _setFilter(_selectedFilter == 'solo' ? null : 'solo'),
              ),
            ),
            Container(
              margin: const EdgeInsets.only(right: 4),
              decoration: BoxDecoration(
                color: _selectedFilter == 'group'
                    ? const Color(0xFFE67E22).withOpacity(0.1)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
              ),
              child: IconButton(
                icon: Icon(
                  Icons.group,
                  color: _selectedFilter == 'group'
                      ? const Color(0xFFE67E22)
                      : Colors.grey[600],
                  size: 22,
                ),
                tooltip: 'Group Treks',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: () => _setFilter(_selectedFilter == 'group' ? null : 'group'),
              ),
            ),
          ],
          IconButton(
            icon: Icon(Icons.logout, color: Colors.grey[700], size: 22),
            tooltip: 'Logout',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            onPressed: () {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (context) => const LoginScreen()),
              );
            },
          ),
        ],
      ),
      drawer: _buildDrawer(),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage.isNotEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(_errorMessage, style: const TextStyle(color: Colors.red)),
                      const SizedBox(height: 20),
                      ElevatedButton(
                        onPressed: _fetchTreks,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              : _filteredTreks.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              color: Colors.grey[100],
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.explore,
                              size: 64,
                              color: Colors.grey[400],
                            ),
                          ),
                          const SizedBox(height: 24),
                          Text(
                            _selectedFilter == null
                                ? 'No treks available yet'
                                : 'No ${_selectedFilter} treks available',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: Colors.grey[700],
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _selectedFilter == null
                                ? 'Guides can create treks using the + button'
                                : 'Check back later for new ${_selectedFilter} treks',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: _filteredTreks.length,
              itemBuilder: (context, index) {
                final trek = _filteredTreks[index];
                final trekType = trek['trekType'] ?? 'group';
                final thumbnail = trek['thumbnail'] as String?;
                return Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Card(
                    elevation: 3,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: InkWell(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => TrekDetailsScreen(
                              trek: trek,
                              token: widget.token,
                              userRole: widget.role,
                            ),
                          ),
                        ).then((refresh) {
                          if (refresh == true) _fetchTreks();
                        });
                      },
                      borderRadius: BorderRadius.circular(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (thumbnail != null && thumbnail.isNotEmpty)
                            ClipRRect(
                              borderRadius: const BorderRadius.only(
                                topLeft: Radius.circular(16),
                                topRight: Radius.circular(16),
                              ),
                              child: Image.memory(
                                base64Decode(thumbnail.split(',').last),
                                width: double.infinity,
                                height: 160,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Container(
                                  height: 160,
                                  color: Colors.grey[200],
                                  alignment: Alignment.center,
                                  child: const Icon(Icons.image_not_supported),
                                ),
                              ),
                            ),
                          Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: trekType == 'solo'
                                            ? const Color(0xFF3498DB).withOpacity(0.1)
                                            : const Color(0xFFE67E22).withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Icon(
                                        trekType == 'solo' ? Icons.person : Icons.group,
                                        color: trekType == 'solo' ? const Color(0xFF3498DB) : const Color(0xFFE67E22),
                                        size: 24,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            trek['title'] ?? 'Untitled Trek',
                                            style: const TextStyle(
                                              fontSize: 18,
                                              fontWeight: FontWeight.bold,
                                              color: Color(0xFF2C3E50),
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Row(
                                            children: [
                                              Icon(
                                                Icons.location_on,
                                                size: 14,
                                                color: Colors.grey[600],
                                              ),
                                              const SizedBox(width: 4),
                                              Expanded(
                                                child: Text(
                                                  '${trek['locationStart'] ?? 'N/A'} → ${trek['locationEnd'] ?? 'N/A'}',
                                                  style: TextStyle(
                                                    fontSize: 13,
                                                    color: Colors.grey[700],
                                                  ),
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                      decoration: BoxDecoration(
                                        color: trekType == 'solo'
                                            ? const Color(0xFF3498DB).withOpacity(0.15)
                                            : const Color(0xFFE67E22).withOpacity(0.15),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Text(
                                        trekType.toUpperCase(),
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                          color: trekType == 'solo' ? const Color(0xFF3498DB) : const Color(0xFFE67E22),
                                          letterSpacing: 0.5,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(Icons.attach_money, size: 18, color: Colors.grey[700]),
                                        const SizedBox(width: 4),
                                        Text(
                                          '\$${trek['cost'] ?? 0}',
                                          style: const TextStyle(
                                            fontSize: 20,
                                            fontWeight: FontWeight.bold,
                                            color: Color(0xFFE67E22),
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (widget.role == 'user')
                                      ElevatedButton.icon(
                                        icon: const Icon(Icons.bookmark_add, size: 18),
                                        label: const Text('Book'),
                                        onPressed: () => _bookTrek(trek['_id'], trek),
                                        style: ElevatedButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                        ),
                                      )
                                    else if (widget.role == 'guide' || widget.role == 'admin')
                                      IconButton(
                                        icon: Icon(
                                          trekType == 'solo' ? Icons.person : Icons.chat,
                                          color: const Color(0xFFE67E22),
                                        ),
                                        tooltip: trekType == 'solo' ? 'Solo Chat' : 'Open Group Chat',
                                        onPressed: () {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (context) => ChatScreen(
                                                trekId: trek['_id'],
                                                trekTitle: trek['title'],
                                                token: widget.token,
                                                bookingId: '',
                                                trekCost: trek['cost'],
                                                isSolo: trekType == 'solo',
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
      floatingActionButton: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          if (widget.role == 'user')
            FloatingActionButton(
              heroTag: 'sos',
              backgroundColor: Colors.red,
              onPressed: _sendSOS,
              child: const Icon(Icons.sos, color: Colors.white),
            ),
          const SizedBox(height: 10),
          if (widget.role == 'guide' || widget.role == 'admin')
            FloatingActionButton(
              heroTag: 'add',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => CreateTrekScreen(token: widget.token, role: widget.role),
                  ),
                ).then((_) => _fetchTreks());
              },
              child: const Icon(Icons.add),
            ),
        ],
      ),
    );
  }

  Future<void> _sendSOS() async {
    String baseUrl = 'http://localhost:3000';
    if (defaultTargetPlatform == TargetPlatform.android) {
      baseUrl = 'http://10.0.2.2:3000';
    }

    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/sos'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${widget.token}',
        },
        body: jsonEncode({'lat': 27.7172, 'lng': 85.3240}), // Mock Kathmandu location
      );

      if (response.statusCode == 201) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('SOS SENT!'),
            content: const Text('Emergency alert sent to guides and admins.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))
            ],
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to send SOS: ${response.body}')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  Widget _buildDrawer() {
    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          DrawerHeader(
            decoration: BoxDecoration(
              color: Colors.orange,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                const Icon(Icons.hiking, size: 50, color: Colors.white),
                const SizedBox(height: 10),
                const Text(
                  'Sahara',
                  style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
                ),
                Text(
                  widget.role.toUpperCase(),
                  style: const TextStyle(color: Colors.white70, fontSize: 14),
                ),
              ],
            ),
          ),
          ListTile(
            leading: const Icon(Icons.home),
            title: const Text('Home'),
            onTap: () => Navigator.pop(context),
          ),
          if (widget.role == 'guide')
            ListTile(
              leading: const Icon(Icons.group, color: Colors.orange),
              title: const Text('Group Management'),
              subtitle: const Text('Create and manage groups'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => GroupManagementScreen(
                      token: widget.token,
                      role: widget.role,
                    ),
                  ),
                );
              },
            ),
          if (widget.role == 'user')
            ListTile(
              leading: const Icon(Icons.bookmark, color: Colors.blue),
              title: const Text('My Bookings'),
              subtitle: const Text('View your bookings'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => MyBookingsScreen(token: widget.token),
                  ),
                );
              },
            ),
          if (widget.role == 'user')
            ListTile(
              leading: const Icon(Icons.group, color: Colors.orange),
              title: const Text('Browse Groups'),
              subtitle: const Text('Join trek groups'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => BrowseGroupsScreen(
                      token: widget.token,
                    ),
                  ),
                );
              },
            ),
          if (widget.role == 'guide')
            ListTile(
              leading: const Icon(Icons.pending_actions, color: Colors.orange),
              title: const Text('Pending Bookings'),
              subtitle: const Text('Approve booking requests'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => AdminApprovalScreen(token: widget.token),
                  ),
                );
              },
            ),
          if (widget.role == 'admin')
            ListTile(
              leading: const Icon(Icons.fact_check, color: Colors.blue),
              title: const Text('Trek Requests'),
              subtitle: const Text('Approve treks submitted by guides'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => AdminTrekApprovalScreen(token: widget.token),
                  ),
                );
              },
            ),
          if (widget.role == 'admin')
            ListTile(
              leading: const Icon(Icons.warning, color: Colors.red),
              title: const Text('SOS Alerts'),
              subtitle: const Text('Emergency notifications'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => SOSAlertsScreen(token: widget.token, userRole: widget.role),
                  ),
                );
              },
            ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.logout, color: Colors.grey),
            title: const Text('Logout'),
            onTap: () {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (context) => const LoginScreen()),
              );
            },
          ),
        ],
      ),
    );
  }
}
