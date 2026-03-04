import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/comment.dart';
import '../models/post.dart';
import '../models/post_engagement.dart';

class LocalDatabase {
  LocalDatabase._();

  static final LocalDatabase instance = LocalDatabase._();

  Database? _database;
  List<Post> _webCache = <Post>[];
  final Map<int, List<Comment>> _webComments = <int, List<Comment>>{};
  final Map<int, PostEngagement> _webEngagement = <int, PostEngagement>{};
  int _nextWebCommentId = 100000;

  Future<Database> get database async {
    final Database? existing = _database;
    if (existing != null) {
      return existing;
    }
    final Database db = await _initDatabase();
    _database = db;
    return db;
  }

  Future<Database> _initDatabase() async {
    final String dbPath = await getDatabasesPath();
    final String path = p.join(dbPath, 'news_app.db');

    return openDatabase(
      path,
      version: 5,
      onCreate: (Database db, int version) async {
        await _createTables(db);
      },
      onUpgrade: (Database db, int oldVersion, int newVersion) async {
        if (oldVersion < 5) {
          await db.execute('DROP TABLE IF EXISTS posts');
          await db.execute('DROP TABLE IF EXISTS local_comments');
          await db.execute('DROP TABLE IF EXISTS post_engagement');
          await _createTables(db);
        }
      },
    );
  }

  Future<void> _createTables(Database db) async {
    await db.execute(
      '''
      CREATE TABLE posts(
        id INTEGER PRIMARY KEY,
        title TEXT,
        description TEXT,
        content TEXT,
        url TEXT,
        urlToImage TEXT,
        publishedAt TEXT,
        sourceName TEXT,
        authorName TEXT,
        authorEmail TEXT,
        authorAddress TEXT
      )
      ''',
    );

    await db.execute(
      '''
      CREATE TABLE local_comments(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        postId INTEGER,
        name TEXT,
        email TEXT,
        body TEXT
      )
      ''',
    );

    await db.execute(
      '''
      CREATE TABLE post_engagement(
        postId INTEGER PRIMARY KEY,
        likeCount INTEGER,
        reactionEmoji TEXT
      )
      ''',
    );
  }

  Future<void> cachePosts(List<Post> posts) async {
    if (kIsWeb) {
      _webCache = List<Post>.from(posts);
      return;
    }

    final Database db = await database;
    final Batch batch = db.batch();
    await db.delete('posts');

    for (final Post post in posts) {
      batch.insert(
        'posts',
        post.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }

    await batch.commit(noResult: true);
  }

  Future<List<Post>> getCachedPosts() async {
    if (kIsWeb) {
      return List<Post>.from(_webCache);
    }

    final Database db = await database;
    final List<Map<String, dynamic>> maps = await db.query('posts');
    return maps
        .map(
          (Map<String, dynamic> json) => Post(
            id: json['id'] as int?,
            title: (json['title'] as String?) ?? 'No title',
            description: (json['description'] as String?) ?? '',
            content: (json['content'] as String?) ?? '',
            url: (json['url'] as String?) ?? '',
            urlToImage: json['urlToImage'] as String?,
            publishedAt: json['publishedAt'] != null
                ? DateTime.tryParse(json['publishedAt'] as String)
                : null,
            sourceName: (json['sourceName'] as String?) ?? '',
            authorName: json['authorName'] as String?,
            authorEmail: json['authorEmail'] as String?,
            authorAddress: json['authorAddress'] as String?,
          ),
        )
        .toList();
  }

  Future<List<Comment>> getLocalComments(int postId) async {
    if (kIsWeb) {
      return List<Comment>.from(_webComments[postId] ?? <Comment>[]);
    }

    final Database db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'local_comments',
      where: 'postId = ?',
      whereArgs: <Object>[postId],
      orderBy: 'id DESC',
    );
    return maps.map(Comment.fromMap).toList();
  }

