class Memo {
  final int? id;
  final String content;
  final DateTime createdAt;
  final DateTime lastActivityAt;

  // DB에서 가져온 원본 데이터를 보관 (가상 컬럼 보존용)
  // null이 될 수 있도록 ?를 붙이고 기본값을 설정합니다.
  final Map<String, dynamic>? _rawMap;

  Memo({
    this.id,
    required this.content,
    required this.createdAt,
    required this.lastActivityAt,
    Map<String, dynamic>? rawMap,
  }) : _rawMap = rawMap;

  // DB(Map 형식)에서 데이터를 가져와서 Memo 객체로 변환
  factory Memo.fromMap(Map<String, dynamic> json) => Memo(
    id: json['id'],
    content: json['content'],
    createdAt: DateTime.parse(json['created_at']),
    lastActivityAt: DateTime.parse(json['last_activity_at']),
    rawMap: json, // DB에서 온 데이터 전체를 보관
  );

  // Memo 객체를 DB에 저장하거나 UI에서 사용할 때 Map으로 변환
  Map<String, dynamic> toMap() {
    return {
      ...?_rawMap, // _rawMap이 null이 아니면 펼쳐서 넣고, null이면 무시합니다 (Spread operator)
      'id': id,
      'content': content,
      'created_at': createdAt.toIso8601String(),
      'last_activity_at': lastActivityAt.toIso8601String(),
    };
  }
}