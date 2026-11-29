#!/usr/bin/env bash
# Ark Class Hub App 一键发版脚本
# 用法: ./tools/release.sh <版本号> <更新说明>
# 例:   ./tools/release.sh 1.1.0 "新增应用内更新；UI v2"
set -euo pipefail

VERSION="${1:?用法: release.sh <版本号> <更新说明>}"
NOTES="${2:?用法: release.sh <版本号> <更新说明>}"
cd "$(dirname "$0")/.."

REPO="EasonXia7369/ACH-App"
APK_PATH="build/app/outputs/flutter-apk/app-release.apk"

# ── 环境 ─────────────────────────────────────────────
export JAVA_HOME="${JAVA_HOME:-D:/DevEnv/jdk-17}"
export ANDROID_HOME="${ANDROID_HOME:-D:/DevEnv/android-sdk}"
export GRADLE_USER_HOME="${GRADLE_USER_HOME:-D:/DevEnv/.gradle}"
export PUB_HOSTED_URL="https://pub.flutter-io.cn"
export FLUTTER_STORAGE_BASE_URL="https://storage.flutter-io.cn"

# ── 前置检查 ─────────────────────────────────────────
BRANCH="$(git branch --show-current)"
[ "$BRANCH" = "main" ] || { echo "✗ 必须在 main 分支（当前 $BRANCH）"; exit 1; }
if [ -n "$(git status --porcelain)" ]; then
  echo "✗ 工作区不干净，先提交或暂存"; git status --short; exit 1
fi

# ── 版本号：X.Y.Z + code（自动 +1）──────────────────
CURRENT_CODE="$(awk -F'+' '/^version:/ {print $2}' pubspec.yaml)"
NEW_CODE=$((CURRENT_CODE + 1))
sed -i "s/^version: .*/version: ${VERSION}+${NEW_CODE}/" pubspec.yaml
echo "→ 版本号：${VERSION}+${NEW_CODE}"

# ── 构建签名 release ─────────────────────────────────
echo "→ 构建签名 release APK…"
flutter build apk --release > /dev/null
SHA="$(sha256sum "$APK_PATH" | cut -d' ' -f1)"
echo "→ 构建完成，sha256=$SHA"

# ── GitHub Token ────────────────────────────────────
GH_TOKEN="$(printf 'protocol=https\nhost=github.com\n\n' | git credential fill 2>/dev/null | grep '^password=' | cut -d= -f2-)"
[ -n "$GH_TOKEN" ] || { echo "✗ 取不到 GitHub 凭据"; exit 1; }

# ── 更新清单并提交推送 ───────────────────────────────
TODAY="$(date +%F)"
cat > update/latest.json <<EOF
{
  "version": "$VERSION",
  "code": $NEW_CODE,
  "notes": "$NOTES",
  "publishedAt": "$TODAY",
  "sha256": "$SHA"
}
EOF
git add -A
git commit -m "release: v$VERSION" -m "$NOTES"
git push origin main
echo "→ 清单已推送（Worker 5 分钟内生效）"

# ── 创建 GitHub Release ─────────────────────────────
echo "→ 创建 Release v$VERSION…"
SHA_COMMIT="$(git rev-parse HEAD)"
BODY_FILE="$(mktemp)"
cat > "$BODY_FILE" <<JSON
{"tag_name":"v$VERSION","target_commitish":"$SHA_COMMIT","name":"v$VERSION","body":"$NOTES","draft":false,"prerelease":false}
JSON
CREATE_RES="$(curl -s -X POST \
  -H "Authorization: Bearer $GH_TOKEN" -H "Content-Type: application/json" \
  --data-binary @"$BODY_FILE" \
  "https://api.github.com/repos/$REPO/releases")"
rm -f "$BODY_FILE"
RELEASE_ID="$(echo "$CREATE_RES" | grep -o '"id": *[0-9]*' | head -1 | grep -o '[0-9]*' || true)"
if [ -z "$RELEASE_ID" ] && echo "$CREATE_RES" | grep -q "already_exists"; then
  # Release 已存在：按 tag 找回 id，仅补传 APK
  echo "→ Release 已存在，复用…"
  TAG_RES="$(curl -s -H "Authorization: Bearer $GH_TOKEN" \
    "https://api.github.com/repos/$REPO/releases/tags/v$VERSION")"
  RELEASE_ID="$(echo "$TAG_RES" | grep -o '"id": *[0-9]*' | head -1 | grep -o '[0-9]*' || true)"
fi
[ -n "$RELEASE_ID" ] || { echo "✗ Release 创建失败"; echo "$CREATE_RES" | head -8; exit 1; }

echo "→ 上传 APK 资产…"
UPLOAD_RES="$(curl -s -o /dev/null -w "%{http_code}" -X POST \
  -H "Authorization: Bearer $GH_TOKEN" \
  -H "Content-Type: application/vnd.android.package-archive" \
  --data-binary @"$APK_PATH" \
  "https://uploads.github.com/repos/$REPO/releases/$RELEASE_ID/assets?name=app-release.apk")"
[ "$UPLOAD_RES" = "201" ] || { echo "✗ APK 上传失败（HTTP $UPLOAD_RES）"; exit 1; }

echo ""
echo "✅ v$VERSION 发版完成"
echo "   版本清单: update/latest.json（code=$NEW_CODE）"
echo "   APK 50MB 级下载经 arkapi.macrostar.top 代理"
echo "   用户端：启动横幅 / 关于页检查更新 自助升级"
