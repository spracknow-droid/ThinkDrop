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

  @override
  void initState() {
    super.initState();
    _currentMemoId = widget.memo?.id;
    _memoController = TextEditingController(text: widget.memo?.content ?? '');
    _commentController = TextEditingController();

    _memoFocusNode.addListener(() => setState(() {}));
    _commentFocusNode.addListener(() => setState(() {}));

    _loadComments();
  }

  @override
  void dispose() {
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

  void _autoSave(String content) {
    if (content.isEmpty) return;
    EasyDebounce.debounce('memo-saver', const Duration(milliseconds: 500), () async {
      final memo = Memo(
          id: _currentMemoId,
          content: content,
          createdAt: widget.memo?.createdAt ?? DateTime.now(),
          lastActivityAt: DateTime.now());
      final id = await ref.read(memoProvider.notifier).saveMemo(memo);
      if (_currentMemoId == null) setState(() => _currentMemoId = id);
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

  // 날짜 포맷팅 공통 함수
  String _formatDateTime(DateTime dt) {
    return "${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')} "
        "${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}:${dt.second.toString().padLeft(2, '0')}";
  }

  @override
  Widget build(BuildContext context) {
    final bool showDoneButton = _memoFocusNode.hasFocus;

    return Scaffold(
      appBar: AppBar(
        title: const Text('메모'),
        actions: [
          if (showDoneButton)
            TextButton(
              onPressed: () => _memoFocusNode.unfocus(),
              child: const Text('완료',
                  style: TextStyle(fontWeight: FontWeight.bold, color: Colors.deepPurple)),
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
                    // --- 본문 영역 ---
                    Padding(
                      padding: EdgeInsets.fromLTRB(20.w, 20.h, 20.w, 10.h),
                      child: TextField(
                        controller: _memoController,
                        focusNode: _memoFocusNode,
                        maxLines: null,
                        style: TextStyle(fontSize: 18.sp, height: 1.6),
                        decoration: const InputDecoration(
                          hintText: '여기에 생각을 떨어뜨리세요...',
                          border: InputBorder.none,
                        ),
                        onChanged: _autoSave,
                      ),
                    ),

                    // [수정된 부분] 작성 시점 및 최종 수정 시점 표시
                    if (widget.memo != null || _currentMemoId != null)
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: 20.w),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "작성 시점: ${_formatDateTime(widget.memo?.createdAt ?? DateTime.now())}",
                              style: TextStyle(fontSize: 11.sp, color: Colors.grey[500]),
                            ),
                            SizedBox(height: 2.h),
                            Text(
                              "최종 수정: ${_formatDateTime(widget.memo?.lastActivityAt ?? DateTime.now())}",
                              style: TextStyle(
                                  fontSize: 11.sp,
                                  color: Colors.grey[500],
                                  fontWeight: FontWeight.w500),
                            ),
                          ],
                        ),
                      ),

                    SizedBox(height: 15.h),
                    const Divider(),

                    // --- 댓글 영역 ---
                    _buildCommentSection(),
                  ],
                ),
              ),
            ),
            if (!_memoFocusNode.hasFocus) _buildCommentInput(),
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
              style: TextStyle(
                  fontWeight: FontWeight.bold, fontSize: 14.sp, color: Colors.deepPurple)),
          SizedBox(height: 12.h),
          ..._comments.map((c) => Container(
            width: double.infinity,
            margin: EdgeInsets.only(bottom: 8.h),
            padding: EdgeInsets.all(12.w),
            decoration: BoxDecoration(
                color: Colors.grey[100], borderRadius: BorderRadius.circular(12.r)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(c.content, style: TextStyle(fontSize: 14.sp)),
                SizedBox(height: 6.h),
                Text(
                  _formatDateTime(c.createdAt),
                  style: TextStyle(fontSize: 11.sp, color: Colors.grey[600]),
                ),
              ],
            ),
          )),
          if (_comments.isEmpty) const Center(child: Text('아직 추가된 생각이 없습니다.')),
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
        boxShadow: [
          BoxShadow(color: Colors.black12, blurRadius: 4.r, offset: const Offset(0, -2))
        ],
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
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(25.r), borderSide: BorderSide.none),
                contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
              ),
              enabled: _currentMemoId != null,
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