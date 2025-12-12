import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';

import '../providers/auth_provider.dart';
import '../widgets/app_drawer.dart';

class GuideRequestsScreen extends StatefulWidget {
  static const routeName = '/guide-requests';

  const GuideRequestsScreen({super.key});

  @override
  _GuideRequestsScreenState createState() => _GuideRequestsScreenState();
}

class _GuideRequestsScreenState extends State<GuideRequestsScreen> {
  List<dynamic> _bookings = [];
  bool _isLoading = false;
  bool _isRefreshing = false;

  @override
  void initState() {
    super.initState();
    _fetchPendingBookings();
  }

  Future<void> _fetchPendingBookings() async {
    if (!mounted) return;
    
    setState(() {
      _isLoading = true;
    });

    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final response = await http.get(
        Uri.parse('http://10.0.2.2:3000/api/bookings/pending'),
        headers: {
          'Authorization': 'Bearer ${authProvider.token}',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _bookings = data is List ? data : [];
        });
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Failed to fetch booking requests')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isRefreshing = false;
        });
      }
    }
  }

  Future<void> _respondToBooking(String bookingId, bool accept) async {
    if (!mounted) return;
    
    setState(() {
      _isLoading = true;
    });

    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final response = await http.put(
        Uri.parse('http://10.0.2.2:3000/api/bookings/$bookingId/approval'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${authProvider.token}',
        },
        body: jsonEncode({
          'approval': accept ? 'approved' : 'rejected',
        }),
      );

      if (response.statusCode == 200) {
        await _fetchPendingBookings();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Booking ${accept ? 'approved' : 'rejected'} successfully'),
              backgroundColor: accept ? Colors.green : Colors.orange,
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Failed to respond to booking request')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Booking Requests'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _isLoading || _isRefreshing
                ? null
                : () {
                    setState(() {
                      _isRefreshing = true;
                    });
                    _fetchPendingBookings();
                  },
          ),
        ],
      ),
      drawer: const AppDrawer(),
      body: _isLoading && !_isRefreshing
          ? const Center(child: CircularProgressIndicator())
          : _bookings.isEmpty
              ? const Center(
                  child: Text('No pending booking requests'),
                )
              : RefreshIndicator(
                  onRefresh: _fetchPendingBookings,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(8.0),
                    itemCount: _bookings.length,
                    itemBuilder: (ctx, index) {
                      final booking = _bookings[index];
                      final trek = booking['trek'];
                      final user = booking['user'];
                      final dateStr = trek?['date'] as String?;
                      final date = dateStr != null ? DateTime.tryParse(dateStr) : null;
                      final formattedDate = date != null
                          ? DateFormat('MMM d, y').format(date)
                          : 'No date specified';

                      return Card(
                        margin: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 4.0),
                        child: Padding(
                          padding: const EdgeInsets.all(12.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                trek?['title'] ?? 'No title',
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              if (trek?['description'] != null) ...[
                                const SizedBox(height: 8),
                                Text(trek['description']!),
                              ],
                              const SizedBox(height: 8),
                              Text(
                                'Date: $formattedDate',
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Requested by: ${user?['username'] ?? 'Unknown'} (${user?['email'] ?? ''})',
                                style: const TextStyle(fontStyle: FontStyle.italic),
                              ),
                              const SizedBox(height: 8),
                              Text('Route: ${trek?['locationStart'] ?? '-'} → ${trek?['locationEnd'] ?? '-'}'),
                              Text('Cost: \$${trek?['cost'] ?? '-'}'),
                              Text('Type: ${trek?['trekType'] ?? '-'}'),
                              const SizedBox(height: 16),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  TextButton(
                                    onPressed: _isLoading
                                        ? null
                                        : () => _respondToBooking(booking['_id'], false),
                                    child: const Text('Reject'),
                                  ),
                                  const SizedBox(width: 8),
                                  ElevatedButton(
                                    onPressed: _isLoading
                                        ? null
                                        : () => _respondToBooking(booking['_id'], true),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Theme.of(context).primaryColor,
                                    ),
                                    child: const Text('Accept', style: TextStyle(color: Colors.white)),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}
