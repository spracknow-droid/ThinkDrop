import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:easy_debounce/easy_debounce.dart'; // 원칙 1: Debounce 라이브러리
import '../models/memo.dart';
import '../models/comment.dart';
import '../providers/memo_provider.dart';
import '../core/database_helper.dart';

class DetailScreen extends ConsumerStatefulWidget {
  final Memo? memo; // null이면 새 메모 작성, 아니면 기존 메모 수정

  const DetailScreen({super.key, this.memo});

  @override
  ConsumerState<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends ConsumerState<DetailScreen> {
  late TextEditingController _memoController;
  late TextEditingController _commentController;
  int? _currentMemoId;
  List<Comment> _comments = [];

  @override
  void initState() {
    super.initState();
    _currentMemoId = widget.memo?.id;
    _memoController = TextEditingController(text: widget.memo?.content ?? '');
    _commentController = TextEditingController();
    _loadComments();
  }

  // 댓글 목록 불러오기
  Future<void> _loadComments() async {
    if (_currentMemoId == null) return;
    final db = await DatabaseHelper.instance.database;
    final result = await db.query(
      'comments',
      where: 'memo_id = ?',
      whereArgs: [_currentMemoId],
      orderBy: 'created_at DESC',
    );
    setState(() {
      _comments = result.map((json) => Comment.fromMap(json)).toList();
    });
  }

  // [원칙 1] 자동 저장 로직 (Debounce 적용)
  void _autoSave(String content) {
    if (content.isEmpty) return;

    EasyDebounce.debounce(
      'memo-saver', // 고유 ID
      const Duration(milliseconds: 500), // 0.5초 대기
          () async {
        final memo = Memo(
          id: _currentMemoId,
          content: content,
          createdAt: widget.memo?.createdAt ?? DateTime.now(),
          lastActivityAt: DateTime.now(),
        );

        final id = await ref.read(memoProvider.notifier).saveMemo(memo);
        if (_currentMemoId == null) {
          setState(() => _currentMemoId = id);
        }
      },
    );
  }

  // [원칙 2] 댓글 추가 로직
  void _addComment() async {
    if (_commentController.text.isEmpty || _currentMemoId == null) return;

    final comment = Comment(
      memoId: _currentMemoId!,
      content: _commentController.text,
      createdAt: DateTime.now(),
    );

    await ref.read(memoProvider.notifier).addComment(comment);
    _commentController.clear();
    _loadComments(); // 댓글 목록 갱신
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('생각 확장')),
      body: SafeArea( // 원칙 4: 시스템 UI 가림 방지
        child: Column(
          children: [
            // 메모 입력 영역
            Padding(
              padding: EdgeInsets.all(16.w),
              child: TextField(
                controller: _memoController,
                maxLines: null, // 내용에 따라 줄바꿈
                style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.w500),
                decoration: const InputDecoration(
                  hintText: '여기에 생각을 떨어뜨리세요...',
                  border: InputBorder.none,
                ),
                onChanged: _autoSave, // 입력할 때마다 자동 저장 호출
              ),
            ),
            const Divider(),
            // 댓글 목록 영역
            Expanded(
              child: ListView.builder(
                padding: EdgeInsets.symmetric(horizontal: 16.w),
                itemCount: _comments.length,
                itemBuilder: (context, index) {
                  final comment = _comments[index];
                  return ListTile(
                    leading: const Icon(Icons.subdirectory_arrow_right),
                    title: Text(comment.content),
                    subtitle: Text(comment.createdAt.toString().substring(0, 16)),
                  );
                },
              ),
            ),
            // [원칙 4] 하단 댓글 입력창 (키보드 대응)
            _buildCommentInput(),
          ],
        ),
      ),
    );
  }

  Widget _buildCommentInput() {
    return Container(
      padding: EdgeInsets.only(
          left: 16.w, right: 8.w, top: 8.h,
          bottom: MediaQuery.of(context).viewInsets.bottom + 8.h // 키보드 높이만큼 패딩 추가
      ),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 4.r)],
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _commentController,
              decoration: const InputDecoration(
                hintText: '생각 더하기...',
                border: InputBorder.none,
              ),
              enabled: _currentMemoId != null, // 본문이 먼저 저장되어야 댓글 가능
            ),
          ),
          IconButton(
            onPressed: _addComment,
            icon: const Icon(Icons.send, color: Colors.deepPurple),
          ),
        ],
      ),
    );
  }
}