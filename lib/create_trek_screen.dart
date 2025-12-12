import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

class CreateTrekScreen extends StatefulWidget {
  final String token;
  final String role;

  const CreateTrekScreen({super.key, required this.token, this.role = 'guide'});

  @override
  State<CreateTrekScreen> createState() => _CreateTrekScreenState();
}

class _CreateTrekScreenState extends State<CreateTrekScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  final _costController = TextEditingController();
  final _maxMembersController = TextEditingController();
  final _startLocationController = TextEditingController();
  final _endLocationController = TextEditingController();
  bool _isLoading = false;
  List<dynamic> _guides = [];
  String? _selectedGuideId;
  bool _isLoadingGuides = false;
  String _trekType = 'group';
  File? _selectedImage;
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    // Set default maxMembers based on initial trek type
    if (_trekType == 'solo') {
      _maxMembersController.text = '1';
    } else {
      _maxMembersController.text = '2';
    }
    if (widget.role == 'admin') {
      _fetchGuides();
    }
  }

  Future<void> _fetchGuides() async {
    setState(() => _isLoadingGuides = true);
    String baseUrl = defaultTargetPlatform == TargetPlatform.android
        ? 'http://10.0.2.2:3000'
        : 'http://localhost:3000';

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/auth/guides'),
        headers: {
          'Authorization': 'Bearer ${widget.token}',
        },
      );

      if (response.statusCode == 200) {
        setState(() {
          _guides = jsonDecode(response.body);
          _isLoadingGuides = false;
        });
      } else {
        setState(() => _isLoadingGuides = false);
      }
    } catch (e) {
      setState(() => _isLoadingGuides = false);
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? pickedFile = await _picker.pickImage(
        source: source,
        maxWidth: 1920,
        maxHeight: 1080,
        imageQuality: 85,
      );

      if (pickedFile != null) {
        setState(() {
          _selectedImage = File(pickedFile.path);
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error picking image: $e')),
        );
      }
    }
  }

  void _showImageSourceDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Select Image Source'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Gallery'),
              onTap: () {
                Navigator.of(ctx).pop();
                _pickImage(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('Camera'),
              onTap: () {
                Navigator.of(ctx).pop();
                _pickImage(ImageSource.camera);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<String?> _encodeImageToBase64(File imageFile) async {
    try {
      final bytes = await imageFile.readAsBytes();
      final base64String = base64Encode(bytes);
      return 'data:image/jpeg;base64,$base64String';
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error encoding image: $e')),
        );
      }
      return null;
    }
  }

  Future<void> _createTrek() async {
    if (!_formKey.currentState!.validate()) return;
    if (_startLocationController.text.isEmpty || _endLocationController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter start and end locations')),
      );
      return;
    }

    // Validate guide assignment for group treks
    if (widget.role == 'admin' && _trekType == 'group' && _selectedGuideId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a guide for group treks'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    // Validate and parse maxMembers
    final maxMembersValue = int.tryParse(_maxMembersController.text);
    if (maxMembersValue == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Invalid max members value'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_trekType == 'solo' && maxMembersValue != 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Solo treks must have exactly 1 member'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_trekType == 'group' && maxMembersValue < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Group treks must have at least 2 members'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    // Validate and parse cost
    final costValue = double.tryParse(_costController.text);
    if (costValue == null || costValue <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cost must be a positive number'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    String baseUrl = defaultTargetPlatform == TargetPlatform.android
        ? 'http://10.0.2.2:3000'
        : 'http://localhost:3000';

    try {
      // Encode image to Base64 if selected
      String? thumbnailBase64;
      if (_selectedImage != null) {
        thumbnailBase64 = await _encodeImageToBase64(_selectedImage!);
      }

      final response = await http.post(
        Uri.parse('$baseUrl/api/treks'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${widget.token}',
        },
        body: jsonEncode({
          'title': _titleController.text,
          'description': _descController.text,
          'date': DateTime.now().add(const Duration(days: 7)).toIso8601String(),
          'cost': costValue.toInt(),
          'maxMembers': maxMembersValue,
          'locationStart': _startLocationController.text,
          'locationEnd': _endLocationController.text,
          'startCoords': {
            'lat': 0.0, // Default values since we're not using map coordinates
            'lng': 0.0,
          },
          'endCoords': {
            'lat': 0.0,
            'lng': 0.0,
          },
          'trekType': _trekType,
          if (widget.role == 'admin' && _selectedGuideId != null) 'guideId': _selectedGuideId,
          if (thumbnailBase64 != null) 'thumbnail': thumbnailBase64,
        }),
      );

      if (response.statusCode == 201) {
        if (mounted) Navigator.pop(context);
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
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Create New Trek'),
        elevation: 1,
      ),
      body: SingleChildScrollView(
        child: Container(
          padding: const EdgeInsets.all(16.0),
          decoration: const BoxDecoration(
            color: Colors.white,
          ),
          child: Form(
            key: _formKey,
            child: Column(
              children: [
                Card(
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Trek Information',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _titleController,
                          decoration: InputDecoration(
                            labelText: 'Trek Title',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            prefixIcon: const Icon(Icons.title),
                          ),
                          validator: (v) => v!.isEmpty ? 'Required' : null,
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _descController,
                          decoration: InputDecoration(
                            labelText: 'Description',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            prefixIcon: const Icon(Icons.description),
                            alignLabelWithHint: true,
                          ),
                          maxLines: 3,
                          validator: (v) => v!.isEmpty ? 'Required' : null,
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _costController,
                                decoration: InputDecoration(
                                  labelText: 'Cost',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  prefixIcon: const Icon(Icons.attach_money),
                                ),
                                keyboardType: TextInputType.numberWithOptions(decimal: true),
                                validator: (v) {
                                  if (v == null || v.isEmpty) {
                                    return 'Required';
                                  }
                                  final value = double.tryParse(v);
                                  if (value == null) {
                                    return 'Must be a valid number';
                                  }
                                  if (value <= 0) {
                                    return 'Cost must be greater than 0';
                                  }
                                  return null;
                                },
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: TextFormField(
                                controller: _maxMembersController,
                                decoration: InputDecoration(
                                  labelText: 'Max Members',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  prefixIcon: const Icon(Icons.people),
                                  helperText: _trekType == 'solo'
                                      ? 'Must be 1 for solo treks'
                                      : 'Must be at least 2 for group treks',
                                ),
                                keyboardType: TextInputType.number,
                                validator: (v) {
                                  if (v == null || v.isEmpty) {
                                    return 'Required';
                                  }
                                  final value = int.tryParse(v);
                                  if (value == null) {
                                    return 'Must be a number';
                                  }
                                  if (_trekType == 'solo') {
                                    if (value != 1) {
                                      return 'Solo treks must have exactly 1 member';
                                    }
                                  } else {
                                    if (value < 2) {
                                      return 'Group treks must have at least 2 members';
                                    }
                                  }
                                  return null;
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _startLocationController,
                          decoration: InputDecoration(
                            labelText: 'Start Location',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            prefixIcon: const Icon(Icons.location_on),
                          ),
                          validator: (v) => v!.isEmpty ? 'Required' : null,
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _endLocationController,
                          decoration: InputDecoration(
                            labelText: 'End Location',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            prefixIcon: const Icon(Icons.location_on),
                          ),
                          validator: (v) => v!.isEmpty ? 'Required' : null,
                        ),
                        const SizedBox(height: 16),
                        // Thumbnail Image Picker
                        Container(
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.grey.shade300),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Column(
                            children: [
                              if (_selectedImage != null)
                                Stack(
                                  children: [
                                    ClipRRect(
                                      borderRadius: const BorderRadius.vertical(
                                        top: Radius.circular(8),
                                      ),
                                      child: Image.file(
                                        _selectedImage!,
                                        height: 200,
                                        width: double.infinity,
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                    Positioned(
                                      top: 8,
                                      right: 8,
                                      child: IconButton(
                                        icon: const Icon(Icons.close),
                                        onPressed: () {
                                          setState(() {
                                            _selectedImage = null;
                                          });
                                        },
                                        style: IconButton.styleFrom(
                                          backgroundColor: Colors.white,
                                          foregroundColor: Colors.black,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ListTile(
                                leading: Icon(
                                  _selectedImage != null
                                      ? Icons.edit
                                      : Icons.add_photo_alternate,
                                  color: Theme.of(context).primaryColor,
                                ),
                                title: Text(
                                  _selectedImage != null
                                      ? 'Change Thumbnail'
                                      : 'Add Thumbnail (Optional)',
                                ),
                                subtitle: const Text('Tap to select an image'),
                                onTap: _showImageSourceDialog,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (widget.role == 'admin')
                  Card(
                    elevation: 2,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Guide Assignment',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (_trekType == 'group')
                            Padding(
                              padding: const EdgeInsets.only(top: 4, bottom: 8),
                              child: Text(
                                'Required for group treks',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.orange[700],
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                            ),
                          const SizedBox(height: 8),
                          if (_isLoadingGuides)
                            const Center(child: CircularProgressIndicator())
                          else
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                DropdownButtonFormField<String>(
                                  value: _selectedGuideId,
                                  isExpanded: true,
                                  decoration: InputDecoration(
                                    labelText: 'Select Guide',
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    prefixIcon: const Icon(Icons.person),
                                    helperText: _trekType == 'group'
                                        ? 'Guide is required for group treks'
                                        : 'Optional for solo treks',
                                  ),
                                  selectedItemBuilder: (BuildContext context) {
                                    // This builder controls what shows in the dropdown button when selected
                                    return _guides.map<Widget>((guide) {
                                      return Container(
                                        alignment: Alignment.centerLeft,
                                        child: Text(
                                          guide['username'] ?? 'Unknown',
                                          style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w500,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      );
                                    }).toList();
                                  },
                                  items: _guides.map((guide) {
                                    return DropdownMenuItem<String>(
                                      value: guide['_id'],
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(vertical: 4),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              guide['username'] ?? 'Unknown',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 14,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              guide['email'] ?? '',
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: Colors.grey[600],
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                  onChanged: (value) {
                                    setState(() {
                                      _selectedGuideId = value;
                                    });
                                  },
                                  validator: (v) {
                                    if (widget.role == 'admin' && _trekType == 'group' && v == null) {
                                      return 'Please select a guide for group treks';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 16),
                                DropdownButtonFormField<String>(
                                  value: _trekType,
                                  decoration: InputDecoration(
                                    labelText: 'Trek Type',
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    prefixIcon: const Icon(Icons.category),
                                  ),
                                  items: const [
                                    DropdownMenuItem(
                                      value: 'group',
                                      child: Text('Group Trek'),
                                    ),
                                    DropdownMenuItem(
                                      value: 'solo',
                                      child: Text('Solo Trek'),
                                    ),
                                  ],
                                  onChanged: (value) {
                                    setState(() {
                                      _trekType = value!;
                                      // Auto-adjust maxMembers based on trek type
                                      if (_trekType == 'solo') {
                                        _maxMembersController.text = '1';
                                      } else if (_trekType == 'group' && _maxMembersController.text == '1') {
                                        _maxMembersController.text = '2';
                                      }
                                      // Clear guide selection when switching to solo if it's optional
                                      if (_trekType == 'solo' && widget.role == 'admin') {
                                        _selectedGuideId = null;
                                      }
                                    });
                                  },
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 24),
                if (_isLoading)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(20.0),
                      child: CircularProgressIndicator(),
                    ),
                  )
                else
                  Column(
                    children: [
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: _createTrek,
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: const Text(
                            'Create Trek',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Cancel'),
                      ),
                    ],
                  ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}