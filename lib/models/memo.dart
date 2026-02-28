class Memo {
  final int? id;
  final String content;
  final DateTime createdAt;
  final DateTime lastActivityAt;

  // UI 표시용 가상 컬럼 (DB 저장 대상 아님)
  final DateTime? effectiveLastActivity;

  Memo({
    this.id,
    required this.content,
    required this.createdAt,
    required this.lastActivityAt,
    this.effectiveLastActivity,
  });

  // DB에서 가져온 데이터를 객체로 변환
  factory Memo.fromMap(Map<String, dynamic> json) {
    return Memo(
      id: json['id'],
      content: json['content'],
      createdAt: DateTime.parse(json['created_at']),
      lastActivityAt: DateTime.parse(json['last_activity_at']),
      // 가상 컬럼이 있으면 파싱, 없으면 lastActivityAt 사용
      effectiveLastActivity: json['effective_last_activity'] != null
          ? DateTime.parse(json['effective_last_activity'])
          : DateTime.parse(json['last_activity_at']),
    );
  }

  // DB에 저장할 데이터만 선별 (용량 및 성능 최적화)
  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'content': content,
      'created_at': createdAt.toIso8601String(),
      'last_activity_at': lastActivityAt.toIso8601String(),
      // 'effective_last_activity'는 DB 컬럼이 아니므로 저장하지 않음
    };
  }
}
