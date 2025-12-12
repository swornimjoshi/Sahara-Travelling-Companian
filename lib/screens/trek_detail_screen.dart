import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:typed_data';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import 'RequestGuideScreen.dart';
import '../chat_screen.dart';

class TrekDetailScreen extends StatefulWidget {
  static const routeName = '/trek-detail';

  const TrekDetailScreen({super.key});

  @override
  _TrekDetailScreenState createState() => _TrekDetailScreenState();
}

class _TrekDetailScreenState extends State<TrekDetailScreen> {
  bool _isLoading = false;
  bool _isJoining = false;
  Map<String, dynamic>? _trek;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args != null && args is Map<String, dynamic>) {
      _trek = args;
    }
  }

  Future<Map<String, dynamic>?> _getExistingBooking(String trekId) async {
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final response = await http.get(
        Uri.parse('http://10.0.2.2:3000/api/bookings/my'),
        headers: {
          'Authorization': 'Bearer ${authProvider.token}',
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
    final trekType = trek['trekType'] ?? 'group';
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    
    if (trekType == 'solo') {
      // Open solo chat directly
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ChatScreen(
            trekId: trekId,
            trekTitle: trek['title'],
            token: authProvider.token ?? '',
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
          Uri.parse('http://10.0.2.2:3000/api/groups/trek/$trekId'),
          headers: {
            'Authorization': 'Bearer ${authProvider.token}',
          },
        );

        if (response.statusCode == 200) {
          final groups = jsonDecode(response.body) as List;
          if (groups.isNotEmpty) {
            // Find group where user is a member, or use first group
            Map<String, dynamic>? userGroup;
            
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
                      token: authProvider.token ?? '',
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

  Future<void> _joinTrek() async {
    if (_trek == null) return;
    
    // Check if user already has an approved booking for this trek
    final existingBooking = await _getExistingBooking(_trek!['_id']);
    
    if (existingBooking != null) {
      final isApproved = existingBooking['adminApproval'] == 'approved' && 
                         existingBooking['status'] == 'confirmed';
      
      if (isApproved) {
        // Open chat directly without showing message
        await _openChatForTrek(_trek!['_id'], _trek!, existingBooking);
        return;
      }
    }

    setState(() {
      _isJoining = true;
    });

    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final response = await http.post(
        Uri.parse('http://10.0.2.2:3000/api/bookings'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${authProvider.token}',
        },
        body: jsonEncode({
          'trekId': _trek!['_id'],
        }),
      );

      if (mounted) {
        if (response.statusCode == 201) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Request sent! Waiting for guide approval...'),
              backgroundColor: Colors.green,
            ),
          );
          Navigator.of(context).pop();
        } else {
          final error = jsonDecode(response.body)['message'] ?? 'Failed to join trek';
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(error),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isJoining = false;
        });
      }
    }
  }

  void _requestGuide() {
    if (_trek == null) return;
    
    Navigator.pushNamed(
      context,
      RequestGuideScreen.routeName,
      arguments: _trek!['_id'],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_trek == null) {
      return const Scaffold(
        body: Center(child: Text('Trek not found')),
      );
    }

    final date = DateTime.parse(_trek!['date']);
    final formattedDate = DateFormat('EEEE, MMMM d, y').format(date);
    final authProvider = context.watch<AuthProvider>();
    final isAdmin = authProvider.user?.role == 'admin';
    final hasGuide = _trek!['guide'] != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(_trek!['title']),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Trek Thumbnail Image
            _buildThumbnailImage(_trek!['thumbnail']),
            const SizedBox(height: 20),
            
            // Trek Title and Date
            Text(
              _trek!['title'],
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            
            // Date and Location
            Row(
              children: [
                const Icon(Icons.calendar_today, size: 16, color: Colors.grey),
                const SizedBox(width: 8),
                Text(
                  formattedDate,
                  style: const TextStyle(color: Colors.grey),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.location_on, size: 16, color: Colors.grey),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${_trek!['locationStart']} to ${_trek!['locationEnd']}',
                    style: const TextStyle(color: Colors.grey),
                  ),
                ),
              ],
            ),
            
            const Divider(height: 40),
            
            // Guide Information
            const Text(
              'Guide Information',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            
            if (hasGuide)
              ListTile(
                leading: CircleAvatar(
                  child: Text(
                    _trek!['guide']?['username']?[0] ?? 'G',
                    style: const TextStyle(color: Colors.white),
                  ),
                  backgroundColor: Theme.of(context).colorScheme.primary,
                ),
                title: Text(_trek!['guide']?['username'] ?? 'Guide'),
                subtitle: Text(_trek!['guide']?['email'] ?? ''),
              )
            else
              const Text('No guide assigned yet'),
            
            const SizedBox(height: 20),
            
            // Trek Description
            const Text(
              'Description',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(_trek!['description'] ?? 'No description provided'),
            
            const SizedBox(height: 20),
            
            // Trek Details
            const Text(
              'Trek Details',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            
            _buildDetailRow('Difficulty', 'Moderate'),
            _buildDetailRow('Duration', '2 days'),
            _buildDetailRow('Max Altitude', '3,200m'),
            _buildDetailRow('Best Season', 'Spring, Autumn'),
            
            const SizedBox(height: 40),
          ],
        ),
      ),
      bottomNavigationBar: _buildBottomBar(isAdmin, hasGuide),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(color: Colors.grey),
          ),
          Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }

  Widget _buildThumbnailImage(String? thumbnailBase64) {
    if (thumbnailBase64 == null || thumbnailBase64.isEmpty) {
      return Container(
        height: 200,
        width: double.infinity,
        decoration: BoxDecoration(
          color: Colors.grey[200],
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.landscape, size: 64, color: Colors.grey),
            SizedBox(height: 8),
            Text('No image available', style: TextStyle(color: Colors.grey)),
          ],
        ),
      );
    }

    try {
      // Remove data:image/jpeg;base64, prefix if present
      final base64String = thumbnailBase64.contains(',')
          ? thumbnailBase64.split(',')[1]
          : thumbnailBase64;
      
      final Uint8List bytes = base64Decode(base64String);
      
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.memory(
          bytes,
          height: 200,
          width: double.infinity,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            return Container(
              height: 200,
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.grey[200],
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.broken_image, size: 64, color: Colors.grey),
                  SizedBox(height: 8),
                  Text('Failed to load image', style: TextStyle(color: Colors.grey)),
                ],
              ),
            );
          },
        ),
      );
    } catch (e) {
      return Container(
        height: 200,
        width: double.infinity,
        decoration: BoxDecoration(
          color: Colors.grey[200],
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.broken_image, size: 64, color: Colors.grey),
            SizedBox(height: 8),
            Text('Failed to load image', style: TextStyle(color: Colors.grey)),
          ],
        ),
      );
    }
  }

  Widget _buildBottomBar(bool isAdmin, bool hasGuide) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            spreadRadius: 1,
            blurRadius: 5,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        children: [
          // Price
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Price',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey,
                  ),
                ),
                Text(
                  '\$${_trek!['cost'] ?? '0'}',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          
          // Action Button
          Expanded(
            flex: 2,
            child: isAdmin
                ? ElevatedButton(
                    onPressed: !hasGuide ? _requestGuide : null,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          )
                        : Text(hasGuide ? 'Guide Assigned' : 'Assign Guide'),
                  )
                : ElevatedButton(
                    onPressed: _isJoining ? null : _joinTrek,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: _isJoining
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          )
                        : const Text('Join Trek'),
                  ),
          ),
        ],
      ),
    );
  }
}
