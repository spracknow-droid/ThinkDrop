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
      onConfigure: (db) async => await db.execute('PRAGMA foreign_keys = ON'),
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

  // --- 메모 관련 쿼리 ---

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

  // --- 댓글 관련 쿼리 (신규 추가 및 정리) ---

  Future<List<Map<String, dynamic>>> getCommentsByMemoId(int memoId) async {
    final db = await database;
    // [수정 완료] whereArgs를 정확히 전달하여 쿼리가 정상 동작하도록 함
    return await db.query(
      'comments',
      where: 'memo_id = ?',
      whereArgs: [memoId],
      orderBy: 'created_at DESC',
    );
  }

  Future<int> insertComment(Map<String, dynamic> row) async {
    final db = await database;
    return await db.insert('comments', row, conflictAlgorithm: ConflictAlgorithm.replace);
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
