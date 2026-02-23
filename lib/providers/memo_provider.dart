import 'package:flutter/foundation.dart'; // debugPrint용
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart'; // ConflictAlgorithm 사용용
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
    try {
      final result = await _db.getAllMemos();
      state = result.map((json) => Memo.fromMap(json)).toList();
    } catch (e) {
      debugPrint("메모 목록 갱신 실패: $e");
    }
  }

  // 2. 통합 검색 기능
  Future<void> searchMemos(String query) async {
    if (query.isEmpty) {
      await refreshMemos();
      return;
    }

    try {
      final result = await _db.searchMemosAndComments(query);
      state = result.map((json) => Memo.fromMap(json)).toList();
    } catch (e) {
      debugPrint("검색 실패: $e");
    }
  }

  // 3. 메모 추가/수정 (트랜잭션 및 충돌 방지 로직 적용)
  Future<int> saveMemo(Memo memo) async {
    final db = await _db.database;
    int savedId;

    try {
      // [핵심 수정] 트랜잭션을 사용하여 쓰기 작업이 중단되지 않도록 보장합니다.
      savedId = await db.transaction((txn) async {
        if (memo.id == null) {
          // 신규 작성
          return await txn.insert(
            'memos',
            memo.toMap(),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        } else {
          // 수정
          await txn.update(
            'memos',
            memo.toMap(),
            where: 'id = ?',
            whereArgs: [memo.id],
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
          return memo.id!;
        }
      });

      // [핵심 수정] DB 쓰기가 완전히 끝난 것을 확인(await)한 후 UI를 갱신합니다.
      await refreshMemos();
      return savedId;
    } catch (e) {
      debugPrint("메모 저장 중 치명적 에러: $e");
      rethrow; // 에러를 UI(DetailScreen)로 던져서 _isSaving 상태 등을 해제하게 함
    }
  }

  // 4. 댓글 추가
  Future<void> addComment(Comment comment) async {
    try {
      final db = await _db.database;
      await db.insert(
        'comments',
        comment.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      // 댓글 추가 후에도 목록의 '최근 활동 시간' 정렬을 위해 갱신 필요
      await refreshMemos();
    } catch (e) {
      debugPrint("댓글 추가 실패: $e");
    }
  }

  // 5. 메모 삭제
  Future<void> deleteMemo(int id) async {
    try {
      final db = await _db.database;
      // 외래키 ON DELETE CASCADE 설정으로 관련 댓글은 자동 삭제됨
      await db.delete('memos', where: 'id = ?', whereArgs: [id]);
      await refreshMemos();
    } catch (e) {
      debugPrint("메모 삭제 실패: $e");
    }
  }
}