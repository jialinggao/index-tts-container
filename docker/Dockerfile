FROM nvidia/cuda:12.8.2-runtime-ubuntu24.04

ENV DEBIAN_FRONTEND=noninteractive
ENV PYTHONDONTWRITEBYTECODE=1
ENV PYTHONUNBUFFERED=1
ENV PATH="/root/.local/bin:$PATH"
ENV PYTHONPATH=/app

# ============================================================
# 阶段 1: 安装系统软件包
# ============================================================

# APT 配置参数
ARG APT_PROXY=""
ARG APT_MIRROR=""

RUN echo "============================================================" && \
    echo "[阶段 1/4] 安装系统软件包" && \
    echo "============================================================" && \
    echo "APT_PROXY: ${APT_PROXY:-<未设置>}" && \
    echo "APT_MIRROR: ${APT_MIRROR:-<未设置>}" && \
    echo "============================================================"

# 配置 APT 代理（如果设置）
RUN if [ -n "$APT_PROXY" ]; then \
    echo "配置 APT 代理: $APT_PROXY" && \
    echo "Acquire::http::Proxy \"$APT_PROXY\"" > /etc/apt/apt.conf.d/00proxy && \
    echo "Acquire::https::Proxy \"$APT_PROXY\"" >> /etc/apt/apt.conf.d/00proxy; \
    fi

# 如果设置了 APT_MIRROR，则替换为自定义源（deb822 格式）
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

ARG TZ="UTC"

ENV TZ=${TZ}

# ============================================================
# 阶段 2: 克隆 IndexTTS 仓库
# ============================================================

RUN mkdir -p /app
WORKDIR /app
RUN git lfs install

# Git 配置
ARG GIT_PROXY=""
ARG GITHUB_URL="https://github.com/index-tts/index-tts.git"

RUN echo "============================================================" && \
    echo "[阶段 2/4] 克隆 IndexTTS 仓库" && \
    echo "============================================================" && \
    echo "GIT_PROXY: ${GIT_PROXY:-<未设置>}" && \
    echo "GITHUB_URL: ${GITHUB_URL:-<未设置>}" && \
    echo "============================================================"

# 克隆 IndexTTS 仓库
RUN if [ -n "$GIT_PROXY" ]; then \
    echo "配置 Git 代理: $GIT_PROXY" && \
    git config --global http.proxy "$GIT_PROXY" && \
    git config --global https.proxy "$GIT_PROXY"; \
    fi && \
    echo "克隆仓库: $GITHUB_URL" && \
    git clone "$GITHUB_URL" . && \
    git lfs pull

# ============================================================
# 阶段 3: 安装工具
# ============================================================

# pip 配置参数
ARG PIP_PROXY=""
ARG PIP_INDEX_URL=""

# uv 配置参数
ARG UV_PROXY=""
ARG UV_INDEX_URL=""

RUN echo "============================================================" && \
    echo "[阶段 3/4] 安装uv和HuggingFace CLI" && \
    echo "============================================================" && \
    echo "PIP_PROXY: ${PIP_PROXY:-<未设置>}" && \
    echo "PIP_INDEX_URL: ${PIP_INDEX_URL:-<未设置>}" && \
    echo "UV_PROXY: ${UV_PROXY:-<未设置>}" && \
    echo "UV_INDEX_URL: ${UV_INDEX_URL:-<未设置>}" && \
    echo "============================================================"

# 配置 pip（如果设置了代理或镜像源）
RUN mkdir -p /root/.pip && \
    if [ -n "$PIP_PROXY" ] || [ -n "$PIP_INDEX_URL" ]; then \
    echo "[global]" > /root/.pip/pip.conf && \
    if [ -n "$PIP_PROXY" ]; then echo "proxy = $PIP_PROXY" >> /root/.pip/pip.conf; fi && \
    if [ -n "$PIP_INDEX_URL" ]; then echo "index-url = $PIP_INDEX_URL" >> /root/.pip/pip.conf; fi; \
    fi

# 安装 uv 工具
RUN python3 -m pip install --no-cache-dir --break-system-packages uv

# 配置 uv 环境变量（代理和镜像源）
# uv 使用标准的 HTTP_PROXY/HTTPS_PROXY 环境变量
ENV HTTPS_PROXY=${UV_PROXY}
ENV HTTP_PROXY=${UV_PROXY}
ENV UV_INDEX_URL=${UV_INDEX_URL}

# 安装uv需要的python
RUN uv python install

# 安装 HuggingFace CLI 工具
# uv 会自动读取 HTTP_PROXY/HTTPS_PROXY 和 UV_INDEX_URL 环境变量
RUN echo "安装 HuggingFace CLI..." && \
    if [ -n "$UV_INDEX_URL" ]; then echo "使用 uv 镜像源: $UV_INDEX_URL"; fi && \
    if [ -n "$HTTPS_PROXY" ]; then echo "使用 uv 代理: $HTTPS_PROXY"; fi && \
    uv tool install huggingface-hub[cli]



# ============================================================
# 阶段 4: 创建必要目录，复制 entrypoint 脚本
# ============================================================
RUN echo "============================================================" && \
    echo "[阶段 4/4] 创建必要目录，复制 entrypoint 脚本" && \
    echo "============================================================"

# 创建必要目录
RUN mkdir -p /app/checkpoints /app/cache /app/outputs /app/prompts
# 复制 entrypoint 脚本
COPY docker/entrypoint.sh /app/entrypoint.sh
RUN chmod +x /app/entrypoint.sh


RUN echo "============================================================" && \
    echo "构建完成！" && \
    echo "容器首次启动时将自动安装依赖和下载模型" && \
    echo "============================================================"


EXPOSE 7860

ENTRYPOINT ["/app/entrypoint.sh"]
CMD ["uv", "run", "webui.py", "--host", "0.0.0.0", "--port", "7860"]
