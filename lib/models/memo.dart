class Memo {
  final int? id;
  final String content;
  final DateTime createdAt;
  final DateTime lastActivityAt; // 정렬의 핵심 기준

  Memo({
    this.id,
    required this.content,
    required this.createdAt,
    required this.lastActivityAt,
  });

  // DB(Map 형식)에서 데이터를 가져와서 Memo 객체로 변환
  factory Memo.fromMap(Map<String, dynamic> json) => Memo(
    id: json['id'],
    content: json['content'],
    createdAt: DateTime.parse(json['created_at']),
    lastActivityAt: DateTime.parse(json['last_activity_at']),
  );

  // Memo 객체를 DB에 저장하기 위해 Map 형식으로 변환
  Map<String, dynamic> toMap() => {
    'id': id,
    'content': content,
    'created_at': createdAt.toIso8601String(),
    'last_activity_at': lastActivityAt.toIso8601String(),
  };
}