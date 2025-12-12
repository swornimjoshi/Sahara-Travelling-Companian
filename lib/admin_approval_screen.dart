import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class AdminApprovalScreen extends StatefulWidget {
  final String token;

  const AdminApprovalScreen({super.key, required this.token});

  @override
  State<AdminApprovalScreen> createState() => _AdminApprovalScreenState();
}

class _AdminApprovalScreenState extends State<AdminApprovalScreen> {
  List<dynamic> _pendingBookings = [];
  bool _isLoading = true;
  String _errorMessage = '';

  @override
  void initState() {
    super.initState();
    _fetchPendingBookings();
  }

  Future<void> _fetchPendingBookings() async {
    String baseUrl = defaultTargetPlatform == TargetPlatform.android
        ? 'http://10.0.2.2:3000'
        : 'http://localhost:3000';

    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/bookings/pending'),
        headers: {
          'Authorization': 'Bearer ${widget.token}',
        },
      );

      print('Pending bookings response status: ${response.statusCode}');
      print('Pending bookings response body: ${response.body}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final bookings = data is List ? data : [];
        print('Found ${bookings.length} pending bookings');
        
        setState(() {
          _pendingBookings = bookings;
          _isLoading = false;
        });
      } else {
        final errorBody = jsonDecode(response.body);
        print('Error response: $errorBody');
        setState(() {
          _isLoading = false;
          _errorMessage = errorBody['message'] ?? 'Failed to load pending bookings (Status: ${response.statusCode})';
        });
      }
    } catch (e, stackTrace) {
      print('Exception fetching pending bookings: $e');
      print('Stack trace: $stackTrace');
      setState(() {
        _isLoading = false;
        _errorMessage = 'Error: $e';
      });
    }
  }

  Future<void> _updateApproval(String bookingId, String approval) async {
    String baseUrl = defaultTargetPlatform == TargetPlatform.android
        ? 'http://10.0.2.2:3000'
        : 'http://localhost:3000';

    try {
      final response = await http.put(
        Uri.parse('$baseUrl/api/bookings/$bookingId/approval'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${widget.token}',
        },
        body: jsonEncode({'approval': approval}),
      );

      if (response.statusCode == 200) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                approval == 'approved' 
                    ? 'Booking approved! User has been added to a group.' 
                    : 'Booking rejected',
              ),
              backgroundColor: approval == 'approved' ? Colors.green : Colors.red,
              duration: const Duration(seconds: 3),
            ),
          );
          _fetchPendingBookings();
        }
      } else {
        final error = jsonDecode(response.body);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(error['message'] ?? 'Failed to update approval')),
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
        title: const Text('Pending Group Requests'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage.isNotEmpty
              ? Center(child: Text(_errorMessage))
              : _pendingBookings.isEmpty
                  ? const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.check_circle, size: 64, color: Colors.green),
                          SizedBox(height: 16),
                          Text('No pending requests'),
                        ],
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _fetchPendingBookings,
                      child: ListView.builder(
                        itemCount: _pendingBookings.length,
                        itemBuilder: (context, index) {
                          final booking = _pendingBookings[index];
                          final trek = booking['trek'];
                          final user = booking['user'];
                          final thumbnail = trek?['thumbnail'] as String?;

                          return Card(
                            margin: const EdgeInsets.all(8.0),
                            color: Colors.blue.shade50,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.all(8.0),
                                  child: Chip(
                                    label: const Text(
                                      'Booking Request',
                                      style: TextStyle(fontSize: 12),
                                    ),
                                    backgroundColor: Colors.orange.shade200,
                                  ),
                                ),
                                if (thumbnail != null && thumbnail.isNotEmpty)
                                  ClipRRect(
                                    borderRadius: const BorderRadius.only(
                                      topLeft: Radius.circular(12),
                                      topRight: Radius.circular(12),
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
                                  padding: const EdgeInsets.all(16.0),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        trek?['title'] ?? 'Unknown Trek',
                                        style: const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      if (user != null)
                                        Text(
                                          'Requested by: ${user['username']} (${user['email']})',
                                          style: const TextStyle(fontWeight: FontWeight.w500),
                                        ),
                                      const SizedBox(height: 8),
                                      if (trek != null) ...[
                                        Text('Route: ${trek['locationStart']} → ${trek['locationEnd']}'),
                                        Text('Cost: \$${trek['cost']}'),
                                        Text('Type: ${trek['trekType'] ?? 'group'}'),
                                      ],
                                      const SizedBox(height: 12),
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.end,
                                        children: [
                                          TextButton.icon(
                                            icon: const Icon(Icons.close, color: Colors.red),
                                            label: const Text('Reject'),
                                            onPressed: () {
                                              showDialog(
                                                context: context,
                                                builder: (ctx) => AlertDialog(
                                                  title: const Text('Reject Request'),
                                                  content: const Text('Are you sure you want to reject this request?'),
                                                  actions: [
                                                    TextButton(
                                                      onPressed: () => Navigator.pop(ctx),
                                                      child: const Text('Cancel'),
                                                    ),
                                                    ElevatedButton(
                                                      onPressed: () {
                                                        Navigator.pop(ctx);
                                                        _updateApproval(booking['_id'], 'rejected');
                                                      },
                                                      style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                                                      child: const Text('Reject'),
                                                    ),
                                                  ],
                                                ),
                                              );
                                            },
                                          ),
                                          const SizedBox(width: 8),
                                          ElevatedButton.icon(
                                            icon: const Icon(Icons.check),
                                            label: const Text('Approve'),
                                            onPressed: () {
                                              _updateApproval(booking['_id'], 'approved');
                                            },
                                            style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
    );
  }
}

