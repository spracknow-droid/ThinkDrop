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

  void _autoSave(String content) {
    if (content.isEmpty) return;

    EasyDebounce.debounce(
      'memo-saver',
      const Duration(milliseconds: 500),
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

  void _addComment() async {
    if (_commentController.text.isEmpty || _currentMemoId == null) return;

    final comment = Comment(
      memoId: _currentMemoId!,
      content: _commentController.text,
      createdAt: DateTime.now(),
    );

    await ref.read(memoProvider.notifier).addComment(comment);
    _commentController.clear();
    _loadComments();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('생각 확장'),
        elevation: 0,
      ),
      body: SafeArea(
        child: Column(
          children: [
            // [해결 핵심] 본문 영역과 댓글 영역을 포함한 스크롤 가능한 공간
            Expanded(
              child: CustomScrollView(
                slivers: [
                  // 1. 메모 본문 입력 영역
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.all(20.w),
                      child: TextField(
                        controller: _memoController,
                        maxLines: null, // 무제한 줄바꿈
                        keyboardType: TextInputType.multiline,
                        style: TextStyle(fontSize: 18.sp, height: 1.6, fontWeight: FontWeight.w500),
                        decoration: const InputDecoration(
                          hintText: '여기에 생각을 떨어뜨리세요...',
                          border: InputBorder.none,
                          isDense: true,
                        ),
                        onChanged: _autoSave,
                      ),
                    ),
                  ),

                  // 구분선
                  const SliverToBoxAdapter(child: Divider()),

                  // 댓글 레이블
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 10.h),
                      child: Text(
                        '확장된 생각들 (${_comments.length})',
                        style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.bold, color: Colors.deepPurple),
                      ),
                    ),
                  ),

                  // 2. 댓글 목록 영역 (SliverList 사용으로 전체 스크롤 통합)
                  _comments.isEmpty
                      ? SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.all(40.w),
                      child: const Center(child: Text('아직 추가된 생각이 없습니다.')),
                    ),
                  )
                      : SliverList(
                    delegate: SliverChildBuilderDelegate(
                          (context, index) {
                        final comment = _comments[index];
                        return Container(
                          margin: EdgeInsets.symmetric(horizontal: 16.w, vertical: 4.h),
                          decoration: BoxDecoration(
                            color: Colors.grey[100],
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                          child: ListTile(
                            leading: const Icon(Icons.subdirectory_arrow_right, size: 20),
                            title: Text(comment.content),
                            subtitle: Text(
                              comment.createdAt.toString().substring(5, 16),
                              style: TextStyle(fontSize: 11.sp),
                            ),
                          ),
                        );
                      },
                      childCount: _comments.length,
                    ),
                  ),

                  // 하단 여백 (댓글 입력창에 가리지 않게)
                  SliverToBoxAdapter(child: SizedBox(height: 80.h)),
                ],
              ),
            ),

            // 3. 하단 댓글 입력창 (고정)
            _buildCommentInput(),
          ],
        ),
      ),
    );
  }

  Widget _buildCommentInput() {
    return Container(
      padding: EdgeInsets.only(
          left: 16.w, right: 8.w, top: 10.h,
          bottom: MediaQuery.of(context).viewInsets.bottom + 10.h
      ),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 8.r, offset: const Offset(0, -2))],
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _commentController,
              decoration: InputDecoration(
                hintText: _currentMemoId == null ? '본문을 입력하면 댓글을 달 수 있습니다.' : '생각 더하기...',
                border: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(horizontal: 12.w),
              ),
              enabled: _currentMemoId != null,
            ),
          ),
          IconButton(
            onPressed: _addComment,
            icon: Icon(
                Icons.send_rounded,
                color: _currentMemoId != null ? Colors.deepPurple : Colors.grey
            ),
          ),
        ],
      ),
    );
  }
}