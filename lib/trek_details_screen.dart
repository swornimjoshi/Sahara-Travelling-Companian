import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'chat_screen.dart';
import 'widgets/trek_map_widget.dart';

class TrekDetailsScreen extends StatefulWidget {
  final Map<String, dynamic> trek;
  final String token;
  final String userRole;

  const TrekDetailsScreen({
    super.key,
    required this.trek,
    required this.token,
    required this.userRole,
  });

  @override
  State<TrekDetailsScreen> createState() => _TrekDetailsScreenState();
}

class _TrekDetailsScreenState extends State<TrekDetailsScreen> {
  List<dynamic> _bookings = [];
  List<dynamic> _groups = [];
  String? _currentUserId;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchCurrentUser();
    if (widget.userRole == 'guide' || widget.userRole == 'admin') {
      _fetchBookings();
    } else {
      _fetchGroups();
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

  Future<void> _fetchGroups() async {
    String baseUrl = defaultTargetPlatform == TargetPlatform.android
        ? 'http://10.0.2.2:3000'
        : 'http://localhost:3000';

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/groups/trek/${widget.trek['_id']}'),
        headers: {'Authorization': 'Bearer ${widget.token}'},
      );

      if (response.statusCode == 200) {
        setState(() {
          _groups = jsonDecode(response.body);
          _isLoading = false;
        });
      } else {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _fetchBookings() async {
    String baseUrl = defaultTargetPlatform == TargetPlatform.android
        ? 'http://10.0.2.2:3000'
        : 'http://localhost:3000';

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/treks/${widget.trek['_id']}/bookings'),
        headers: {'Authorization': 'Bearer ${widget.token}'},
      );

      if (response.statusCode == 200) {
        setState(() {
          _bookings = jsonDecode(response.body);
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _updateTrekStatus(String status) async {
    String baseUrl = defaultTargetPlatform == TargetPlatform.android
        ? 'http://10.0.2.2:3000'
        : 'http://localhost:3000';

    try {
      final response = await http.put(
        Uri.parse('$baseUrl/api/treks/${widget.trek['_id']}/status'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${widget.token}',
        },
        body: jsonEncode({'status': status}),
      );

      if (response.statusCode == 200) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Trek status updated to: $status')),
          );
          Navigator.pop(context, true); // Return true to refresh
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
        title: Text(widget.trek['title']),
        actions: [
          if (widget.userRole == 'guide' || widget.userRole == 'admin')
            IconButton(
              icon: const Icon(Icons.chat),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => ChatScreen(
                      trekId: widget.trek['_id'],
                      trekTitle: widget.trek['title'],
                      token: widget.token,
                      bookingId: '',
                      trekCost: widget.trek['cost'],
                    ),
                  ),
                );
              },
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildInfoCard(),
            const SizedBox(height: 20),
            _buildMapSection(),
            const SizedBox(height: 20),
            if (widget.userRole == 'guide' || widget.userRole == 'admin')
              _buildStatusSection(),
            const SizedBox(height: 20),
            if (widget.userRole == 'guide' || widget.userRole == 'admin')
              _buildBookingsSection(),
            if (widget.userRole == 'user')
              _buildGroupsSection(),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Description', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(widget.trek['description'] ?? 'No description'),
            const Divider(height: 30),
            _buildInfoRow('Route', '${widget.trek['locationStart']} → ${widget.trek['locationEnd']}'),
            _buildInfoRow('Cost', '\$${widget.trek['cost']}'),
            _buildInfoRow('Max Members', '${widget.trek['maxMembers']}'),
            _buildInfoRow('Status', widget.trek['status'].toUpperCase()),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
          Text(value),
        ],
      ),
    );
  }

  Widget _buildStatusSection() {
    final currentStatus = widget.trek['status']?.toString().toLowerCase() ?? 'upcoming';
    
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Update Trek Status', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: currentStatus == 'upcoming'
                        ? null
                        : () => _updateTrekStatus('upcoming'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: currentStatus == 'upcoming' 
                          ? Colors.grey[300] 
                          : Colors.grey[200],
                      foregroundColor: currentStatus == 'upcoming' 
                          ? Colors.white 
                          : Colors.black87,
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                    ),
                    child: const Text(
                      'Upcoming',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    onPressed: currentStatus == 'ongoing'
                        ? null
                        : () => _updateTrekStatus('ongoing'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: currentStatus == 'ongoing' 
                          ? Colors.blue 
                          : Colors.blue[200],
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                    ),
                    child: const Text(
                      'Ongoing',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    onPressed: currentStatus == 'completed'
                        ? null
                        : () => _updateTrekStatus('completed'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: currentStatus == 'completed' 
                          ? Colors.green 
                          : Colors.green[200],
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                    ),
                    child: const Text(
                      'Completed',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBookingsSection() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Bookings & Payments', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 10),
            _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _bookings.isEmpty
                    ? const Text('No bookings yet')
                    : ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _bookings.length,
                        itemBuilder: (context, index) {
                          final booking = _bookings[index];
                          final isPaid = booking['paymentStatus'] == 'paid';
                          return ListTile(
                            leading: Icon(
                              isPaid ? Icons.check_circle : Icons.pending,
                              color: isPaid ? Colors.green : Colors.orange,
                            ),
                            title: Text(booking['user']['username']),
                            subtitle: Text(booking['user']['email']),
                            trailing: Chip(
                              label: Text(
                                isPaid ? 'PAID' : 'PENDING',
                                style: TextStyle(
                                  color: isPaid ? Colors.green : Colors.orange,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              backgroundColor: isPaid ? Colors.green[50] : Colors.orange[50],
                            ),
                          );
                        },
                      ),
          ],
        ),
      ),
    );
  }

  Widget _buildGroupsSection() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Available Groups', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 10),
            _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _groups.isEmpty
                    ? const Text('No groups available yet')
                    : ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _groups.length,
                        itemBuilder: (context, index) {
                          final group = _groups[index];
                          final members = group['members'] as List?;
                          final memberCount = members?.length ?? 0;
                          final maxMembers = group['maxMembers'] ?? 0;
                          final isFull = memberCount >= maxMembers;
                          final isMember = _currentUserId != null && members != null &&
                              members.any((m) {
                                final memberId = m is Map ? m['_id'] : m;
                                return memberId.toString() == _currentUserId;
                              });

                          return ListTile(
                            leading: const Icon(Icons.group, color: Colors.orange),
                            title: Text(group['name'] ?? 'Unnamed Group'),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Members: $memberCount/$maxMembers'),
                                if (group['guide'] != null)
                                  Text('Guide: ${group['guide']['username'] ?? 'N/A'}'),
                              ],
                            ),
                            trailing: isMember
                                ? ElevatedButton.icon(
                                    icon: const Icon(Icons.chat),
                                    label: const Text('Chat'),
                                    onPressed: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (context) => ChatScreen(
                                            trekId: widget.trek['_id'],
                                            trekTitle: widget.trek['title'],
                                            token: widget.token,
                                            bookingId: '',
                                            trekCost: widget.trek['cost'] ?? 0,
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
                        },
                      ),
          ],
        ),
      ),
    );
  }

  Future<void> _joinGroup(String groupId, String groupName) async {
    String baseUrl = defaultTargetPlatform == TargetPlatform.android
        ? 'http://10.0.2.2:3000'
        : 'http://localhost:3000';

    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/groups/$groupId/join'),
        headers: {'Authorization': 'Bearer ${widget.token}'},
      );

      if (response.statusCode == 200) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Joined $groupName successfully!')),
          );
          _fetchGroups();
        }
      } else {
        final error = jsonDecode(response.body);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(error['message'] ?? 'Failed to join group')),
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

  Widget _buildMapSection() {
    final thumbnail = widget.trek['thumbnail'] as String?;
    // If thumbnail exists, show it instead of map
    if (thumbnail != null && thumbnail.isNotEmpty) {
      return Card(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.memory(
            base64Decode(thumbnail.split(',').last),
            width: double.infinity,
            height: 220,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Container(
              height: 220,
              color: Colors.grey[200],
              alignment: Alignment.center,
              child: const Icon(Icons.image_not_supported),
            ),
          ),
        ),
      );
    }

    // Fallback: map
    final startCoords = widget.trek['startCoords'] ?? {'lat': 27.7172, 'lng': 85.3240};
    final endCoords = widget.trek['endCoords'] ?? {'lat': 27.7072, 'lng': 85.3340};

    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Trek Route', style: Theme.of(context).textTheme.titleLarge),
                TextButton.icon(
                  icon: const Icon(Icons.fullscreen),
                  label: const Text('Full Screen'),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => Scaffold(
                          appBar: AppBar(title: const Text('Trek Route Map')),
                          body: TrekMapWidget(
                            startLat: startCoords['lat'].toDouble(),
                            startLng: startCoords['lng'].toDouble(),
                            endLat: endCoords['lat'].toDouble(),
                            endLng: endCoords['lng'].toDouble(),
                            fullScreen: true,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          SizedBox(
            height: 250,
            child: TrekMapWidget(
              startLat: startCoords['lat'].toDouble(),
              startLng: startCoords['lng'].toDouble(),
              endLat: endCoords['lat'].toDouble(),
              endLng: endCoords['lng'].toDouble(),
            ),
          ),
        ],
      ),
    );
  }
}
