#!/data/data/com.termux/files/usr/bin/sh
# 安装 GitHub Actions 构建出来的动态链接 fish，并把 bioniluxs 切换到 fish。
#
# 用法:
#   ./install.sh                 # 从最新 fish-* Release 下载
#   ./install.sh <tar.xz 路径>   # 用本地已下载的包
#
# 依赖: gh (已登录) 或 curl；sha256sum；tar
set -eu

PREFIX="${PREFIX:-/data/data/com.termux/files/usr}"
REPO="${REPO:-poisongod/fish-build}"
TAG="${TAG:-fish-4.9.3}"
BIN_DIR="$PREFIX/glibc/bin"
WRAPPER="$PREFIX/bin/bioniluxs"
TMP="$(mktemp -d "$PREFIX/tmp/fish-install.XXXXXX")"

cleanup() { rm -rf "$TMP"; }
trap cleanup EXIT INT TERM

die() { echo "install: $*" >&2; exit 1; }

[ -d "$BIN_DIR" ] || die "找不到 $BIN_DIR（glibc 前缀没装？）"

if [ "$#" -ge 1 ]; then
    ARCHIVE="$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"
    [ -f "$ARCHIVE" ] || die "文件不存在: $1"
    echo "==> 使用本地包: $ARCHIVE"
else
    echo "==> 从 $REPO Release $TAG 下载"
    if command -v gh >/dev/null 2>&1; then
        gh release download "$TAG" --repo "$REPO" \
            --pattern 'fish-*-aarch64-glibc.tar.xz' --pattern 'SHA256SUMS' --dir "$TMP"
    else
        BASE="https://github.com/$REPO/releases/download/$TAG"
        curl -fL --retry 3 -o "$TMP/SHA256SUMS" "$BASE/SHA256SUMS"
        curl -fL --retry 3 -o "$TMP/fish-${TAG#fish-}-aarch64-glibc.tar.xz" \
            "$BASE/fish-${TAG#fish-}-aarch64-glibc.tar.xz"
    fi
    ARCHIVE="$(ls "$TMP"/fish-*-aarch64-glibc.tar.xz 2>/dev/null | head -n 1)"
    [ -n "$ARCHIVE" ] || die "下载失败"
fi

echo "==> 校验 sha256"
SUMS_DIR="$(dirname "$ARCHIVE")"
if [ -f "$SUMS_DIR/SHA256SUMS" ]; then
    ( cd "$SUMS_DIR" && sha256sum -c SHA256SUMS )
elif [ -f "$TMP/SHA256SUMS" ]; then
    ( cd "$TMP" && sha256sum -c SHA256SUMS )
else
    echo "    (没有 SHA256SUMS，跳过)"
fi

echo "==> 安装到 $BIN_DIR"
tar -xJf "$ARCHIVE" -C "$BIN_DIR"
chmod 755 "$BIN_DIR/fish" "$BIN_DIR/fish_indent" "$BIN_DIR/fish_key_reader"
# 注意：这是 glibc 动态二进制，interpreter 是 /lib/ld-linux-aarch64.so.1，
# 必须经 bionilux 执行，不能直接跑。
"$PREFIX/bin/bionilux" "$BIN_DIR/fish" -N -c 'echo "   fish $version ok"'

if [ ! -f "$WRAPPER" ] || grep -q 'glibc/bin/bash' "$WRAPPER" 2>/dev/null; then
    [ -f "$WRAPPER" ] && cp -p "$WRAPPER" "$WRAPPER.bak"
    echo "==> 写入 $WRAPPER"
    cat >"$WRAPPER" <<'WRAP'
#!/data/data/com.termux/files/usr/bin/sh
: "${PREFIX:=/data/data/com.termux/files/usr}"
exec "$PREFIX/bin/bionilux" "$PREFIX/glibc/bin/fish" "$@"
WRAP
    chmod 700 "$WRAPPER"
else
    echo "==> $WRAPPER 已指向 fish，跳过"
fi

echo "==> 验证重路由"
"$WRAPPER" -N -c 'echo "   LD_PRELOAD=$LD_PRELOAD"'
echo "完成。新开一个终端即可使用 fish。"
