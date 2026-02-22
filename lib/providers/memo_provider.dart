import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/memo.dart';
import '../models/comment.dart';
import '../core/database_helper.dart';

// 앱 전체에서 메모 목록을 관리하는 공급자(Provider)
final memoProvider = StateNotifierProvider<MemoNotifier, List<Memo>>((ref) {
  return MemoNotifier();
});

class MemoNotifier extends StateNotifier<List<Memo>> {
  MemoNotifier() : super([]) {
    refreshMemos(); // 시작하자마자 DB에서 메모 불러오기
  }

  final _db = DatabaseHelper.instance;

  // 1. 메모 불러오기 (최신 활동 순으로 정렬)
  Future<void> refreshMemos() async {
    final result = await _db.getAllMemos(); // DatabaseHelper에 추가한 getAllMemos 사용
    state = result.map((json) => Memo.fromMap(json)).toList();
  }

  // 2. [신규 추가] 통합 검색 기능
  // 검색어가 있으면 검색 결과를, 없으면 전체 목록을 보여줍니다.
  Future<void> searchMemos(String query) async {
    if (query.isEmpty) {
      await refreshMemos(); // 검색어가 없으면 다시 전체 목록으로
      return;
    }

    // DatabaseHelper에 새로 만든 searchMemosAndComments 호출
    final result = await _db.searchMemosAndComments(query);
    state = result.map((json) => Memo.fromMap(json)).toList();
  }

  // 3. 메모 추가/수정 (자동 저장을 위해 호출될 함수)
  Future<int> saveMemo(Memo memo) async {
    final db = await _db.database;
    int id;
    if (memo.id == null) {
      id = await db.insert('memos', memo.toMap());
    } else {
      id = await db.update('memos', memo.toMap(), where: 'id = ?', whereArgs: [memo.id]);
    }
    await refreshMemos();
    return id;
  }

  // 4. 댓글 추가 (추가 시 부모 메모의 last_activity_at을 갱신하여 최상단으로 올림)
  Future<void> addComment(Comment comment) async {
    final db = await _db.database;
    await db.insert('comments', comment.toMap());

    // 부모 메모의 활동 시간 업데이트 (스마트 정렬의 핵심)
    await db.update(
      'memos',
      {'last_activity_at': DateTime.now().toIso8601String()},
      where: 'id = ?',
      whereArgs: [comment.memoId],
    );

    await refreshMemos();
  }

  // 5. 메모 삭제 (Cascade Delete 작동으로 댓글도 자동 삭제됨)
  Future<void> deleteMemo(int id) async {
    final db = await _db.database;
    await db.delete('memos', where: 'id = ?', whereArgs: [id]);
    await refreshMemos();
  }
}