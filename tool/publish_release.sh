#!/usr/bin/env bash
# 把本机用固定签名打好的安卓包传到 Release 草稿，再公开。先打包、推标签并等 release.yml 完成。
set -euo pipefail
cd "$(dirname "$0")/.."
version=$(sed -n 's/^version: *\([0-9.]*\).*/\1/p' pubspec.yaml)
tag="v$version"
tools="${ANDROID_HOME:-C:/Android/Sdk}/build-tools/36.0.0"
java="${JAVA_HOME:-C:/Android/jdk17}/bin/java"
out=build/release
mkdir -p "$out"
cp build/app/outputs/flutter-apk/app-release.apk "$out/creative_kb-android.apk"
badging=$("$tools/aapt2" dump badging "$out/creative_kb-android.apk")
grep -q "versionName='$version'" <<<"$badging" ||
  { echo "安装包版本不是 $version，请重新打包"; exit 1; }
grep -q "^native-code: 'arm64-v8a'[[:space:]]*$" <<<"$badging" ||
  { echo '只发布 arm64 包，请加 --target-platform android-arm64 重新打包'; exit 1; }
"$java" -jar "$tools/lib/apksigner.jar" verify --print-certs "$out/creative_kb-android.apk" |
  grep -q 'SHA-256 digest: 27e0e3e7' || { echo '不是固定签名，不能发布'; exit 1; }
[ "$(gh release view "$tag" --json isDraft --jq .isDraft)" = true ] ||
  { echo "$tag 不是草稿，停止"; exit 1; }
(cd "$out" && sha256sum creative_kb-android.apk > creative_kb-android.apk.sha256)
awk -v v="$version" '/^## /{on=index($2,v)==1;next} on' CHANGELOG.md > "$out/notes.md"
[ -s "$out/notes.md" ] || { echo "CHANGELOG 没有 $version"; exit 1; }
gh release upload "$tag" "$out/creative_kb-android.apk" "$out/creative_kb-android.apk.sha256" --clobber
gh release edit "$tag" --title "藏墨阁 $version" --notes-file "$out/notes.md" --draft=false --latest
echo "已公开 $tag"
