import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/post.dart';
import '../services/api_service.dart';
import '../widgets/post_image.dart';
import 'create_post_screen.dart';
import 'detail_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Post> _posts = <Post>[];
  bool _isLoading = true;
  String? _error;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadPosts();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadPosts() async {
    try {
      setState(() {
        _isLoading = true;
        _error = null;
      });
      final List<Post> posts = await ApiService.getPosts();
      if (mounted) {
        setState(() {
          _posts = posts;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[Color(0xFFF3F8FA), Color(0xFFF9F9F2)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: <Widget>[
              _buildHeader(scheme),
              Expanded(child: _buildBody()),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openCreatePost,
        icon: const Icon(Icons.auto_awesome),
        label: const Text('Create'),
      ),
    );
  }

  Widget _buildHeader(ColorScheme scheme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: 1),
            duration: const Duration(milliseconds: 600),
            curve: Curves.easeOutCubic,
            builder: (BuildContext context, double value, Widget? child) {
              return Transform.translate(
                offset: Offset((1 - value) * 30, 0),
                child: Opacity(opacity: value, child: child),
              );
            },
            child: Text(
              'News',
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w800,
                color: const Color(0xFF18314F),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Discover, edit, and manage posts with local persistence',
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _searchController,
            decoration: const InputDecoration(
              hintText: 'Search title or content',
              prefixIcon: Icon(Icons.search),
            ),
            onChanged: (String value) {
              setState(() {
                _searchQuery = value;
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            const Icon(Icons.error_outline, size: 64, color: Colors.red),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(_error!, textAlign: TextAlign.center),
            ),
            const SizedBox(height: 12),
            FilledButton(onPressed: _loadPosts, child: const Text('Retry')),
          ],
        ),
      );
    }

    final String query = _searchQuery.toLowerCase();
    final List<Post> filteredPosts = query.isEmpty
        ? _posts
        : _posts
              .where(
                (Post post) =>
                    post.title.toLowerCase().contains(query) ||
                    post.description.toLowerCase().contains(query) ||
                    post.content.toLowerCase().contains(query),
              )
              .toList();

    return RefreshIndicator(
      onRefresh: _loadPosts,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        itemCount: filteredPosts.length,
        itemBuilder: (BuildContext context, int index) {
          final Post post = filteredPosts[index];
          return _AnimatedPostCard(
            post: post,
            index: index,
            onTap: () async {
              final bool? changed = await Navigator.push<bool>(
                context,
                MaterialPageRoute<bool>(
                  builder: (_) => DetailScreen(post: post),
                ),
              );
              if (changed == true && mounted) {
                await _loadPosts();
              }
            },
          );
        },
      ),
    );
  }

  Future<void> _openCreatePost() async {
    final Post? newPost = await Navigator.push<Post?>(
      context,
      MaterialPageRoute<Post?>(builder: (_) => const CreatePostScreen()),
    );

    if (newPost != null && mounted) {
      setState(() {
        _posts.insert(0, newPost);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Post created successfully')),
      );
    }
  }
}

class _AnimatedPostCard extends StatelessWidget {
  const _AnimatedPostCard({
    required this.post,
    required this.index,
    required this.onTap,
  });

  final Post post;
  final int index;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final double delay = math.min(index * 0.06, 0.5);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Map<String, dynamic> postData = post.toMap();
    final String authorName = ((postData['authorName'] as String?) ?? '').trim();
    final String sourceLabel = authorName.isNotEmpty
        ? '$authorName - ${post.sourceName}'
        : post.sourceName;
    return TweenAnimationBuilder<double>(
      key: ValueKey<int>(post.id ?? index),
      tween: Tween<double>(begin: 0, end: 1),
      duration: Duration(milliseconds: 500 + (delay * 300).round()),
      curve: Curves.easeOutCubic,
      builder: (BuildContext context, double value, Widget? child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, (1 - value) * 24),
            child: child,
          ),
        );
      },
      child: Card(
        elevation: 0,
        color: Colors.white,
        margin: const EdgeInsets.only(bottom: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: <Widget>[
                PostImage(
                  image: post.urlToImage,
                  width: 44,
                  height: 44,
                  borderRadius: BorderRadius.circular(12),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        post.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        sourceLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.arrow_forward_ios_rounded, size: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
