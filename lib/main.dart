import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // 추가: 시스템 UI 제어용
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'views/home_screen.dart';

void main() {
  // 앱 실행 전 플러그인 및 네이티브 설정 초기화
  WidgetsFlutterBinding.ensureInitialized();

  // 안드로이드 상태바를 투명하게 설정하여 디자인 일체감 확보
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
  ));

  runApp(
    // Riverpod 상태 관리를 위해 ProviderScope로 감싸기
    const ProviderScope(child: ThinkDropApp()),
  );
}

class ThinkDropApp extends StatelessWidget {
  const ThinkDropApp({super.key});

  @override
  Widget build(BuildContext context) {
    // ScreenUtil: 다양한 기기 해상도에 맞춰 UI 크기 자동 조절
    return ScreenUtilInit(
      designSize: const Size(360, 690), // 디자인 기준 사이즈
      minTextAdapt: true,
      splitScreenMode: true,
      builder: (context, child) {
        return MaterialApp(
          debugShowCheckedModeBanner: false, // 디버그 띠 제거
          title: 'ThinkDrop',
          theme: ThemeData(
            useMaterial3: true, // 원칙: Material 3 적용
            colorSchemeSeed: Colors.deepPurple,
            brightness: Brightness.light,
            visualDensity: VisualDensity.adaptivePlatformDensity,
          ),
          home: const HomeScreen(),
        );
      },
    );
  }
}