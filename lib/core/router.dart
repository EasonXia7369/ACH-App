import 'package:flutter/widgets.dart' show ValueNotifier;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/admin/grades_summary_page.dart';
import '../features/admin/school_admin_page.dart';
import '../features/admin/super_admin_page.dart';
import '../features/auth/auth_controller.dart';
import '../features/auth/activate_page.dart';
import '../features/auth/login_page.dart';
import '../features/attendance/attendance_page.dart';
import '../features/attendance/attendance_stats_page.dart';
import '../features/board/board_page.dart';
import '../features/duty/duty_page.dart';
import '../features/exams/exam_detail_page.dart';
import '../features/exams/exams_page.dart';
import '../features/exams/trend_page.dart';
import '../features/homework/homework_page.dart';
import '../features/leaves/leaves_page.dart';
import '../features/parent/parent_gate_page.dart';
import '../features/parent/parent_home_page.dart';
import '../features/me/about_page.dart';
import '../features/me/me_page.dart';
import '../features/messages/messages_page.dart';
import '../features/report/report_page.dart';
import '../features/settings/audit_page.dart';
import '../features/settings/class_settings_page.dart';
import '../features/shell/app_shell.dart';
import '../features/shell/undo_bar.dart';
import '../features/students/students_page.dart';
import '../features/timetable/timetable_page.dart';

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
      // 家长端公开（无需教师会话）。
      final isParentArea = state.matchedLocation.startsWith('/parent');
      if (isParentArea) return null;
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
                  GoRoute(
                    path: 'trend',
                    builder: (_, _) => const TrendPage(),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/messages',
                builder: (_, _) => const MessagesPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/me',
                builder: (_, _) => const MePage(),
              ),
            ],
          ),
        ],
      ),
      // 请假审批：低频操作，全屏路由（看板顶栏进入）。
      GoRoute(
        path: '/leaves',
        builder: (_, _) => const LeavesPage(),
      ),
      GoRoute(
        path: '/students',
        builder: (_, _) => const StudentsPage(),
      ),
      GoRoute(
        path: '/duty',
        builder: (_, _) => const DutyPage(),
      ),
      GoRoute(
        path: '/attendance',
        builder: (_, _) => const AttendancePage(),
      ),
      GoRoute(
        path: '/attendance/stats',
        builder: (_, _) => const AttendanceStatsPage(),
      ),
      GoRoute(
        path: '/report',
        builder: (_, _) => const ReportPage(),
      ),
      GoRoute(
        path: '/settings',
        builder: (_, _) => const ClassSettingsPage(),
      ),
      GoRoute(
        path: '/settings/audit',
        builder: (_, _) => const AuditPage(),
      ),
      GoRoute(
        path: '/activate',
        builder: (_, _) => const ActivatePage(),
      ),
      GoRoute(
        path: '/about',
        builder: (_, _) => const AboutPage(),
      ),
      GoRoute(
        path: '/grades',
        builder: (_, _) => const GradesSummaryPage(),
      ),
      GoRoute(
        path: '/school-admin',
        builder: (_, _) => const SchoolAdminPage(),
      ),
      GoRoute(
        path: '/super-admin',
        builder: (_, _) => const SuperAdminPage(),
      ),
      GoRoute(
        path: '/undo-history',
        builder: (_, _) => const UndoHistoryPage(),
      ),
      GoRoute(
        path: '/parent-gate',
        builder: (_, _) => const ParentGatePage(),
      ),
      GoRoute(
        path: '/parent/:key',
        builder: (context, state) =>
            ParentHomePage(keyId: state.pathParameters['key']!),
      ),
      GoRoute(
        path: '/timetable',
        builder: (_, _) => const TimetablePage(),
      ),
    ],
  );
});

// 底部导航五个分区全部接入真实页面；占位组件保留给后续新板块预览。
