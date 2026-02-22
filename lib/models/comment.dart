class Comment {
  final int? id;
  final int memoId; // 부모 메모와의 연결 고리
  final String content;
  final DateTime createdAt;

  Comment({
    this.id,
    required this.memoId,
    required this.content,
    required this.createdAt,
  });

  factory Comment.fromMap(Map<String, dynamic> json) => Comment(
    id: json['id'],
    memoId: json['memo_id'],
    content: json['content'],
    createdAt: DateTime.parse(json['created_at']),
  );

  Map<String, dynamic> toMap() => {
    'id': id,
    'memo_id': memoId,
    'content': content,
    'created_at': createdAt.toIso8601String(),
  };
}