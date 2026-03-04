import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/post.dart';
import '../services/api_service.dart';
import '../widgets/post_image.dart';

class CreatePostScreen extends StatefulWidget {
  const CreatePostScreen({super.key});

  @override
  State<CreatePostScreen> createState() => _CreatePostScreenState();
}

class _CreatePostScreenState extends State<CreatePostScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _bodyController = TextEditingController();

  bool _isSubmitting = false;
  String? _error;
  String? _imageDataUrl;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _addressController.dispose();
    _titleController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    try {
      final ImagePicker picker = ImagePicker();
      final XFile? file = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 75,
        maxWidth: 1400,
      );
      if (file == null) {
        return;
      }

      final List<int> bytes = await file.readAsBytes();
      final String mimeType = file.mimeType ?? _guessMimeType(file.name);
      final String dataUrl = 'data:$mimeType;base64,${base64Encode(bytes)}';

      if (!mounted) {
        return;
      }
      setState(() {
        _imageDataUrl = dataUrl;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = 'Failed to pick image. Please try another photo.';
      });
    }
  }

  String _guessMimeType(String name) {
    final String lower = name.toLowerCase();
    if (lower.endsWith('.png')) {
      return 'image/png';
    }
    if (lower.endsWith('.webp')) {
      return 'image/webp';
    }
    if (lower.endsWith('.gif')) {
      return 'image/gif';
    }
    return 'image/jpeg';
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    try {
      final Post createdPost = await ApiService.createPost(
        authorName: _nameController.text.trim(),
        authorEmail: _emailController.text.trim(),
        authorAddress: _addressController.text.trim(),
        title: _titleController.text.trim(),
        body: _bodyController.text.trim(),
        imageDataUrl: _imageDataUrl,
      );
      if (!mounted) return;
      Navigator.pop<Post>(context, createdPost);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Failed to create post. Please try again.';
        _isSubmitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create Story')),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: <Color>[Color(0xFFEEF6FB), Color(0xFFFDF7EE)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: 1),
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeOutBack,
              builder: (BuildContext context, double value, Widget? child) {
                final double safeOpacity = value.clamp(0.0, 1.0);
                return Transform.scale(
                  scale: 0.95 + (value * 0.05),
                  child: Opacity(opacity: safeOpacity, child: child),
                );
              },
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'New Post',
                            style: Theme.of(context)
                                .textTheme
                                .headlineSmall
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Compose something useful and publish instantly.',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _nameController,
                            decoration: const InputDecoration(
                              labelText: 'Name',
                            ),
                            validator: (String? value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Name is required';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _emailController,
                            decoration: const InputDecoration(
                              labelText: 'Email',
                            ),
                            keyboardType: TextInputType.emailAddress,
                            validator: (String? value) {
                              final String email = (value ?? '').trim();
                              if (email.isEmpty) {
                                return 'Email is required';
                              }
                              if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                  .hasMatch(email)) {
                                return 'Enter a valid email';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _addressController,
                            decoration: const InputDecoration(
                              labelText: 'Address',
                            ),
                            validator: (String? value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Address is required';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _titleController,
                            decoration:
                                const InputDecoration(labelText: 'Title'),
                            validator: (String? value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Title is required';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: <Widget>[
                              FilledButton.tonalIcon(
                                onPressed: _isSubmitting ? null : _pickPhoto,
                                icon:
                                    const Icon(Icons.add_photo_alternate_outlined),
                                label: const Text('Upload Photo'),
                              ),
                              if (_imageDataUrl != null) ...<Widget>[
                                const SizedBox(width: 8),
                                TextButton(
                                  onPressed: _isSubmitting
                                      ? null
                                      : () {
                                          setState(() {
                                            _imageDataUrl = null;
                                          });
                                        },
                                  child: const Text('Remove'),
                                ),
                              ],
                            ],
                          ),
                          if (_imageDataUrl != null) ...<Widget>[
                            const SizedBox(height: 12),
                            PostImage(
                              image: _imageDataUrl,
                              width: double.infinity,
                              height: 190,
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ],
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _bodyController,
                            decoration:
                                const InputDecoration(labelText: 'Body'),
                            maxLines: 6,
                            validator: (String? value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Body is required';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 250),
                            child: _error == null
                                ? const SizedBox.shrink()
                                : Padding(
                                    key: const ValueKey<String>('error'),
                                    padding: const EdgeInsets.only(bottom: 10),
                                    child: Text(
                                      _error!,
                                      style: const TextStyle(color: Colors.red),
                                    ),
                                  ),
                          ),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              onPressed: _isSubmitting ? null : _submit,
                              icon: _isSubmitting
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.rocket_launch_rounded),
                              label: Text(
                                  _isSubmitting ? 'Publishing...' : 'Publish'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