  Future<Comment> addLocalComment({
    required int postId,
    required String name,
    required String email,
    required String body,
  }) async {
    if (kIsWeb) {
      final Comment comment = Comment(
        postId: postId,
        id: _nextWebCommentId++,
        name: name,
        email: email,
        body: body,
      );
      final List<Comment> list = _webComments[postId] ?? <Comment>[];
      _webComments[postId] = <Comment>[comment, ...list];
      return comment;
    }

    final Database db = await database;
    final int id = await db.insert(
      'local_comments',
      <String, Object>{
        'postId': postId,
        'name': name,
        'email': email,
        'body': body,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return Comment(postId: postId, id: id, name: name, email: email, body: body);
  }

  Future<PostEngagement> getPostEngagement(int postId) async {
    if (kIsWeb) {
      return _webEngagement[postId] ??
          PostEngagement(postId: postId, likeCount: 0, reactionEmoji: null);
    }

    final Database db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'post_engagement',
      where: 'postId = ?',
      whereArgs: <Object>[postId],
      limit: 1,
    );
    if (maps.isEmpty) {
      return PostEngagement(postId: postId, likeCount: 0, reactionEmoji: null);
    }
    final Map<String, dynamic> row = maps.first;
    return PostEngagement(
      postId: postId,
      likeCount: (row['likeCount'] as int?) ?? 0,
      reactionEmoji: row['reactionEmoji'] as String?,
    );
  }

  Future<PostEngagement> savePostEngagement(PostEngagement value) async {
    if (kIsWeb) {
      _webEngagement[value.postId] = value;
      return value;
    }

    final Database db = await database;
    await db.insert(
      'post_engagement',
      <String, Object?>{
        'postId': value.postId,
        'likeCount': value.likeCount,
        'reactionEmoji': value.reactionEmoji,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return value;
  }

  Future<Post?> getCachedPostByUrl(String url) async {
    if (kIsWeb) {
      for (final Post post in _webCache) {
        if (post.url == url) {
          return post;
        }
      }
      return null;
    }

    final Database db = await database;
    final List<Map<String, dynamic>> maps =
        await db.query('posts', where: 'url = ?', whereArgs: <Object>[url]);
    if (maps.isEmpty) {
      return null;
    }
    final Map<String, dynamic> json = maps.first;
    return Post(
      id: json['id'] as int?,
      title: (json['title'] as String?) ?? 'No title',
      description: (json['description'] as String?) ?? '',
      content: (json['content'] as String?) ?? '',
      url: (json['url'] as String?) ?? '',
      urlToImage: json['urlToImage'] as String?,
      publishedAt: json['publishedAt'] != null
          ? DateTime.tryParse(json['publishedAt'] as String)
          : null,
      sourceName: (json['sourceName'] as String?) ?? '',
      authorName: json['authorName'] as String?,
      authorEmail: json['authorEmail'] as String?,
      authorAddress: json['authorAddress'] as String?,
    );
  }

  Future<Post?> getCachedPostById(int id) async {
    if (kIsWeb) {
      for (final Post post in _webCache) {
        if (post.id == id) {
          return post;
        }
      }
      return null;
    }

    final Database db = await database;
    final List<Map<String, dynamic>> maps =
        await db.query('posts', where: 'id = ?', whereArgs: <Object>[id]);
    if (maps.isEmpty) {
      return null;
    }
    final Map<String, dynamic> json = maps.first;
    return Post(
      id: json['id'] as int?,
      title: (json['title'] as String?) ?? 'No title',
      description: (json['description'] as String?) ?? '',
      content: (json['content'] as String?) ?? '',
      url: (json['url'] as String?) ?? '',
      urlToImage: json['urlToImage'] as String?,
      publishedAt: json['publishedAt'] != null
          ? DateTime.tryParse(json['publishedAt'] as String)
          : null,
      sourceName: (json['sourceName'] as String?) ?? '',
      authorName: json['authorName'] as String?,
      authorEmail: json['authorEmail'] as String?,
      authorAddress: json['authorAddress'] as String?,
    );
  }

  Future<Post> insertPost(Post post) async {
    if (kIsWeb) {
      final int nextId = post.id ?? _nextWebId();
      final Post savedPost = Post(
        id: nextId,
        title: post.title,
        description: post.description,
        content: post.content,
        url: post.url.isEmpty
            ? 'https://jsonplaceholder.typicode.com/posts/$nextId'
            : post.url,
        urlToImage: post.urlToImage,
        publishedAt: post.publishedAt,
        sourceName: post.sourceName,
        authorName: post.authorName,
        authorEmail: post.authorEmail,
        authorAddress: post.authorAddress,
      );
      _webCache.removeWhere((Post item) => item.id == nextId);
      _webCache.insert(0, savedPost);
      return savedPost;
    }

    final Database db = await database;
    final int insertedId = await db.insert(
      'posts',
      post.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );

    return Post(
      id: post.id ?? insertedId,
      title: post.title,
      description: post.description,
      content: post.content,
      url: post.url.isEmpty
          ? 'https://jsonplaceholder.typicode.com/posts/${post.id ?? insertedId}'
          : post.url,
      urlToImage: post.urlToImage,
      publishedAt: post.publishedAt,
      sourceName: post.sourceName,
      authorName: post.authorName,
      authorEmail: post.authorEmail,
      authorAddress: post.authorAddress,
    );
  }

  Future<void> updatePost(Post post) async {
    if (post.id == null) {
      throw Exception('Cannot update a post without id');
    }

    if (kIsWeb) {
      final int index = _webCache.indexWhere((Post item) => item.id == post.id);
      if (index >= 0) {
        _webCache[index] = post;
      }
      return;
    }

    final Database db = await database;
    await db.update(
      'posts',
      post.toMap(),
      where: 'id = ?',
      whereArgs: <Object>[post.id!],
    );
  }

  Future<void> deletePost(int id) async {
    if (kIsWeb) {
      _webCache.removeWhere((Post post) => post.id == id);
      _webComments.remove(id);
      _webEngagement.remove(id);
      return;
    }

    final Database db = await database;
    await db.delete('posts', where: 'id = ?', whereArgs: <Object>[id]);
    await db.delete('local_comments', where: 'postId = ?', whereArgs: <Object>[id]);
    await db.delete('post_engagement', where: 'postId = ?', whereArgs: <Object>[id]);
  }

  int _nextWebId() {
    int maxId = 0;
    for (final Post post in _webCache) {
      final int value = post.id ?? 0;
      if (value > maxId) {
        maxId = value;
      }
    }
    return maxId + 1;
  }
}
