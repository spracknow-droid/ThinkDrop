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

  // --- [핵심 수정] 본문 수정 시간과 최신 댓글 시간 중 더 늦은 시간을 '활동 시간'으로 정의합니다. ---

  /// 본문과 댓글을 통합 검색하는 함수
  Future<List<Map<String, dynamic>>> searchMemosAndComments(String query) async {
    final db = await instance.database;

    // 1. 메모 본문과 댓글 시간을 비교하여 더 큰 값을 'effective_last_activity'로 정의합니다.
    // 2. WHERE 절에서 본문 혹은 댓글에 키워드가 있는 메모를 필터링합니다.
    return await db.rawQuery('''
      SELECT DISTINCT m.*, 
      (SELECT MAX(t) FROM (SELECT m.last_activity_at AS t UNION SELECT MAX(c.created_at) FROM comments c WHERE c.memo_id = m.id)) as effective_last_activity
      FROM memos m
      LEFT JOIN comments c ON m.id = c.memo_id
      WHERE m.content LIKE ? OR c.content LIKE ?
      ORDER BY effective_last_activity DESC
    ''', ['%$query%', '%$query%']);
  }

  /// 전체 메모 목록을 가져오는 함수 (정렬 기준 강화)
  Future<List<Map<String, dynamic>>> getAllMemos() async {
    final db = await instance.database;

    // 모든 메모에 대해 '본문 수정일'과 '최신 댓글일' 중 더 늦은 시간을 계산하여 정렬합니다.
    return await db.rawQuery('''
      SELECT m.*, 
      (SELECT MAX(t) FROM (SELECT m.last_activity_at AS t UNION SELECT MAX(c.created_at) FROM comments c WHERE c.memo_id = m.id)) as effective_last_activity
      FROM memos m
      ORDER BY effective_last_activity DESC
    ''');
  }
}