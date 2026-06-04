#!/bin/bash

set -e

echo "============================================================"
echo "IndexTTS 容器初始化"
echo "============================================================"

# ============================================================
# 1. 设置时区
# ============================================================
if [ -n "$TZ" ]; then
    echo "设置时区: $TZ"
    ln -snf /usr/share/zoneinfo/$TZ /etc/localtime
    echo "$TZ" > /etc/timezone
fi

# ============================================================
# 2. 安装 Python 依赖（uv sync）
# ============================================================
cd /app

# 配置 uv 代理和镜像源
if [ -n "$UV_PROXY" ]; then
    echo "配置 uv 代理: $UV_PROXY"
    export HTTP_PROXY="$UV_PROXY"
    export HTTPS_PROXY="$UV_PROXY"
fi

# 执行 uv sync（已安装的包会自动跳过）
echo "检查并安装 Python 依赖..."
# volume 挂载通常不支持 hardlink，使用 copy 模式
export UV_LINK_MODE=copy

if [ -n "$UV_INDEX_URL" ]; then
    echo "使用 PyPI 镜像源: $UV_INDEX_URL"
    uv sync --extra webui --index-url "$UV_INDEX_URL"
else
    echo "使用官方 PyPI 源"
    uv sync --extra webui
fi
echo "Python 依赖检查完成"

# 取消 uv 代理设置
if [ -n "$UV_PROXY" ]; then
    unset HTTP_PROXY
    unset HTTPS_PROXY
fi

# ============================================================
# 3. 下载模型（hf download）
# ============================================================

# 配置 HuggingFace 代理和镜像源
if [ -n "$HF_PROXY" ]; then
    echo "配置 HuggingFace 代理: $HF_PROXY"
    export HTTP_PROXY="$HF_PROXY"
    export HTTPS_PROXY="$HF_PROXY"
fi

if [ -n "$HF_ENDPOINT" ]; then
    echo "使用 HuggingFace 镜像: $HF_ENDPOINT"
    export HF_ENDPOINT="$HF_ENDPOINT"
else
    echo "未设置 HF_ENDPOINT，使用官方源"
    unset HF_ENDPOINT
fi

export HF_HOME=/app/cache

echo "检查并下载模型..."
hf download IndexTeam/IndexTTS-2 --local-dir=checkpoints
echo "模型检查完成"

# 取消 HuggingFace 代理设置
if [ -n "$HF_PROXY" ]; then
    unset HTTP_PROXY
    unset HTTPS_PROXY
fi

# ============================================================
# 4. 启动 WebUI
# ============================================================
echo "============================================================"
echo "初始化完成，启动 WebUI..."
echo "============================================================"

exec "$@"
