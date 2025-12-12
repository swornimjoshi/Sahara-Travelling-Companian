import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:typed_data';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';

import '../providers/auth_provider.dart';
import 'RequestGuideScreen.dart';
import 'trek_detail_screen.dart';
import '../widgets/app_drawer.dart';

class TrekListScreen extends StatefulWidget {
  static const routeName = '/treks';

  const TrekListScreen({super.key});

  @override
  _TrekListScreenState createState() => _TrekListScreenState();
}

class _TrekListScreenState extends State<TrekListScreen> {
  List<dynamic> _treks = [];
  bool _isLoading = true;
  bool _isRefreshing = false;

  @override
  void initState() {
    super.initState();
    _fetchTreks();
  }

  Future<void> _fetchTreks() async {
    if (!mounted) return;
    
    setState(() {
      if (!_isRefreshing) {
        _isLoading = true;
      }
    });

    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final response = await http.get(
        Uri.parse('http://10.0.2.2:3000/api/treks'),
        headers: {
          'Authorization': 'Bearer ${authProvider.token}',
        },
      );

      if (response.statusCode == 200) {
        setState(() {
          _treks = jsonDecode(response.body);
        });
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Failed to load treks')),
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

  void _navigateToTrekDetail(dynamic trek) {
    Navigator.pushNamed(
      context,
      TrekDetailScreen.routeName,
      arguments: trek,
    );
  }

  void _showRequestGuideDialog(String trekId) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Request Guide'),
        content: const Text('Do you want to request a guide for this trek?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              Navigator.pushNamed(
                context,
                RequestGuideScreen.routeName,
                arguments: trekId,
              );
            },
            child: const Text('Request'),
          ),
        ],
      ),
    );
  }

  Widget _buildThumbnail(String? thumbnailBase64) {
    if (thumbnailBase64 == null || thumbnailBase64.isEmpty) {
      return Container(
        width: 60,
        height: 60,
        decoration: BoxDecoration(
          color: Colors.grey[300],
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Icon(Icons.landscape, color: Colors.grey),
      );
    }

    try {
      // Remove data:image/jpeg;base64, prefix if present
      final base64String = thumbnailBase64.contains(',')
          ? thumbnailBase64.split(',')[1]
          : thumbnailBase64;
      
      final Uint8List bytes = base64Decode(base64String);
      
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.memory(
          bytes,
          width: 60,
          height: 60,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            return Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.broken_image, color: Colors.grey),
            );
          },
        ),
      );
    } catch (e) {
      return Container(
        width: 60,
        height: 60,
        decoration: BoxDecoration(
          color: Colors.grey[300],
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Icon(Icons.broken_image, color: Colors.grey),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final isAdmin = authProvider.user?.role == 'admin';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Available Treks'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _isLoading || _isRefreshing
                ? null
                : () {
                    setState(() {
                      _isRefreshing = true;
                    });
                    _fetchTreks();
                  },
          ),
        ],
      ),
      drawer: const AppDrawer(),
      body: _isLoading && !_isRefreshing
          ? const Center(child: CircularProgressIndicator())
          : _treks.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text('No treks available'),
                      const SizedBox(height: 16),
                      TextButton(
                        onPressed: _fetchTreks,
                        child: const Text('Refresh'),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _fetchTreks,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(8.0),
                    itemCount: _treks.length,
                    itemBuilder: (ctx, index) {
                      final trek = _treks[index];
                      final date = DateTime.parse(trek['date']);
                      final formattedDate = DateFormat('MMM d, y').format(date);
                      
                      return Card(
                        margin: const EdgeInsets.symmetric(
                          vertical: 8.0,
                          horizontal: 4.0,
                        ),
                        child: ListTile(
                          leading: _buildThumbnail(trek['thumbnail']),
                          title: Text(trek['title']),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(formattedDate),
                              Text(
                                '${trek['locationStart']} to ${trek['locationEnd']}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (trek['guide'] != null)
                                Text(
                                  'Guide: ${trek['guide']['username'] ?? 'Assigned'}',
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                ),
                            ],
                          ),
                          trailing: isAdmin && trek['guide'] == null
                              ? IconButton(
                                  icon: const Icon(Icons.person_add),
                                  onPressed: () => _showRequestGuideDialog(trek['_id']),
                                )
                              : null,
                          onTap: () => _navigateToTrekDetail(trek),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}
