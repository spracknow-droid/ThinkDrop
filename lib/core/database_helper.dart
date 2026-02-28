import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('thinkdrop.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 1,
      onCreate: _createDB,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
        // 용량 최적화: 삭제된 공간을 재사용하도록 설정
        await db.execute('PRAGMA auto_vacuum = FULL');
      },
    );
  }

  Future _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE memos (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        content TEXT NOT NULL,
        created_at TEXT NOT NULL,
        last_activity_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE comments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        memo_id INTEGER NOT NULL,
        content TEXT NOT NULL,
        created_at TEXT NOT NULL,
        FOREIGN KEY (memo_id) REFERENCES memos (id) ON DELETE CASCADE
      )
    ''');
  }

  // 물리적 공간 최적화 실행 (필요 시 호출)
  Future<void> vacuum() async {
    final db = await database;
    await db.execute('VACUUM');
  }

  // --- 메모 및 댓글 쿼리 (이전과 동일하되 로직 유지) ---
  Future<List<Map<String, dynamic>>> getAllMemos() async {
    final db = await database;
    return await db.rawQuery('''
      SELECT m.*, 
      (SELECT MAX(t) FROM (SELECT m.last_activity_at AS t UNION SELECT MAX(c.created_at) FROM comments c WHERE c.memo_id = m.id)) as effective_last_activity
      FROM memos m
      ORDER BY effective_last_activity DESC
    ''');
  }

  Future<List<Map<String, dynamic>>> searchMemosAndComments(String query) async {
    final db = await database;
    return await db.rawQuery('''
      SELECT DISTINCT m.*, 
      (SELECT MAX(t) FROM (SELECT m.last_activity_at AS t UNION SELECT MAX(c.created_at) FROM comments c WHERE c.memo_id = m.id)) as effective_last_activity
      FROM memos m
      LEFT JOIN comments c ON m.id = c.memo_id
      WHERE m.content LIKE ? OR c.content LIKE ?
      ORDER BY effective_last_activity DESC
    ''', ['%$query%', '%$query%']);
  }

  Future<List<Map<String, dynamic>>> getCommentsByMemoId(int memoId) async {
    final db = await database;
    return await db.query('comments', where: 'memo_id = ?', whereArgs: [memoId], orderBy: 'created_at DESC');
  }

  Future<int> insertComment(Map<String, dynamic> row) async {
    final db = await database;
    return await db.insert('comments', row);
  }

  Future<int> updateComment(int id, String content) async {
    final db = await database;
    return await db.update('comments', {'content': content}, where: 'id = ?', whereArgs: [id]);
  }

  Future<int> deleteComment(int id) async {
    final db = await database;
    return await db.delete('comments', where: 'id = ?', whereArgs: [id]);
  }
}
