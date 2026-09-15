#############################################################################
# IndexTTS 运行镜像：只装工具链（git/git-lfs/python3/uv/hf-cli/ffmpeg 等）
# 不含代码、依赖、模型，由 /entrypoint.sh 启动时准备，数据在 /root 卷
#############################################################################

FROM nvidia/cuda:12.8.2-runtime-ubuntu24.04

ENV DEBIAN_FRONTEND=noninteractive
ENV PYTHONDONTWRITEBYTECODE=1
ENV PYTHONUNBUFFERED=1
ENV PYTHONPATH=/root/src
# uv 安装目录放 /opt，不被 /root 数据卷覆盖
ENV UV_PYTHON_INSTALL_DIR=/opt/uv/python
# uv 缓存放容器层：Windows bind mount 不支持目录 rename，写 /root 会报错
ENV UV_CACHE_DIR=/opt/uv/cache
ENV UV_TOOL_DIR=/opt/uv/tools
ENV UV_TOOL_BIN_DIR=/usr/local/bin

# ============================================================
# 阶段 1: 安装系统软件包
# ============================================================

# APT 配置参数
ARG APT_PROXY=""
ARG APT_MIRROR=""
ARG TZ="UTC"

ENV TZ=${TZ}

# 配置 APT 代理
RUN if [ -n "$APT_PROXY" ]; then \
    echo "Acquire::http::Proxy \"$APT_PROXY\"" > /etc/apt/apt.conf.d/00proxy && \
    echo "Acquire::https::Proxy \"$APT_PROXY\"" >> /etc/apt/apt.conf.d/00proxy; \
    fi

# 替换 APT 镜像源
RUN if [ -n "$APT_MIRROR" ]; then \
    echo "配置 APT 镜像源: $APT_MIRROR" && \
    printf '%s\n' \
    'Types: deb' \
    "URIs: $APT_MIRROR" \
    'Suites: noble noble-updates noble-backports' \
    'Components: main universe restricted multiverse' \
    'Signed-By: /usr/share/keyrings/ubuntu-archive-keyring.gpg' \
    '' \
    'Types: deb' \
    "URIs: $APT_MIRROR" \
    'Suites: noble-security' \
    'Components: main universe restricted multiverse' \
    'Signed-By: /usr/share/keyrings/ubuntu-archive-keyring.gpg' \
    > /etc/apt/sources.list.d/ubuntu.sources; \
    fi

RUN apt-get update && apt-get install -y --no-install-recommends \
    git \
    git-lfs \
    python3 \
    python3-dev \
    python3-venv \
    python3-pip \
    build-essential \
    ffmpeg \
    curl \
    tzdata \
    && rm -rf /var/lib/apt/lists/*

# ============================================================
# 阶段 2: 安装 uv / Python / HuggingFace CLI
# ============================================================

ARG PIP_PROXY=""
ARG PIP_INDEX_URL=""

# pip 配置（仅用于安装 uv 这一步）
RUN if [ -n "$PIP_PROXY" ] || [ -n "$PIP_INDEX_URL" ]; then \
    echo "[global]" > /etc/pip.conf && \
    if [ -n "$PIP_PROXY" ]; then echo "proxy = $PIP_PROXY" >> /etc/pip.conf; fi && \
    if [ -n "$PIP_INDEX_URL" ]; then echo "index-url = $PIP_INDEX_URL" >> /etc/pip.conf; fi; \
    fi

RUN python3 -m pip install --no-cache-dir --break-system-packages uv

# 预装 Python 3.11.13（仓库 .python-version 钉死该版本，装别的会触发运行时重下）
RUN uv python install 3.11.13

# 安装 HuggingFace CLI
RUN uv tool install huggingface-hub[cli]

# ============================================================
# 阶段 3: 启动脚本
# ============================================================

COPY docker/entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

WORKDIR /

EXPOSE 7860

# 首次启动要下载代码和模型，放宽健康检查等待时间
HEALTHCHECK --interval=30s --timeout=5s --start-period=60m --retries=5 \
    CMD curl -sf http://127.0.0.1:7860/ >/dev/null || exit 1

ENTRYPOINT ["/entrypoint.sh"]
CMD ["uv", "run", "webui.py", "--host", "0.0.0.0", "--port", "7860"]
