import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:easy_debounce/easy_debounce.dart';
import '../models/memo.dart';
import '../models/comment.dart';
import '../providers/memo_provider.dart';
import '../core/database_helper.dart';

class DetailScreen extends ConsumerStatefulWidget {
  final Memo? memo;
  const DetailScreen({super.key, this.memo});

  @override
  ConsumerState<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends ConsumerState<DetailScreen> {
  late TextEditingController _memoController;
  late TextEditingController _commentController;
  final FocusNode _memoFocusNode = FocusNode();
  final FocusNode _commentFocusNode = FocusNode();
  int? _currentMemoId;
  List<Comment> _comments = [];

  DateTime? _lastModified;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _currentMemoId = widget.memo?.id;
    _memoController = TextEditingController(text: widget.memo?.content ?? '');
    _commentController = TextEditingController();
    _lastModified = widget.memo?.lastActivityAt;

    _memoFocusNode.addListener(() => setState(() {}));
    _commentFocusNode.addListener(() => setState(() {}));

    _loadComments();
  }

  @override
  void dispose() {
    // [보안책 1] 화면을 나갈 때(뒤로가기 등) 아직 실행되지 않은 저장 예약이 있다면 즉시 실행합니다.
    EasyDebounce.fire('memo-saver');

    _memoFocusNode.dispose();
    _commentFocusNode.dispose();
    _memoController.dispose();
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _loadComments() async {
    if (_currentMemoId == null) return;
    final db = await DatabaseHelper.instance.database;
    final result = await db.query('comments',
        where: 'memo_id = ?', whereArgs: [_currentMemoId], orderBy: 'created_at DESC');
    setState(() {
      _comments = result.map((json) => Comment.fromMap(json)).toList();
    });
  }

  // [수정] 실제 저장 로직을 별도 함수로 분리하여 재사용성을 높였습니다.
  Future<void> _performSave() async {
    final content = _memoController.text;
    if (content.isEmpty) return;

    if (mounted && !_isSaving) setState(() => _isSaving = true);

    final now = DateTime.now();
    final memo = Memo(
        id: _currentMemoId,
        content: content,
        createdAt: widget.memo?.createdAt ?? now,
        lastActivityAt: now);

    final id = await ref.read(memoProvider.notifier).saveMemo(memo);

    if (mounted) {
      setState(() {
        _currentMemoId = id;
        _lastModified = now;
        _isSaving = false;
      });
      // 메모가 처음 생성된 직후라면 댓글 목록 섹션을 활성화하기 위해 초기화합니다.
      if (widget.memo == null && _comments.isEmpty) _loadComments();
    }
  }

  void _autoSave(String content) {
    if (content.isEmpty) return;

    if (!_isSaving) setState(() => _isSaving = true);

    // [수정] 비즈니스 로직을 _performSave로 넘겨 디바운스 처리합니다.
    EasyDebounce.debounce('memo-saver', const Duration(milliseconds: 500), () async {
      await _performSave();
    });
  }

  void _addComment() async {
    if (_commentController.text.isEmpty || _currentMemoId == null) return;
    final comment = Comment(
        memoId: _currentMemoId!, content: _commentController.text, createdAt: DateTime.now());

    await ref.read(memoProvider.notifier).addComment(comment);

    _commentController.clear();
    _commentFocusNode.unfocus();
    _loadComments();
  }

  // ... (기타 삭제/수정/다이얼로그 로직은 이전과 동일) ...
  Future<void> _deleteComment(int commentId) async {
    final db = await DatabaseHelper.instance.database;
    await db.delete('comments', where: 'id = ?', whereArgs: [commentId]);
    _loadComments();
  }

  void _showDeleteConfirmDialog(int commentId) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('삭제 확인'),
        content: const Text('정말 이 내용을 삭제하시겠습니까?\n삭제된 내용은 복구할 수 없습니다.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('취소', style: TextStyle(color: Colors.grey))),
          TextButton(onPressed: () { _deleteComment(commentId); Navigator.pop(context); }, child: const Text('삭제', style: TextStyle(color: Colors.red))),
        ],
      ),
    );
  }

  Future<void> _updateComment(int commentId, String newContent) async {
    final db = await DatabaseHelper.instance.database;
    await db.update('comments', {'content': newContent}, where: 'id = ?', whereArgs: [commentId]);
    _loadComments();
  }

  void _showEditDialog(Comment comment) {
    final editController = TextEditingController(text: comment.content);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('생각 수정'),
        content: TextField(controller: editController, maxLines: null, decoration: const InputDecoration(hintText: "수정할 내용을 입력하세요")),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('취소')),
          TextButton(onPressed: () { if (editController.text.isNotEmpty) { _updateComment(comment.id!, editController.text); Navigator.pop(context); } }, child: const Text('저장')),
        ],
      ),
    );
  }

  void _showCommentOptions(Comment comment) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(leading: const Icon(Icons.edit, color: Colors.blue), title: const Text('수정하기'), onTap: () { Navigator.pop(context); _showEditDialog(comment); }),
            ListTile(leading: const Icon(Icons.delete, color: Colors.red), title: const Text('삭제하기'), onTap: () { Navigator.pop(context); _showDeleteConfirmDialog(comment.id!); }),
          ],
        ),
      ),
    );
  }

  String _formatDateTime(DateTime dt) {
    return "${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')} "
        "${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}:${dt.second.toString().padLeft(2, '0')}";
  }

  @override
  Widget build(BuildContext context) {
    final bool showDoneButton = _memoFocusNode.hasFocus;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isSaving ? '저장 중...' : '메모'),
        actions: [
          if (showDoneButton)
            TextButton(
              onPressed: () {
                _memoFocusNode.unfocus();
                // [보안책 2] 완료 버튼을 누르는 순간 디바운스를 건너뛰고 즉시 저장을 실행합니다.
                EasyDebounce.fire('memo-saver');
              },
              child: const Text('완료', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.deepPurple)),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: EdgeInsets.fromLTRB(20.w, 20.h, 20.w, 10.h),
                      child: TextField(
                        controller: _memoController,
                        focusNode: _memoFocusNode,
                        maxLines: null,
                        style: TextStyle(fontSize: 18.sp, height: 1.6),
                        decoration: const InputDecoration(
                            hintText: '여기에 생각을 놓아 두세요.',
                            border: InputBorder.none
                        ),
                        onChanged: _autoSave,
                      ),
                    ),
                    if (_currentMemoId != null)
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: 20.w),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text("작성 시점: ${_formatDateTime(widget.memo?.createdAt ?? DateTime.now())}",
                                style: TextStyle(fontSize: 11.sp, color: Colors.grey[500])),
                            SizedBox(height: 2.h),
                            Text("최종 수정: ${_formatDateTime(_lastModified ?? DateTime.now())}",
                                style: TextStyle(fontSize: 11.sp, color: Colors.grey[500], fontWeight: FontWeight.w500)),
                          ],
                        ),
                      ),
                    if (_currentMemoId != null) ...[
                      SizedBox(height: 15.h),
                      const Divider(),
                      _buildCommentSection(),
                    ],
                  ],
                ),
              ),
            ),
            if (!_memoFocusNode.hasFocus && _currentMemoId != null)
              _buildCommentInput(),
          ],
        ),
      ),
    );
  }

  Widget _buildCommentSection() {
    return Padding(
      padding: EdgeInsets.all(20.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('확장된 생각들 (${_comments.length})',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14.sp, color: Colors.deepPurple)),
          SizedBox(height: 12.h),
          ..._comments.map((c) => GestureDetector(
            onLongPress: () => _showCommentOptions(c),
            child: Container(
              width: double.infinity,
              margin: EdgeInsets.only(bottom: 8.h),
              padding: EdgeInsets.all(12.w),
              decoration: BoxDecoration(color: Colors.grey[100], borderRadius: BorderRadius.circular(12.r)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(c.content, style: TextStyle(fontSize: 14.sp)),
                  SizedBox(height: 6.h),
                  Text(_formatDateTime(c.createdAt), style: TextStyle(fontSize: 11.sp, color: Colors.grey[600])),
                ],
              ),
            ),
          )),
          if (_comments.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(child: Text('아직 추가된 생각이 없습니다.', style: TextStyle(color: Colors.grey))),
            ),
          SizedBox(height: 20.h),
        ],
      ),
    );
  }

  Widget _buildCommentInput() {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 10.h),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 4.r, offset: const Offset(0, -2))],
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _commentController,
              focusNode: _commentFocusNode,
              decoration: InputDecoration(
                hintText: '생각 더하기...',
                filled: true,
                fillColor: Colors.grey[100],
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(25.r), borderSide: BorderSide.none),
                contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
              ),
            ),
          ),
          SizedBox(width: 8.w),
          IconButton(
            onPressed: _addComment,
            icon: const Icon(Icons.send_rounded, color: Colors.deepPurple),
          ),
        ],
      ),
    );
  }
}