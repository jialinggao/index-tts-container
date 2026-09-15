#!/bin/bash
# ============================================================================
# IndexTTS 启动入口：启动时准备代码/依赖/模型，然后启动服务
#   源码   /root/src         git fetch 指定 $ITTS_REF
#   依赖   /root/.venv       uv sync
#   模型   /root/src/checkpoints  modelscope download
# ITTS_REBUILD=1 删源码重来；ITTS_UPDATE=1 更新代码与依赖
# ============================================================================
set -e
LOG="[itts-sandbox]"

# 异常退出时打印退出码，便于定位卡在哪个阶段
trap 'echo "$LOG ENTRYPOINT FAILED: exit=$? （见上方最后一个阶段日志定位卡点）"' EXIT

SRC=/root/src
REPO="${ITTS_REPO:-https://github.com/index-tts/index-tts.git}"
REF="${ITTS_REF:-v2.5.0}"
MODEL="${ITTS_MODEL:-IndexTeam/IndexTTS-2.5}"
REBUILD="0"; UPDATE="0"
[ "${ITTS_REBUILD:-0}" = "1" ] || [ "${ITTS_REBUILD:-0}" = "true" ] && REBUILD=1
[ "${ITTS_UPDATE:-0}"  = "1" ] || [ "${ITTS_UPDATE:-0}"  = "true" ] && UPDATE=1

echo "$LOG ======== 启动变量 ========"
echo "$LOG ITTS_REPO=$REPO"
echo "$LOG ITTS_REF=$REF"
echo "$LOG ITTS_MODEL=$MODEL"
echo "$LOG ITTS_REBUILD=${ITTS_REBUILD:-<空>}"
echo "$LOG ITTS_UPDATE=${ITTS_UPDATE:-<空>}"
echo "$LOG UV_PROXY=${UV_PROXY:-<空>}"
echo "$LOG UV_INDEX_URL=${UV_INDEX_URL:-<空>}"
echo "$LOG GIT_PROXY=${GIT_PROXY:-<空>}"
echo "$LOG MS_PROXY=${MS_PROXY:-<空>}  SVC_PROXY=${SVC_PROXY:-<空>}"
echo "$LOG 解析后: REBUILD=$REBUILD UPDATE=$UPDATE"

HOME_DIR="${HOME:-/root}"

# 镜像源：配置了写入 uv 配置文件，留空则清除
set_mirror_block() { # $1=文件 $2=父目录，其余行=块内容
  file=$1; dir=$2; shift 2
  mkdir -p "$dir"
  if [ -f "$file" ]; then
    sed "/^# itts-mirror-start/,/^# itts-mirror-end/d" "$file" > "$file.tmp"
  else
    : > "$file.tmp"
  fi
  { cat "$file.tmp"; printf '\n# itts-mirror-start\n'; printf '%s\n' "$@"; printf '# itts-mirror-end\n'; } > "$file"
  rm -f "$file.tmp"
}
clear_mirror_block() { # $1=文件；仅删除标记块，保留其它内容
  [ -f "$1" ] || return 0
  sed -i "/^# itts-mirror-start/,/^# itts-mirror-end/d" "$1"
}

echo "$LOG -------- 阶段0: 镜像源配置 --------"
if [ -n "${UV_INDEX_URL:-}" ]; then
  set_mirror_block "$HOME_DIR/.config/uv/uv.toml" "$HOME_DIR/.config/uv" '[[index]]' "url = \"$UV_INDEX_URL\"" "default = true"
  echo "$LOG uv 源已写入 $HOME_DIR/.config/uv/uv.toml -> $UV_INDEX_URL"
else
  clear_mirror_block "$HOME_DIR/.config/uv/uv.toml"
  echo "$LOG uv 源未配置，已清理标记块（如有）"
fi

# 时区
if [ -n "$TZ" ]; then
  ln -snf "/usr/share/zoneinfo/$TZ" /etc/localtime
  echo "$TZ" > /etc/timezone
  echo "$LOG 时区已设置: $TZ"
fi

# 0b) 完全重建：清空源码目录，但保留 checkpoints（模型）和 outputs（生成结果）
if [ "$REBUILD" = "1" ]; then
  echo "$LOG -------- 阶段0b: REBUILD 清空 $SRC（保留 checkpoints/outputs） --------"
  find "$SRC" -mindepth 1 -maxdepth 1 ! -name checkpoints ! -name outputs -exec rm -rf {} +
  echo "$LOG REBUILD 完成，源码已删除"
fi

# ============================================================
# 阶段1: 源码准备（/app/src 里可能有 outputs 等挂载目录，
# git clone 拒绝非空目录，所以用 init + fetch + checkout）
# ============================================================
echo "$LOG -------- 阶段1: 源码准备 --------"

# git 代理（GIT_PROXY 环境变量，git 认 HTTP(S)_PROXY）
if [ -n "${GIT_PROXY:-}" ]; then
  export HTTP_PROXY="$GIT_PROXY"
  export HTTPS_PROXY="$GIT_PROXY"
  echo "$LOG git 代理: $GIT_PROXY"
fi

NEED_FETCH=0
if [ ! -e "$SRC/.git" ]; then
  echo "$LOG 源码缺失 -> init + fetch $REPO @ $REF -> $SRC"
  git lfs install
  mkdir -p "$SRC"
  git -C "$SRC" init -q \
    && git -C "$SRC" remote add origin "$REPO" \
    || { echo "$LOG git 仓库初始化失败"; exit 1; }
  NEED_FETCH=1
