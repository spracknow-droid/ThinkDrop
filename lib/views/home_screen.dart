import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';
import 'package:easy_debounce/easy_debounce.dart'; // [추가] 검색 최적화를 위해 필요
import '../providers/memo_provider.dart';
import '../models/memo.dart';
import 'detail_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // memoProvider를 통해 검색 결과 혹은 전체 목록을 실시간으로 감시합니다.
    final memos = ref.watch(memoProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('ThinkDrop', style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
        elevation: 0,
      ),
      body: SafeArea(
        child: Column(
          children: [
            // --- [추가] 검색창 영역 ---
            Padding(
              padding: EdgeInsets.fromLTRB(16.w, 10.h, 16.w, 10.h),
              child: TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: '메모나 댓글 내용을 검색하세요',
                  prefixIcon: const Icon(Icons.search, color: Colors.deepPurple),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      _searchController.clear();
                      ref.read(memoProvider.notifier).searchMemos('');
                    },
                  )
                      : null,
                  filled: true,
                  fillColor: Colors.grey[100],
                  contentPadding: EdgeInsets.symmetric(vertical: 0, horizontal: 16.w),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(15.r),
                    borderSide: BorderSide.none,
                  ),
                ),
                onChanged: (value) {
                  // 사용자가 입력을 멈추고 300ms(0.3초) 후에 검색 실행
                  EasyDebounce.debounce(
                    'search-debounce',
                    const Duration(milliseconds: 300),
                        () => ref.read(memoProvider.notifier).searchMemos(value),
                  );
                  setState(() {}); // X 아이콘 표시 여부를 위해 상태 갱신
                },
              ),
            ),

            // --- 메모 목록 영역 ---
            Expanded(
              child: memos.isEmpty
                  ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.search_off_rounded, size: 64.sp, color: Colors.grey[300]),
                    SizedBox(height: 16.h),
                    Text(
                      _searchController.text.isEmpty
                          ? '첫 번째 생각을 떨어뜨려 보세요.'
                          : '검색 결과가 없습니다.',
                      style: TextStyle(fontSize: 16.sp, color: Colors.grey),
                    ),
                  ],
                ),
              )
                  : ListView.builder(
                padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 5.h),
                itemCount: memos.length,
                itemBuilder: (context, index) {
                  final memo = memos[index];
                  return _MemoCard(memo: memo);
                },
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const DetailScreen()),
          );
          // 상세 화면에서 돌아왔을 때 검색어가 있다면 검색 결과 유지, 없다면 목록 갱신
          ref.read(memoProvider.notifier).searchMemos(_searchController.text);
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
        trailing: Icon(Icons.chevron_right, size: 20.sp, color: Colors.grey[400]),
        onTap: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => DetailScreen(memo: memo)),
          );
          // 상세 화면에서 돌아왔을 때 목록 새로고침 (검색 상태 유지)
          // initState가 아닌 수동 관리를 위해 searchMemos 재호출
          final parent = context.findAncestorStateOfType<_HomeScreenState>();
          if (parent != null) {
            ref.read(memoProvider.notifier).searchMemos(parent._searchController.text);
          }
        },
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