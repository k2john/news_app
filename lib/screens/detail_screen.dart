import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/comment.dart';
import '../models/post.dart';
import '../services/api_service.dart';
import '../widgets/post_image.dart';

enum _DetailAction { edit, delete }

class DetailScreen extends StatefulWidget {
  const DetailScreen({super.key, required this.post});
  final Post post;

  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  Post? _post;
  bool _isLoading = true;
  String? _error;
  List<Comment> _comments = <Comment>[];
  final TextEditingController _commentController = TextEditingController();
  final TextEditingController _commentNameController =
      TextEditingController(text: 'You');
  final TextEditingController _commentEmailController =
      TextEditingController(text: 'you@local.dev');
  bool _isSubmittingComment = false;
  int _likeCount = 0;
  String? _reactionEmoji;
  static const List<String> _emojiOptions = <String>[
    '👍',
    '❤️',
    '🔥',
    '😂',
    '👏',
    '😮',
  ];

  @override
  void initState() {
    super.initState();
    _loadPost();
  }

  @override
  void dispose() {
    _commentController.dispose();
    _commentNameController.dispose();
    _commentEmailController.dispose();
    super.dispose();
  }

  Future<void> _loadPost() async {
    try {
      final Post post = widget.post;
      final int postId = _extractPostId(post);
      final List<Comment> comments = await ApiService.getCommentsForPost(postId);
      final engagement = await ApiService.getPostEngagement(postId);
      if (mounted) {
        setState(() {
          _post = post;
          _comments = comments;
          _likeCount = engagement.likeCount;
          _reactionEmoji = engagement.reactionEmoji;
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

  int _extractPostId(Post post) {
    if (post.id != null) {
      return post.id!;
    }
    final RegExpMatch? match = RegExp(r'/posts/(\d+)$').firstMatch(post.url);
    if (match != null) {
      return int.tryParse(match.group(1) ?? '') ?? 1;
    }
    return 1;
  }

  Future<void> _editPost() async {
    if (_post == null) return;

    final int postId = _extractPostId(_post!);
    final TextEditingController titleController =
        TextEditingController(text: _post!.title);
    final TextEditingController bodyController = TextEditingController(
      text: _post!.content.isNotEmpty ? _post!.content : _post!.description,
    );

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Edit Post'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextField(
                controller: titleController,
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: bodyController,
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'Body'),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Save'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) {
      titleController.dispose();
      bodyController.dispose();
      return;
    }

    try {
      final Post updated = await ApiService.updatePost(
        id: postId,
        title: titleController.text.trim(),
        body: bodyController.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        _post = updated;
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Post updated')));
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Update failed: $e')));
    } finally {
      titleController.dispose();
      bodyController.dispose();
    }
  }

  Future<void> _deletePost() async {
    if (_post == null) return;

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Delete Post'),
          content: const Text('Are you sure you want to delete this post?'),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    try {
      await ApiService.deletePost(_extractPostId(_post!));
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Delete failed: $e')));
    }
  }

  Future<void> _addComment() async {
    final Post? post = _post;
    if (post == null) {
      return;
    }
    final String message = _commentController.text.trim();
    if (message.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Comment cannot be empty')),
      );
      return;
    }
    setState(() {
      _isSubmittingComment = true;
    });
    try {
      final int postId = _extractPostId(post);
      final Comment comment = await ApiService.addCommentToPost(
        postId: postId,
        message: message,
        name: _commentNameController.text.trim().isEmpty
            ? 'You'
            : _commentNameController.text.trim(),
        email: _commentEmailController.text.trim().isEmpty
            ? 'you@local.dev'
            : _commentEmailController.text.trim(),
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _comments.insert(0, comment);
        _commentController.clear();
      });
    } catch (e) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to add comment: $e')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSubmittingComment = false;
        });
      }
    }
  }

  Future<void> _incrementLikes() async {
    final Post? post = _post;
    if (post == null) {
      return;
    }
    final int postId = _extractPostId(post);
    final int nextCount = _likeCount + 1;
    setState(() {
      _likeCount = nextCount;
    });
    await ApiService.savePostEngagement(
      postId: postId,
      likeCount: nextCount,
      reactionEmoji: _reactionEmoji,
    );
  }

  Future<void> _setReaction(String emoji) async {
    final Post? post = _post;
    if (post == null) {
      return;
    }
    final int postId = _extractPostId(post);
    final String? nextEmoji = _reactionEmoji == emoji ? null : emoji;
    setState(() {
      _reactionEmoji = nextEmoji;
    });
    await ApiService.savePostEngagement(
      postId: postId,
      likeCount: _likeCount,
      reactionEmoji: nextEmoji,
    );
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Story Detail'),
        actions: <Widget>[
          PopupMenuButton<_DetailAction>(
            onSelected: (_DetailAction action) async {
              if (action == _DetailAction.edit) {
                await _editPost();
              } else {
                await _deletePost();
              }
            },
            itemBuilder: (BuildContext context) =>
                <PopupMenuEntry<_DetailAction>>[
              const PopupMenuItem<_DetailAction>(
                value: _DetailAction.edit,
                child: Text('Edit'),
              ),
              const PopupMenuItem<_DetailAction>(
                value: _DetailAction.delete,
                child: Text('Delete'),
              ),
            ],
          ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[Color(0xFFF7FCFF), Color(0xFFF8F6EF)],
          ),
        ),
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(child: Text(_error!))
                : SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        TweenAnimationBuilder<double>(
                          tween: Tween<double>(begin: 0, end: 1),
                          duration: const Duration(milliseconds: 500),
                          curve: Curves.easeOutCubic,
                          builder: (
                            BuildContext context,
                            double value,
                            Widget? child,
                          ) {
                            return Transform.translate(
                              offset: Offset(0, (1 - value) * 12),
                              child: Opacity(opacity: value, child: child),
                            );
                          },
                          child: Card(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                            elevation: 0,
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    _post!.title,
                                    style: Theme.of(context)
                                        .textTheme
                                        .headlineSmall
                                        ?.copyWith(fontWeight: FontWeight.w800),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    _post!.sourceName,
                                    style: TextStyle(
                                      color: scheme.onSurfaceVariant,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  if ((_post!.authorName ?? '').isNotEmpty ||
                                      (_post!.authorEmail ?? '').isNotEmpty ||
                                      (_post!.authorAddress ?? '').isNotEmpty) ...<Widget>[
                                    const SizedBox(height: 8),
                                    if ((_post!.authorName ?? '').isNotEmpty)
                                      Text(
                                        'Name: ${_post!.authorName}',
                                        style: TextStyle(
                                          color: scheme.onSurfaceVariant,
                                        ),
                                      ),
                                    if ((_post!.authorEmail ?? '').isNotEmpty)
                                      Text(
                                        'Email: ${_post!.authorEmail}',
                                        style: TextStyle(
                                          color: scheme.onSurfaceVariant,
                                        ),
                                      ),
                                    if ((_post!.authorAddress ?? '').isNotEmpty)
                                      Text(
                                        'Address: ${_post!.authorAddress}',
                                        style: TextStyle(
                                          color: scheme.onSurfaceVariant,
                                        ),
                                      ),
                                  ],
                                  if (_post!.urlToImage != null &&
                                      _post!.urlToImage!.isNotEmpty) ...<Widget>[
                                    const SizedBox(height: 12),
                                    PostImage(
                                      image: _post!.urlToImage,
                                      width: double.infinity,
                                      height: 220,
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ],
                                  const SizedBox(height: 14),
                                  Text(
                                    _post!.content.isNotEmpty
                                        ? _post!.content
                                        : _post!.description,
                                  ),
                                  const SizedBox(height: 14),
                                  Wrap(
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: <Widget>[
                                      FilledButton.tonalIcon(
                                        onPressed: _incrementLikes,
                                        icon: const Icon(
                                          Icons.thumb_up_alt_outlined,
                                        ),
                                        label: Text('Like ($_likeCount)'),
                                      ),
                                      ..._emojiOptions.map((String emoji) {
                                        final bool selected =
                                            _reactionEmoji == emoji;
                                        return ChoiceChip(
                                          label: Text(emoji),
                                          selected: selected,
                                          onSelected: (_) => _setReaction(emoji),
                                        );
                                      }),
                                      if (_reactionEmoji != null)
                                        Text('Your reaction: $_reactionEmoji'),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Card(
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'Write a comment',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium
                                      ?.copyWith(fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 10),
                                TextField(
                                  controller: _commentNameController,
                                  decoration: const InputDecoration(
                                    labelText: 'Name',
                                  ),
                                ),
                                const SizedBox(height: 10),
                                TextField(
                                  controller: _commentEmailController,
                                  keyboardType: TextInputType.emailAddress,
                                  decoration: const InputDecoration(
                                    labelText: 'Email',
                                  ),
                                ),
                                const SizedBox(height: 10),
                                TextField(
                                  controller: _commentController,
                                  maxLines: 3,
                                  decoration: const InputDecoration(
                                    labelText: 'Comment',
                                    alignLabelWithHint: true,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: FilledButton.icon(
                                    onPressed:
                                        _isSubmittingComment ? null : _addComment,
                                    icon: _isSubmittingComment
                                        ? const SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : const Icon(Icons.send_rounded),
                                    label: Text(
                                      _isSubmittingComment
                                          ? 'Posting...'
                                          : 'Post Comment',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Comments',
                          style:
                              Theme.of(context).textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                        ),
                        const SizedBox(height: 8),
                        if (_comments.isEmpty)
                          Text(
                            'No comments yet. Be the first to comment.',
                            style: TextStyle(color: scheme.onSurfaceVariant),
                          ),
                        ..._comments.asMap().entries.map((MapEntry<int, Comment> e) {
                          return _CommentTile(comment: e.value, index: e.key);
                        }),
                      ],
                    ),
                  ),
      ),
    );
  }
}

class _CommentTile extends StatelessWidget {
  const _CommentTile({required this.comment, required this.index});

  final Comment comment;
  final int index;

  @override
  Widget build(BuildContext context) {
    final double delay = math.min(index * 0.04, 0.45);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: Duration(milliseconds: 420 + (delay * 350).round()),
      curve: Curves.easeOutCubic,
      builder: (BuildContext context, double value, Widget? child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset((1 - value) * 12, 0),
            child: child,
          ),
        );
      },
      child: Card(
        elevation: 0,
        margin: const EdgeInsets.symmetric(vertical: 6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ListTile(
          title: Text(comment.name),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const SizedBox(height: 2),
              Text(
                comment.email,
                style: const TextStyle(fontSize: 12, color: Color(0xFF4B5563)),
              ),
              const SizedBox(height: 4),
              Text(comment.body),
            ],
          ),
        ),
      ),
    );
  }
}