elif [ "$UPDATE" = "1" ]; then
  echo "$LOG UPDATE -> fetch + reset --hard 到 $REF"
  NEED_FETCH=1
else
  echo "$LOG 源码已存在，跳过: $(git -C "$SRC" log --oneline -1 2>/dev/null || echo '<无法读取版本>')"
fi

if [ "$NEED_FETCH" = "1" ]; then
  # 兼容分支与 tag：先按 tag 拉，失败则按分支/原始 ref 拉
  git -C "$SRC" fetch --depth 1 origin "refs/tags/$REF:refs/tags/$REF" 2>/dev/null \
    || git -C "$SRC" fetch --depth 1 origin "$REF" \
    || { echo "$LOG git fetch 失败（检查 REPO/REF/网络）"; exit 1; }
  git -C "$SRC" checkout -qf FETCH_HEAD \
    && git -C "$SRC" reset -q --hard FETCH_HEAD \
    && echo "$LOG 代码就绪: $(git -C "$SRC" log --oneline -1)" \
    || { echo "$LOG 代码 checkout 失败"; exit 1; }
fi

# LFS 文件补拉（没有则跳过）
if git -C "$SRC" lfs ls-files 2>/dev/null | grep -q .; then
  echo "$LOG 检测到 LFS 文件，执行 git lfs pull..."
  git -C "$SRC" lfs pull \
    && echo "$LOG LFS 资产拉取成功" \
    || { echo "$LOG LFS 资产拉取失败"; exit 1; }
fi

# 校验：检查有没有残留的 LFS 指针文件
if grep -rlq "^version https://git-lfs" \
    --include="*.wav" --include="*.png" --include="*.jpg" "$SRC" 2>/dev/null; then
  echo "$LOG 错误：检测到未拉取的 LFS 指针文件，源码不完整"; exit 1
fi
echo "$LOG 源码完整性校验通过"

# 取消 git 代理
if [ -n "${GIT_PROXY:-}" ]; then
  unset HTTP_PROXY HTTPS_PROXY
fi

# ============================================================
# 阶段2: 依赖安装（uv sync -> /root/.venv）
# ============================================================
echo "$LOG -------- 阶段2: 依赖安装 --------"
cd "$SRC"

# 卷挂载不支持 hardlink，改用 copy 模式
export UV_LINK_MODE=copy
# venv 放 /root/.venv，REBUILD 删源码时依赖保留
export UV_PROJECT_ENVIRONMENT=/root/.venv

if [ -n "$UPDATE" ] && [ "$UPDATE" = "1" ]; then
  echo "$LOG UPDATE 模式: uv sync 将增量更新依赖"
fi
# uv sync 走独立代理
if [ -n "${UV_PROXY:-}" ]; then
  export HTTP_PROXY="$UV_PROXY"
  export HTTPS_PROXY="$UV_PROXY"
  echo "$LOG uv 代理: $UV_PROXY"
fi
echo "$LOG uv sync --extra webui --no-cache 开始（首次可能需数分钟）"
# --no-cache：下载到临时目录装完即弃，不在容器层留存缓存
uv sync --extra webui --no-cache \
  && echo "$LOG uv sync 成功: $(uv pip list 2>/dev/null | grep -ci . ) 个包" \
  || { echo "$LOG uv sync 失败"; exit 1; }
unset HTTP_PROXY HTTPS_PROXY

# ============================================================
# 阶段3: 模型下载（ModelScope -> /root/src/checkpoints）
# 代码里的默认路径都是相对 ./checkpoints（工作目录为 src）
# ============================================================
echo "$LOG -------- 阶段3: 模型下载 --------"

if [ -n "${MS_PROXY:-}" ]; then
  export HTTP_PROXY="$MS_PROXY"
  export HTTPS_PROXY="$MS_PROXY"
  echo "$LOG 下载代理: $MS_PROXY"
fi
export HF_HOME=/root/cache

echo "$LOG modelscope download $MODEL（已有则增量校验）"
/root/.venv/bin/modelscope download --model "$MODEL" --local_dir "$SRC/checkpoints" \
  && echo "$LOG 模型检查完成" \
  || { echo "$LOG 模型下载失败"; exit 1; }

# 取消代理
unset HTTP_PROXY HTTPS_PROXY

# ============================================================
# 阶段4: 启动服务（exec CMD）
# ============================================================
echo "$LOG -------- 阶段4: 启动服务 --------"
# 主服务运行时代理：覆盖 webui 启动时补下辅助模型、示例音频等所有联网行为
if [ -n "${SVC_PROXY:-}" ]; then
  export HTTP_PROXY="$SVC_PROXY"
  export HTTPS_PROXY="$SVC_PROXY"
  # 本机地址不走代理：Gradio 启动自检访问 localhost:7860，
  # 若被转发到外部代理会因代理连不到容器的 localhost 而 503 退出
  export NO_PROXY="localhost,127.0.0.1,0.0.0.0"
  export no_proxy="$NO_PROXY"
  echo "$LOG 运行时代理: $SVC_PROXY（本机地址已排除）"
fi
echo "$LOG 工作目录: $SRC  即将执行: $*"
cd "$SRC"
exec "$@"
