import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../widgets/app_drawer.dart';

class RequestGuideScreen extends StatefulWidget {
  static const routeName = '/request-guide';
  final String trekId;

  const RequestGuideScreen({super.key, required this.trekId});

  @override
  _RequestGuideScreenState createState() => _RequestGuideScreenState();
}

class _RequestGuideScreenState extends State<RequestGuideScreen> {
  List<dynamic> _guides = [];
  bool _isLoading = true;
  bool _isSubmitting = false;
  String? _selectedGuideId;

  @override
  void initState() {
    super.initState();
    _fetchGuides();
  }

  Future<void> _fetchGuides() async {
    if (!mounted) return;
    
    setState(() {
      _isLoading = true;
    });

    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final response = await http.get(
        Uri.parse('http://10.0.2.2:3000/api/auth/guides'),
        headers: {
          'Authorization': 'Bearer ${authProvider.token}',
        },
      );

      if (response.statusCode == 200) {
        setState(() {
          _guides = jsonDecode(response.body);
        });
      } else {
        throw 'Failed to load guides';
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
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _requestGuide() async {
    if (_selectedGuideId == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please select a guide'),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    if (!mounted) return;
    
    setState(() {
      _isSubmitting = true;
    });

    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final response = await http.post(
        Uri.parse('http://10.0.2.2:3000/api/treks/${widget.trekId}/request-guide'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${authProvider.token}',
        },
        body: jsonEncode({
          'guideId': _selectedGuideId,
        }),
      );

      if (mounted) {
        if (response.statusCode == 200) {
          if (mounted) {
            Navigator.of(context).pop(true);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Guide request sent successfully'),
                backgroundColor: Colors.green,
              ),
            );
          }
        } else {
          final error = jsonDecode(response.body)?['message'] ?? 'Failed to send request';
          throw error;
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
          _isSubmitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Request Guide'),
      ),
      drawer: const AppDrawer(),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Select a guide to request for this trek:',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  if (_guides.isEmpty)
                    const Text('No guides available')
                  else
                    ..._guides.map((guide) {
                      final guideId = guide['_id']?.toString();
                      if (guideId == null) return const SizedBox.shrink();
                      return RadioListTile<String>(
                        title: Text(guide['username']?.toString() ?? 'Unknown'),
                        subtitle: Text(guide['email']?.toString() ?? ''),
                        value: guideId,
                        groupValue: _selectedGuideId,
                        onChanged: (String? value) {
                          setState(() {
                            _selectedGuideId = value;
                          });
                        },
                      );
                    }),
                  const Spacer(),
                  ElevatedButton(
                    onPressed: _isSubmitting || _selectedGuideId == null
                        ? null
                        : _requestGuide,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    child: _isSubmitting
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          )
                        : const Text(
                            'Send Request',
                            style: TextStyle(fontSize: 16),
                          ),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                ],
              ),
            ),
    );
  }
}
