# Ark Class Hub — 原生 App（Flutter）

Ark Class Hub 的 Android 原生客户端，与 Ark-Class-Hub-Web（响应式 Web/PWA）、Ark-Class-Hub-Server（Hono + Cloudflare Workers API）组成三仓库矩阵。后端 API 完全复用 `https://arkapi.macrostar.top`，服务端零改动。

## 技术栈

- **Flutter 3.47+ / Dart 3.13**（stable）
- **material_3_expressive 1.2.x** — Material 3 Expressive 组件集（基于官方 `material_ui` 解耦包，cyan 主色与 Web 端一致）
- **flutter_riverpod 3.x** — 状态管理
- **dio 5.x** — HTTP 客户端
- **go_router 18.x** — 路由 + 登录守卫
- **shared_preferences** — 令牌/用户快照/设备标识持久化

## 里程碑

| 阶段 | 内容 | 状态 |
|---|---|---|
| M1 | 工程骨架：登录 / 令牌 / dio / 路由 / 五分区导航壳 | ✅ |
| M2 | 核心闭环：首页看板 / 成绩 / 作业布置与未交 / 请假审批 | 🚧 |
| M3 | 值日表 / 周月报 / 学生管理 / 设置 | ⏳ |
| M4 | 签名 release APK + 发版文档 | ⏳ |

## 开发环境

- Flutter 3.47.5：`C:\Users\Seren\develop\flutter`
- JDK 17（Temurin）：`D:\DevEnv\jdk-17` → `JAVA_HOME`
- Android SDK（cmdline-tools 安装）：`D:\DevEnv\android-sdk` → `ANDROID_HOME`
- 国内镜像（本机网络需要）：

  ```bash
  export PUB_HOSTED_URL=https://pub.flutter-io.cn
  export FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn
  ```

  Gradle 发行包与 Maven 仓库已配置腾讯/阿里镜像（`android/gradle/wrapper/gradle-wrapper.properties`、`android/settings.gradle.kts`、`android/build.gradle.kts`）。

## 常用命令

```bash
flutter pub get        # 拉依赖（记得先设镜像环境变量）
flutter analyze        # 静态检查
flutter test           # 单元测试
flutter build apk --debug
```

## 架构速记

- `lib/core/` — 常量 / 主题 / dio 客户端 / 路由 / 本地存储
- `lib/features/` — 按业务分区：`auth`（登录/协议）、`shell`（底部导航）、后续 `board`/`exams`/`homework`/`messages`/`me` 等
- 鉴权：`Authorization: Bearer <token>`（服务端 32 字节随机 hex，30 天有效，无刷新）；每次请求带 `X-Push-Device` 设备头
- 登录流程：`POST /api/auth/login` → 若 `consent.agreed == false` 弹协议 → `POST /api/auth/consent`（409 时按服务端返回的最新版本重试）
