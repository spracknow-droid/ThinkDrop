import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';
import '../providers/memo_provider.dart';
import '../models/memo.dart';
import 'detail_screen.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // memoProvider를 통해 DB에 저장된 메모 목록을 실시간으로 감시(watch)합니다.
    final memos = ref.watch(memoProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('ThinkDrop', style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
        elevation: 0,
      ),
      // [원칙 4] SafeArea를 적용하여 시스템 UI와 콘텐츠가 겹치지 않게 보호합니다.
      body: SafeArea(
        child: memos.isEmpty
            ? Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.lightbulb_outline, size: 64.sp, color: Colors.grey),
              SizedBox(height: 16.h),
              Text(
                '첫 번째 생각을 떨어뜨려보세요.',
                style: TextStyle(fontSize: 16.sp, color: Colors.grey),
              ),
            ],
          ),
        )
            : ListView.builder(
          padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 10.h),
          itemCount: memos.length,
          itemBuilder: (context, index) {
            final memo = memos[index];
            return _MemoCard(memo: memo);
          },
        ),
      ),
      // 새 메모 작성을 위한 버튼
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const DetailScreen()),
          );
        },
        label: const Text('생각 더하기'),
        icon: const Icon(Icons.add_comment_rounded),
      ),
    );
  }
}

class _MemoCard extends ConsumerWidget {
  final Memo memo;
  const _MemoCard({required this.memo});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Card(
      margin: EdgeInsets.only(bottom: 12.h),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
      elevation: 1,
      child: ListTile(
        contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
        title: Text(
          memo.content.isEmpty ? '(내용 없음)' : memo.content,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16.sp),
        ),
        subtitle: Padding(
          padding: EdgeInsets.only(top: 8.h),
          child: Text(
            '최근 활동: ${DateFormat('MM/dd HH:mm').format(memo.lastActivityAt)}',
            style: TextStyle(fontSize: 12.sp, color: Colors.grey[600]),
          ),
        ),
        trailing: Icon(Icons.chevron_right, size: 20.sp),
        onTap: () {
          // 기존 메모 클릭 시 상세 화면으로 데이터 전달
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => DetailScreen(memo: memo)),
          );
        },
        // [원칙 5] 삭제 시 반드시 사용자 확인 다이얼로그 노출
        onLongPress: () => _showDeleteDialog(context, ref),
      ),
    );
  }

  void _showDeleteDialog(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('생각 삭제'),
        content: const Text('이 메모와 관련된 모든 댓글이 함께 삭제됩니다.\n계속하시겠습니까?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () {
              ref.read(memoProvider.notifier).deleteMemo(memo.id!);
              Navigator.pop(context);
            },
            child: const Text('삭제', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}