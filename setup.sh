#!/usr/bin/env bash
# Amber Heart 一键部署（给 Fu0830 用的简版包装脚本）
# 作用：装 Docker → 拉取 amber-heart-memory → 引导填写 4 个关键值 → 调用官方 install.sh
# 用法（服务器上，root）：bash setup.sh
set -euo pipefail

REPO_DIR=/opt/amber-heart-memory
UP=1

line(){ printf '\n\033[1m==> %s\033[0m\n' "$*"; }
die(){ printf '\n\033[31m停止：%s\033[0m\n' "$*" >&2; exit 1; }
ask(){ local __n=$1 __p=$2 __d=${3:-} __s=${4:-} __v=""; if [ -n "$__d" ]; then read -r -p "$__p [$__d]: " __v || true; __v=${__v:-$__d}; else read -r -p "$__p: " __v || true; fi; [ -n "$__v" ] || die "$__p 不能为空"; printf -v "$__n" '%s' "$__v"; }
ask_secret(){ local __n=$1 __p=$2 __v=""; read -r -s -p "$__p: " __v || true; echo; [ -n "$__v" ] || die "$__p 不能为空"; printf -v "$__n" '%s' "$__v"; }

[ "$(id -u)" = 0 ] || die "请用 root 运行：sudo -i 后再执行"

# 1. Docker
if ! command -v docker >/dev/null 2>&1; then
  line "安装 Docker（约 1-3 分钟）"
  curl -fsSL https://get.docker.com | sh
else
  line "已装 Docker，跳过"
fi
docker compose version >/dev/null 2>&1 || die "docker compose 插件缺失，请重装 Docker"
systemctl enable --now docker >/dev/null 2>&1 || true

# 2. 代码
line "拉取 amber-heart-memory"
command -v git >/dev/null 2>&1 || { apt-get update -y && apt-get install -y git; }
if [ -d "$REPO_DIR/.git" ]; then git -C "$REPO_DIR" pull --ff-only; else git clone --depth 1 https://github.com/lixiaomeng-eng/amber-heart-memory.git "$REPO_DIR"; fi
cd "$REPO_DIR"

# 已有配置则只升级
if [ -f .env ]; then
  line "检测到已有 .env，按升级模式运行"
  bash install.sh
  exit 0
fi

line "填写部署信息（回车用方括号里的推荐值）"
ask DOMAIN "① 域名（已解析到本机 IP）" "memory.example.com"
ask BASE "② 模型平台接口地址" "https://openrouter.ai/api/v1"
ask_secret EKEY "③ 嵌入模型 Key（同一个平台可与下面相同）"
ask CKEY "④ 对话模型 Key（回车＝沿用上一个）" "$EKEY"
ask PASS "⑤ 管理网页密码（15 个字符以上，记牢）" ""
[ ${#PASS} -ge 15 ] || die "密码至少要 15 个字符"
ask TZONE "⑥ 时区" "Asia/Shanghai"
ask PIPM "⑦ 国内服务器请填 PyPI 镜像，否则回车跳过" ""

line "开始安装（首次构建几分钟，会自动检查 key 和模型）"
ENVS=(
  "AMBER_DOMAIN=$DOMAIN"
  "AMBER_HTTPS=caddy"
  "AMBER_TIMEZONE=$TZONE"
  "AMBER_ADMIN_PASSWORD=$PASS"
  "AMBER_EMBEDDING_BASE_URL=$BASE"
  "AMBER_EMBEDDING_API_KEY=$EKEY"
  "AMBER_CHAT_BASE_URL=$BASE"
  "AMBER_CHAT_API_KEY=$CKEY"
)
[ -n "$PIPM" ] && ENVS+=("PIP_INDEX_URL=$PIPM")
env "${ENVS[@]}" bash install.sh < /dev/null

line "完成。管理网页： https://$DOMAIN （证书刚申请，可能要等几十秒）"
