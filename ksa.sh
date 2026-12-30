
#!/usr/bin/env bash

set -Eeuo pipefail

# ==========================================
# KSA 0.80 Linux Automatic Installer
# ==========================================

VERSION="0.80"
URL="https://ksa.kanxue.com/view/img/product/KSA_0.80.zip"

# 自动获取脚本所在目录
BASE_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

ZIP_FILE="$BASE_DIR/KSA_0.80.zip"
EXTRACT_DIR="$BASE_DIR/KSA_0.80"
SOURCE_DIR="$EXTRACT_DIR/KSA_linux"

CONF_FILE="$BASE_DIR/ksa.conf"
BIN_FILE="$BASE_DIR/ksa_x64"
RUN_LOG="$BASE_DIR/ksa-run.log"

# 日志
log() {
    echo
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*"
}

error_exit() {
    echo
    echo "[ERROR] $*" >&2
    exit 1
}

# ==========================================
# 开始
# ==========================================

echo "=========================================="
echo "       KSA $VERSION AUTO INSTALLER"
echo "=========================================="
echo "Working directory: $BASE_DIR"
echo "Architecture: $(uname -m)"
echo "=========================================="

# 1. 检查架构
log "[1/7] Checking system architecture..."

if [[ "$(uname -m)" != "x86_64" ]]; then
    error_exit "This script requires x86_64 Linux."
fi

# 2. 检查依赖
log "[2/7] Checking dependencies..."

for cmd in curl unzip chmod sed tee cp; do
    command -v "$cmd" >/dev/null 2>&1 ||
        error_exit "Missing dependency: $cmd"
done

# 3. 下载 ZIP
log "[3/7] Downloading KSA $VERSION..."

curl -fL --retry 3 --progress-bar "$URL" -o "$ZIP_FILE" ||
    error_exit "Download failed."

echo "[OK] Download completed: $ZIP_FILE"

# 4. 完整解压 ZIP
log "[4/7] Extracting KSA archive..."

# 删除之前的解压目录，避免旧文件残留
if [[ -d "$EXTRACT_DIR" ]]; then
    rm -rf "$EXTRACT_DIR"
fi

mkdir -p "$EXTRACT_DIR"

unzip -oq "$ZIP_FILE" -d "$BASE_DIR" ||
    error_exit "Failed to extract KSA archive."

[[ -d "$SOURCE_DIR" ]] ||
    error_exit "KSA_linux directory not found."

echo "[OK] Archive extracted:"
echo "$SOURCE_DIR"

# 5. 复制必要文件
log "[5/7] Copying required Linux files..."

[[ -f "$SOURCE_DIR/ksa.conf" ]] ||
    error_exit "Source ksa.conf not found."

[[ -f "$SOURCE_DIR/ksa_x64" ]] ||
    error_exit "Source ksa_x64 not found."

# 强制覆盖旧文件
cp -f "$SOURCE_DIR/ksa.conf" "$CONF_FILE"
cp -f "$SOURCE_DIR/ksa_x64" "$BIN_FILE"

echo "[OK] ksa.conf copied."
echo "[OK] ksa_x64 copied."

# 6. 修改配置并设置权限
log "[6/7] Configuring KSA..."

# 启用指定六项配置
sed -i -E \
's/^([[:space:]]*)#[[:space:]]*(\[(nat_nic|nat_tun|dhcp_ip|dhcp_mask|dhcp_dns|cipher)\])/\1\2/' \
"$CONF_FILE"

# 添加执行权限
chmod +x "$BIN_FILE"

echo "[OK] Executable permission applied."

# 打印配置
echo
echo "=========================================="
echo "       ENABLED CONFIGURATION"
echo "=========================================="

KEYS=(
    nat_nic
    nat_tun
    dhcp_ip
    dhcp_mask
    dhcp_dns
    cipher
)

for key in "${KEYS[@]}"; do
    value="$(sed -n -E \
        "s/^[[:space:]]*\[$key\]=(.*)$/\1/p" \
        "$CONF_FILE" | head -n 1)"

    if [[ -n "$value" ]]; then
        printf '[%s]=%s\n' "$key" "$value"
    else
        echo "[WARNING] [$key] Missing or empty."
    fi
done

echo "=========================================="

# 7. 启动 KSA
log "[7/7] Starting KSA..."

echo "[INFO] Executable: $BIN_FILE"
echo "[INFO] Configuration: $CONF_FILE"
echo "[INFO] Runtime log: $RUN_LOG"

echo
echo "========== KSA RUNTIME OUTPUT =========="

# 实时打印输出并保存日志
set +e
"$BIN_FILE" 2>&1 | tee -a "$RUN_LOG"
EXIT_CODE=${PIPESTATUS[0]}
set -e

echo
echo "=========================================="
echo "           KSA STARTUP RESULT"
echo "=========================================="
echo "Exit code: $EXIT_CODE"
echo "Log file: $RUN_LOG"
echo "=========================================="

exit "$EXIT_CODE"
