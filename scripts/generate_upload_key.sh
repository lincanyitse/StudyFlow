#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
android_dir="$repo_root/android"
keystore_path="$android_dir/upload-keystore.jks"
key_properties_path="$android_dir/key.properties"
alias_name="upload"

if [[ -e "$keystore_path" || -e "$key_properties_path" ]]; then
  echo "错误：android/upload-keystore.jks 或 android/key.properties 已存在。" >&2
  echo "为防止覆盖正式上传密钥，脚本已中止；如需重新生成请先手动移走旧文件并确认后果。" >&2
  exit 1
fi

find_keytool() {
  if command -v keytool >/dev/null 2>&1; then
    command -v keytool
    return 0
  fi
  local candidates=()
  if [[ -n "${JAVA_HOME:-}" ]]; then
    candidates+=("$JAVA_HOME/bin/keytool")
  fi
  candidates+=(
    "/Applications/Android Studio.app/Contents/jbr/Contents/Home/bin/keytool"
    "$HOME/Applications/Android Studio.app/Contents/jbr/Contents/Home/bin/keytool"
    "/c/Program Files/Android/Android Studio/jbr/bin/keytool.exe"
    "${LOCALAPPDATA:-/nonexistent}/Programs/Android Studio/jbr/bin/keytool.exe"
  )
  local candidate
  for candidate in "${candidates[@]}"; do
    if [[ -x "$candidate" ]]; then
      printf '%s\n' "$candidate"
      return 0
    fi
  done
  return 1
}

if ! keytool_bin="$(find_keytool)"; then
  echo "错误：未找到 keytool。请安装 JDK 17+（或 Android Studio），或在已安装 JDK 的机器上运行本脚本生成后拷回 android/upload-keystore.jks。" >&2
  exit 1
fi

echo "使用 $keytool_bin 生成 Upload Key（RSA 2048，有效期 10000 天）..."
echo "接下来 keytool 会交互式询问密钥库密码、姓名/组织信息与密钥密码（直接回车则密钥密码与密钥库密码相同）。"
if ! "$keytool_bin" -genkeypair -v -keystore "$keystore_path" -alias "$alias_name" -keyalg RSA -keysize 2048 -validity 10000; then
  rm -f "$keystore_path"
  echo "错误：keytool 执行失败。" >&2
  exit 1
fi

read -r -s -p "请输入刚才设置的密钥库密码（用于写入本机 android/key.properties）: " store_password
echo
read -r -s -p "请输入密钥密码（若与密钥库密码相同请直接回车）: " key_password
echo
if [[ -z "$key_password" ]]; then
  key_password="$store_password"
fi

printf 'storeFile=upload-keystore.jks\nstorePassword=%s\nkeyAlias=%s\nkeyPassword=%s\n' \
  "$store_password" "$alias_name" "$key_password" > "$key_properties_path"

base64_path="${TMPDIR:-/tmp}/studyflow-keystore-base64.txt"
if base64 --help >/dev/null 2>&1; then
  base64 -w 0 "$keystore_path" > "$base64_path" 2>/dev/null || base64 "$keystore_path" | tr -d '\n' > "$base64_path"
else
  base64 "$keystore_path" | tr -d '\n' > "$base64_path"
fi
chmod 600 "$base64_path"

echo
echo "Upload Key 已生成："
echo "  密钥库：$keystore_path"
echo "  配置：  $key_properties_path（均已被 .gitignore 忽略，不会提交）"
echo
echo "请务必离线备份 upload-keystore.jks 与上述密码（如密码管理器 / 加密 U 盘）；丢失后将无法以同一签名更新应用。"
echo "Base64 已写入仓库外的临时文件：$base64_path"
echo "请在 GitHub 仓库 Settings -> Secrets and variables -> Actions 中添加以下 Secrets："
echo "  ANDROID_KEYSTORE_BASE64   = 上述 Base64 内容"
echo "  ANDROID_KEYSTORE_PASSWORD = 密钥库密码"
echo "  ANDROID_KEY_ALIAS         = $alias_name"
echo "  ANDROID_KEY_PASSWORD      = 密钥密码"
