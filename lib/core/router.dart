import 'package:flutter/widgets.dart' show ValueNotifier;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/auth_controller.dart';
import '../features/auth/login_page.dart';
import '../features/board/board_page.dart';
import '../features/exams/exam_detail_page.dart';
import '../features/exams/exams_page.dart';
import '../features/homework/homework_page.dart';
import '../features/leaves/leaves_page.dart';
import '../features/shell/app_shell.dart';
import '../features/shell/coming_soon_page.dart';

/// 登录守卫 + 五分区底部导航路由。
final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier(0);
  ref.listen(authControllerProvider, (prev, next) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: '/board',
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider);
      // 启动会话校验中：不重定向（冷启动短暂显示占位页）。
      if (auth.isLoading && !auth.hasValue) return null;
      final loggedIn = auth.hasValue && auth.value != null;
      final atLogin = state.matchedLocation == '/login';
      if (!loggedIn && !atLogin) return '/login';
      if (loggedIn && atLogin) return '/board';
      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        builder: (_, _) => const LoginPage(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/board',
                builder: (_, _) => const BoardPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/homework',
                builder: (_, _) => const HomeworkPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/exams',
                builder: (_, _) => const ExamsPage(),
                routes: [
                  GoRoute(
                    path: 'detail/:eid',
                    builder: (context, state) => ExamDetailPage(
                      examId: int.parse(state.pathParameters['eid']!),
                    ),
                    routes: [
                      GoRoute(
                        path: 'entry',
                        builder: (context, state) => ScoreEntryPage(
                          examId: int.parse(state.pathParameters['eid']!),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          _branch('/messages', '消息', '班级聊天与家长留言'),
          _branch('/me', '我的', '学生管理 / 值日表 / 设置'),
        ],
      ),
      // 请假审批：低频操作，全屏路由（看板顶栏进入）。
      GoRoute(
        path: '/leaves',
        builder: (_, _) => const LeavesPage(),
      ),
    ],
  );
});

StatefulShellBranch _branch(String path, String title, String detail) =>
    StatefulShellBranch(
      routes: [
        GoRoute(
          path: path,
          builder: (_, _) => ComingSoonPage(title: title, detail: detail),
        ),
      ],
    );
