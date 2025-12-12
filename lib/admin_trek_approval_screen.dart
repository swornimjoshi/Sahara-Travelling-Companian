import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;

class AdminTrekApprovalScreen extends StatefulWidget {
  final String token;

  const AdminTrekApprovalScreen({super.key, required this.token});

  @override
  State<AdminTrekApprovalScreen> createState() => _AdminTrekApprovalScreenState();
}

class _AdminTrekApprovalScreenState extends State<AdminTrekApprovalScreen> {
  bool _isLoading = true;
  String _errorMessage = '';
  List<dynamic> _pendingTreks = [];
  List<dynamic> _pendingBookings = [];

  @override
  void initState() {
    super.initState();
    _fetchAllPendingRequests();
  }

  Future<void> _fetchAllPendingRequests() async {
    String baseUrl = defaultTargetPlatform == TargetPlatform.android
        ? 'http://10.0.2.2:3000'
        : 'http://localhost:3000';

    setState(() {
      _isLoading = true;
    });

    try {
      // Fetch both pending treks and pending bookings
      final trekResponse = await http.get(
        Uri.parse('$baseUrl/api/treks/pending/list'),
        headers: {'Authorization': 'Bearer ${widget.token}'},
      );

      final bookingResponse = await http.get(
        Uri.parse('$baseUrl/api/bookings/pending'),
        headers: {'Authorization': 'Bearer ${widget.token}'},
      );

      if (trekResponse.statusCode == 200 && bookingResponse.statusCode == 200) {
        setState(() {
          _pendingTreks = jsonDecode(trekResponse.body);
          _pendingBookings = jsonDecode(bookingResponse.body);
          _isLoading = false;
        });
      } else {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Failed to load pending requests';
        });
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Error: $e';
      });
    }
  }

  Future<void> _updateApproval(String trekId, String approval) async {
    String baseUrl = defaultTargetPlatform == TargetPlatform.android
        ? 'http://10.0.2.2:3000'
        : 'http://localhost:3000';

    try {
      final response = await http.put(
        Uri.parse('$baseUrl/api/treks/$trekId/approval'),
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
                    ? 'Trek approved'
                    : 'Trek rejected',
              ),
              backgroundColor: approval == 'approved' ? Colors.green : Colors.red,
              duration: const Duration(seconds: 2),
            ),
          );
          _fetchAllPendingRequests();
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

  Future<void> _updateBookingApproval(String bookingId, String approval) async {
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
                    ? 'Booking approved'
                    : 'Booking rejected',
              ),
              backgroundColor: approval == 'approved' ? Colors.green : Colors.red,
              duration: const Duration(seconds: 2),
            ),
          );
          _fetchAllPendingRequests();
        }
      } else {
        final error = jsonDecode(response.body);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(error['message'] ?? 'Failed to update booking approval')),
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
        title: const Text('Trek Requests'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage.isNotEmpty
              ? Center(child: Text(_errorMessage))
              : _pendingTreks.isEmpty && _pendingBookings.isEmpty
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
                      onRefresh: _fetchAllPendingRequests,
                      child: ListView.builder(
                        itemCount: _pendingTreks.length + _pendingBookings.length,
                        itemBuilder: (context, index) {
                          // Show pending treks first, then pending bookings
                          if (index < _pendingTreks.length) {
                            final trek = _pendingTreks[index];
                          final guide = trek['guide'];
                          final creator = trek['createdBy'];
                          final thumbnail = trek['thumbnail'] as String?;

                          return Card(
                            margin: const EdgeInsets.all(8.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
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
                                        trek['title'] ?? 'Untitled Trek',
                                        style: const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(trek['description'] ?? 'No description'),
                                      const SizedBox(height: 8),
                                      Text('Route: ${trek['locationStart']} → ${trek['locationEnd']}'),
                                      Text('Cost: \$${trek['cost']}'),
                                      Text('Max Members: ${trek['maxMembers']}'),
                                      const SizedBox(height: 8),
                                      if (guide != null)
                                        Text('Guide: ${guide['username']} (${guide['email']})'),
                                      if (creator != null)
                                        Text('Created by: ${creator['username']}'),
                                      const SizedBox(height: 12),
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.end,
                                        children: [
                                          TextButton.icon(
                                            icon: const Icon(Icons.close, color: Colors.red),
                                            label: const Text('Reject'),
                                            onPressed: () {
                                              _updateApproval(trek['_id'], 'rejected');
                                            },
                                          ),
                                          const SizedBox(width: 8),
                                          ElevatedButton.icon(
                                            icon: const Icon(Icons.check),
                                            label: const Text('Approve'),
                                            onPressed: () {
                                              _updateApproval(trek['_id'], 'approved');
                                            },
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: Colors.green,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                          } else {
                            // Show pending booking
                            final bookingIndex = index - _pendingTreks.length;
                            final booking = _pendingBookings[bookingIndex];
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
                                                _updateBookingApproval(booking['_id'], 'rejected');
                                              },
                                            ),
                                            const SizedBox(width: 8),
                                            ElevatedButton.icon(
                                              icon: const Icon(Icons.check),
                                              label: const Text('Approve'),
                                              onPressed: () {
                                                _updateBookingApproval(booking['_id'], 'approved');
                                              },
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor: Colors.green,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }
                        },
                      ),
                    ),
    );
  }
}

