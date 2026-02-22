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
    final result = await _db.getAllMemos(); // DatabaseHelper에 정의된 전체 조회 사용
    state = result.map((json) => Memo.fromMap(json)).toList();
  }

  // 2. 통합 검색 기능
  // 검색어가 있으면 검색 결과를, 없으면 전체 목록을 보여줍니다.
  Future<void> searchMemos(String query) async {
    if (query.isEmpty) {
      await refreshMemos(); // 검색어가 없으면 다시 전체 목록으로
      return;
    }

    // DatabaseHelper의 통합 검색 호출
    final result = await _db.searchMemosAndComments(query);
    state = result.map((json) => Memo.fromMap(json)).toList();
  }

  // 3. 메모 추가/수정 (본문 수정 시에만 호출됨)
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

  // 4. [수정됨] 댓글 추가 (메모의 수정 시간은 건드리지 않음)
  Future<void> addComment(Comment comment) async {
    final db = await _db.database;

    // 댓글만 저장합니다.
    // 기존에 부모 메모의 last_activity_at을 업데이트하던 로직을 제거했습니다.
    await db.insert('comments', comment.toMap());

    await refreshMemos();
  }

  // 5. 메모 삭제
  Future<void> deleteMemo(int id) async {
    final db = await _db.database;
    await db.delete('memos', where: 'id = ?', whereArgs: [id]);
    await refreshMemos();
  }
}