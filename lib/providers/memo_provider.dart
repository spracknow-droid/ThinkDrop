import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';
import '../models/memo.dart';
import '../models/comment.dart';
import '../core/database_helper.dart';

final memoProvider = StateNotifierProvider<MemoNotifier, List<Memo>>((ref) {
  return MemoNotifier();
});

class MemoNotifier extends StateNotifier<List<Memo>> {
  MemoNotifier() : super([]) {
    _init();
  }

  final _db = DatabaseHelper.instance;

  Future<void> _init() async {
    await refreshMemos();
    // 배포 시에는 로그를 찍지 않고 조용히 용량 최적화(공간 회수)만 수행합니다.
    try {
      await _db.database.then((db) => db.execute('VACUUM'));
    } catch (e) {
      debugPrint("Database optimization error: $e");
    }
  }

  Future<void> refreshMemos() async {
    try {
      final result = await _db.getAllMemos();
      state = result.map((json) => Memo.fromMap(json)).toList();
    } catch (e) {
      debugPrint("메모 목록 갱신 실패: $e");
    }
  }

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

  Future<int> saveMemo(Memo memo) async {
    final db = await _db.database;
    int savedId;
    try {
      savedId = await db.transaction((txn) async {
        if (memo.id == null) {
          return await txn.insert(
            'memos',
            memo.toMap(),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        } else {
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
      await refreshMemos();
      return savedId;
    } catch (e) {
      debugPrint("메모 저장 중 치명적 에러: $e");
      rethrow;
    }
  }

  // --- 댓글 관련 로직 ---
  Future<List<Comment>> getComments(int memoId) async {
    try {
      final result = await _db.getCommentsByMemoId(memoId);
      return result.map((json) => Comment.fromMap(json)).toList();
    } catch (e) {
      debugPrint("댓글 불러오기 실패: $e");
      return [];
    }
  }

  Future<void> addComment(Comment comment) async {
    try {
      await _db.insertComment(comment.toMap());
      await refreshMemos();
    } catch (e) {
      debugPrint("댓글 추가 실패: $e");
    }
  }

  Future<void> updateComment(int commentId, String content) async {
    try {
      await _db.updateComment(commentId, content);
      await refreshMemos();
    } catch (e) {
      debugPrint("댓글 수정 실패: $e");
    }
  }

  Future<void> deleteComment(int commentId) async {
    try {
      await _db.deleteComment(commentId);
      await refreshMemos();
    } catch (e) {
      debugPrint("댓글 삭제 실패: $e");
    }
  }

  Future<void> deleteMemo(int id) async {
    try {
      final db = await _db.database;
      await db.delete('memos', where: 'id = ?', whereArgs: [id]);
      await refreshMemos();
    } catch (e) {
      debugPrint("메모 삭제 실패: $e");
    }
  }
}
