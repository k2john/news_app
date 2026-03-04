import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/comment.dart';
import '../models/post.dart';
import '../models/post_engagement.dart';
import 'local_database.dart';

class ApiService {
  static const String baseUrl = 'https://jsonplaceholder.typicode.com';

  static String get _normalizedBaseUrl =>
      baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;

  static Future<List<Post>> getPosts() async {
    final List<Post> cachedPosts = await LocalDatabase.instance.getCachedPosts();
    if (cachedPosts.isNotEmpty) {
      return cachedPosts;
    }

    final Uri uri = Uri.parse('$_normalizedBaseUrl/posts');
    final http.Response response = await http.get(uri);

    if (response.statusCode != 200) {
      throw Exception('Failed to load posts (${response.statusCode})');
    }

    final List<dynamic> data = jsonDecode(response.body) as List<dynamic>;
    final List<Post> posts = data
        .map((dynamic item) => Post.fromJson(item as Map<String, dynamic>))
        .toList();

    await LocalDatabase.instance.cachePosts(posts);
    return LocalDatabase.instance.getCachedPosts();
  }

  static Future<Post> getPost(int id) async {
    final List<Post> cachedPosts = await LocalDatabase.instance.getCachedPosts();
    for (final Post post in cachedPosts) {
      if (post.id == id) {
        return post;
      }
    }

    final Uri uri = Uri.parse('$_normalizedBaseUrl/posts/$id');
    final http.Response response = await http.get(uri);

    if (response.statusCode != 200) {
      throw Exception('Failed to load post ($id): ${response.statusCode}');
    }

    final Post post = Post.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
    final bool exists = cachedPosts.any((Post item) => item.id == post.id);
    if (!exists) {
      cachedPosts.insert(0, post);
      await LocalDatabase.instance.cachePosts(cachedPosts);
    }
    return post;
  }

