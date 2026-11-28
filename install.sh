#!/usr/bin/env bash
# Terminersi installer
# curl -fsSL https://raw.githubusercontent.com/econanringo/Terminersi/main/install.sh | bash
set -eu

REPO="econanringo/Terminersi"
REF="${TERMINERSI_REF:-main}"
NAME="terminersi"

usage() {
  cat <<'EOF'
使い方: install.sh [--prefix DIR] [--uninstall]

  --prefix DIR   DIR/bin にインストールする（既定: ~/.local）
  --uninstall    インストールした terminersi を削除する

例:
  curl -fsSL https://raw.githubusercontent.com/econanringo/Terminersi/main/install.sh | bash
  curl -fsSL https://raw.githubusercontent.com/econanringo/Terminersi/main/install.sh | bash -s -- --prefix "$HOME/.local"
EOF
}

PREFIX="${TERMINERSI_PREFIX:-}"
UNINSTALL=0

while [ $# -gt 0 ]; do
  case "$1" in
    --prefix)
      if [ $# -lt 2 ] || [ -z "${2:-}" ]; then
        echo "--prefix にはディレクトリが必要です。" >&2
        exit 1
      fi
      PREFIX=$2
      shift 2
      ;;
    --prefix=*)
      PREFIX=${1#*=}
      if [ -z "$PREFIX" ]; then
        echo "--prefix にはディレクトリが必要です。" >&2
        exit 1
      fi
      shift
      ;;
    --uninstall)
      UNINSTALL=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "不明なオプションです: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

if [ -z "$PREFIX" ]; then
  if [ -z "${HOME:-}" ]; then
    echo "HOME が未設定です。--prefix を指定してください。" >&2
    exit 1
  fi
  PREFIX="${HOME}/.local"
fi

mkdir -p "${PREFIX}/bin"
BIN_DIR=$(cd "${PREFIX}/bin" && pwd)
TARGET="${BIN_DIR}/${NAME}"

if [ "$UNINSTALL" -eq 1 ]; then
  if [ -f "$TARGET" ]; then
    rm -f "$TARGET"
    echo "削除しました: ${TARGET}"
  else
    echo "インストールされていません: ${TARGET}" >&2
    exit 1
  fi
  exit 0
fi

tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT

script_path="${BASH_SOURCE[0]:-}"
if [ -n "$script_path" ] && [ "$script_path" != "bash" ] && [ -f "$script_path" ]; then
  script_dir=$(cd "$(dirname "$script_path")" && pwd)
  if [ -f "${script_dir}/main.sh" ]; then
    cp "${script_dir}/main.sh" "$tmp"
  fi
fi

if [ ! -s "$tmp" ]; then
  if ! command -v curl >/dev/null 2>&1; then
    echo "curl が見つかりません。" >&2
    exit 1
  fi
  curl -fsSL "https://raw.githubusercontent.com/${REPO}/${REF}/main.sh" -o "$tmp"
fi

first=$(head -n 1 "$tmp" | tr -d '\r')
if [ "$first" != "#!/usr/bin/env bash" ]; then
  echo "取得したファイルが Terminersi ではありません。" >&2
  exit 1
fi

if command -v install >/dev/null 2>&1; then
  install -m 755 "$tmp" "$TARGET"
else
  cp "$tmp" "$TARGET"
  chmod 755 "$TARGET"
fi

echo "インストールしました: ${TARGET}"
echo "起動するには ${NAME} を実行してください。"

case ":${PATH}:" in
  *":${BIN_DIR}:"*) ;;
  *)
    echo
    echo "${BIN_DIR} が PATH にありません。シェルの設定に次を追加してください。"
    echo "export PATH=\"${BIN_DIR}:\$PATH\""
    ;;
esac
