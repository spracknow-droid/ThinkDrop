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
      // 외래 키(Foreign Key) 활성화 (Cascade Delete를 위해 필수)
      onConfigure: (db) async => await db.execute('PRAGMA foreign_keys = ON'),
    );
  }

  Future _createDB(Database db, int version) async {
    // 1. 메모 테이블 생성
    await db.execute('''
      CREATE TABLE memos (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        content TEXT NOT NULL,
        created_at TEXT NOT NULL,
        last_activity_at TEXT NOT NULL
      )
    ''');

    // 2. 댓글 테이블 생성 (Cascade Delete 적용)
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

  // --- [추가된 기능] 데이터 조회 및 검색 로직 ---

  /// 본문과 댓글을 통합 검색하는 함수
  Future<List<Map<String, dynamic>>> searchMemosAndComments(String query) async {
    final db = await instance.database;

    // 메모 본문(m.content)이나 댓글 내용(c.content)에 검색어가 포함된 메모를 중복 없이(DISTINCT) 가져옵니다.
    // JOIN을 사용하여 두 테이블을 한 번에 훑습니다.
    return await db.rawQuery('''
      SELECT DISTINCT m.* FROM memos m
      LEFT JOIN comments c ON m.id = c.memo_id
      WHERE m.content LIKE ? OR c.content LIKE ?
      ORDER BY m.last_activity_at DESC
    ''', ['%$query%', '%$query%']);
  }

  /// 전체 메모 목록을 가져오는 함수 (검색어가 없을 때 사용)
  Future<List<Map<String, dynamic>>> getAllMemos() async {
    final db = await instance.database;
    return await db.query('memos', orderBy: 'last_activity_at DESC');
  }
}