  static Future<List<Comment>> getCommentsForPost(int postId) async {
    List<Comment> remote = <Comment>[];
    final Uri uri = Uri.parse('$_normalizedBaseUrl/posts/$postId/comments');
    try {
      final http.Response response = await http.get(uri);
      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body) as List<dynamic>;
        remote = data
            .map((dynamic item) => Comment.fromJson(item as Map<String, dynamic>))
            .toList();
      }
    } catch (_) {
      // Ignore network failure and still return local comments.
    }

    final List<Comment> local =
        await LocalDatabase.instance.getLocalComments(postId);
    return <Comment>[...local, ...remote];
  }

  static Future<Comment> addCommentToPost({
    required int postId,
    required String message,
    String name = 'You',
    String email = 'you@local.dev',
  }) async {
    final String trimmed = message.trim();
    if (trimmed.isEmpty) {
      throw Exception('Comment cannot be empty');
    }

    final Uri uri = Uri.parse('$_normalizedBaseUrl/comments');
    try {
      await http.post(
        uri,
        headers: <String, String>{'Content-Type': 'application/json'},
        body: jsonEncode(<String, dynamic>{
          'postId': postId,
          'name': name,
          'email': email,
          'body': trimmed,
        }),
      );
    } catch (_) {
      // Keep local-first behavior if request fails.
    }

    return LocalDatabase.instance.addLocalComment(
      postId: postId,
      name: name,
      email: email,
      body: trimmed,
    );
  }

  static Future<PostEngagement> getPostEngagement(int postId) async {
    return LocalDatabase.instance.getPostEngagement(postId);
  }

  static Future<PostEngagement> savePostEngagement({
    required int postId,
    required int likeCount,
    required String? reactionEmoji,
  }) async {
    return LocalDatabase.instance.savePostEngagement(
      PostEngagement(
        postId: postId,
        likeCount: likeCount,
        reactionEmoji: reactionEmoji,
      ),
    );
  }

  static Future<Post> createPost({
    required String title,
    required String body,
    required String authorName,
    required String authorEmail,
    required String authorAddress,
    String? imageDataUrl,
  }) async {
    final Uri uri = Uri.parse('$_normalizedBaseUrl/posts');
    final http.Response response = await http.post(
      uri,
      headers: <String, String>{'Content-Type': 'application/json'},
      body: jsonEncode(<String, dynamic>{
        'title': title,
        'body': body,
        'userId': 1,
        'name': authorName,
        'email': authorEmail,
        'address': authorAddress,
      }),
    );

    if (response.statusCode != 201) {
      throw Exception('Failed to create post (${response.statusCode})');
    }

    final Map<String, dynamic> json =
        jsonDecode(response.body) as Map<String, dynamic>;
    final int? id = _parseInt(json['id']);
    final Post post = _buildPost(
      id: id,
      title: title,
      body: body,
      url: id != null ? '$_normalizedBaseUrl/posts/$id' : '',
      imageDataUrl: imageDataUrl,
      publishedAt: DateTime.now(),
      sourceName: 'Local',
      authorName: authorName,
      authorEmail: authorEmail,
      authorAddress: authorAddress,
    );
    final List<Post> cachedPosts = await LocalDatabase.instance.getCachedPosts();
    cachedPosts.removeWhere((Post item) => item.id == post.id);
    cachedPosts.insert(0, post);
    await LocalDatabase.instance.cachePosts(cachedPosts);
    return post;
  }

  static Future<Post> updatePost({
    required int id,
    required String title,
    required String body,
  }) async {
    final List<Post> cachedPosts = await LocalDatabase.instance.getCachedPosts();
    Post? existing;
    for (final Post post in cachedPosts) {
      if (post.id == id) {
        existing = post;
        break;
      }
    }
    final Uri uri = Uri.parse('$_normalizedBaseUrl/posts/$id');
    final http.Response response = await http.put(
      uri,
      headers: <String, String>{'Content-Type': 'application/json'},
      body: jsonEncode(<String, dynamic>{
        'id': id,
        'title': title,
        'body': body,
        'userId': 1,
      }),
    );

    if (response.statusCode != 200) {
      throw Exception('Failed to update post (${response.statusCode})');
    }

    final Post responsePost =
        Post.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
    final Post updated = _buildPost(
      id: responsePost.id ?? existing?.id ?? id,
      title: title,
      body: body,
      url: responsePost.url.isEmpty
          ? (existing?.url ?? '$_normalizedBaseUrl/posts/$id')
          : responsePost.url,
      imageDataUrl: existing?.urlToImage,
      publishedAt: existing?.publishedAt ?? DateTime.now(),
      sourceName: existing?.sourceName ?? responsePost.sourceName,
      authorName: existing?.authorName,
      authorEmail: existing?.authorEmail,
      authorAddress: existing?.authorAddress,
    );
    final int index = cachedPosts.indexWhere((Post item) => item.id == id);
    if (index >= 0) {
      cachedPosts[index] = updated;
    } else {
      cachedPosts.insert(0, updated);
    }
    await LocalDatabase.instance.cachePosts(cachedPosts);
    return updated;
  }

  static Future<void> deletePost(int id) async {
    final Uri uri = Uri.parse('$_normalizedBaseUrl/posts/$id');
    final http.Response response = await http.delete(uri);

    if (response.statusCode != 200 && response.statusCode != 204) {
      throw Exception('Failed to delete post (${response.statusCode})');
    }

    final List<Post> cachedPosts = await LocalDatabase.instance.getCachedPosts();
    cachedPosts.removeWhere((Post post) => post.id == id);
    await LocalDatabase.instance.cachePosts(cachedPosts);
  }

  static int? _parseInt(Object? value) {
    if (value is int) {
      return value;
    }
    if (value == null) {
      return null;
    }
    return int.tryParse(value.toString());
  }

  static Post _buildPost({
    required int? id,
    required String title,
    required String body,
    required String url,
    required String? imageDataUrl,
    required DateTime publishedAt,
    required String sourceName,
    required String? authorName,
    required String? authorEmail,
    required String? authorAddress,
  }) {
    return Post.fromJson(<String, dynamic>{
      'id': id,
      'title': title,
      'description': body,
      'content': body,
      'body': body,
      'url': url,
      'urlToImage': imageDataUrl,
      'publishedAt': publishedAt.toIso8601String(),
      'source': <String, dynamic>{'name': sourceName},
      'authorName': authorName,
      'authorEmail': authorEmail,
      'authorAddress': authorAddress,
    });
  }
}
