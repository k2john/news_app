class Post {
  final int? id;
  final String title;
  final String description;
  final String content;
  final String url;
  final String? urlToImage;
  final DateTime? publishedAt;
  final String sourceName;
  final String? authorName;
  final String? authorEmail;
  final String? authorAddress;

  Post({
    this.id,
    required this.title,
    required this.description,
    required this.content,
    required this.url,
    required this.urlToImage,
    required this.publishedAt,
    required this.sourceName,
    this.authorName,
    this.authorEmail,
    this.authorAddress,
  });

  factory Post.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> source =
        (json['source'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    final int? id = json['id'] is int ? json['id'] as int : int.tryParse('${json['id']}');
    final String body = (json['body'] as String?) ?? '';
    return Post(
      id: id,
      title: (json['title'] as String?) ?? 'No title',
      description: (json['description'] as String?) ?? body,
      content: (json['content'] as String?) ?? body,
      url: (json['url'] as String?) ??
          (id != null ? 'https://jsonplaceholder.typicode.com/posts/$id' : ''),
      urlToImage: json['urlToImage'] as String?,
      publishedAt: json['publishedAt'] != null
          ? DateTime.tryParse(json['publishedAt'] as String)
          : null,
      sourceName: (source['name'] as String?) ?? 'JSONPlaceholder',
      authorName: json['authorName'] as String?,
      authorEmail: json['authorEmail'] as String?,
      authorAddress: json['authorAddress'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'id': id,
      'title': title,
      'description': description,
      'content': content,
      'url': url,
      'urlToImage': urlToImage,
      'publishedAt': publishedAt?.toIso8601String(),
      'sourceName': sourceName,
      'authorName': authorName,
      'authorEmail': authorEmail,
      'authorAddress': authorAddress,
    };
  }
}

