# IndexTTS-Container

为 [index-tts/index-tts](https://github.com/index-tts/index-tts) 项目提供的一键容器化部署方案。

## 简介

本项目基于 Docker 和 Docker Compose，为 IndexTTS2 提供了开箱即用的容器化部署方案。无需手动配置环境、安装依赖、下载模型，只需一条命令即可启动 IndexTTS2 WebUI。

**IndexTTS2**: A Breakthrough in Emotionally Expressive and Duration-Controlled Auto-Regressive Zero-Shot Text-to-Speech

## 功能特点

- **一键启动**: `docker compose up` 即可完成全部初始化和启动流程
- **自动依赖安装**: 容器首次启动时自动使用 `uv sync` 安装 Python 依赖
- **自动模型下载**: 自动从 HuggingFace 下载 IndexTTS-2 所需的全部模型文件
- **灵活代理与源配置**: 每个项目（Git / PyPI / HuggingFace）均支持独立配置代理和镜像源，**未配置时默认使用官方源、无代理**
- **开箱即用**: 默认 `.env` 已内置国内速度较快的镜像源，国内用户可直接使用；如有特殊需求可自行修改
- **GPU 加速**: 自动检测并使用 NVIDIA GPU 进行推理加速
- **数据持久化**: 模型、缓存、输出文件通过 volume 挂载，容器重建不丢失数据
- **依赖幂等**: 已安装的依赖和已下载的模型会自动跳过，重复启动无额外耗时

## 环境要求

- Docker 20.10+
- Docker Compose v2+
- NVIDIA GPU 及 NVIDIA Container Toolkit（GPU 推理必需）

> 如果你是 Docker 新手，请先阅读 [Docker 使用指南](docs/DOCKER_GUIDE.md)，包含从零开始的完整步骤。

## 快速开始

### 1. 克隆项目

**GitHub**:
```bash
git clone https://github.com/jialinggao/index-tts-container.git
```

**Gitee**（国内用户推荐）:
```bash
git clone https://gitee.com/jialinggao/index-tts-container.git
```

进入项目目录：
```bash
cd index-tts-container/docker
```

### 2. 配置环境变量（可选）

项目默认 `.env` 已内置国内速度较快的镜像源，国内用户可直接开箱使用。如有特殊需求，可编辑 `.env` 文件自行修改：

```bash
# 项目名称
COMPOSE_PROJECT_NAME=indextts2

# 时区设置
TZ=Asia/Shanghai

# Git 代理（留空即无代理）
GIT_PROXY=
# GitHub 源码地址（留空则使用官方 GitHub）
GITHUB_URL=https://gh.llkk.cc/https://github.com/index-tts/index-tts

# APT 代理和镜像源（留空即使用官方源）
APT_PROXY=
APT_MIRROR=https://mirrors.tuna.tsinghua.edu.cn/ubuntu/

# pip 代理和镜像源（pip 只用于安装 uv）
PIP_PROXY=
PIP_INDEX_URL=https://pypi.tuna.tsinghua.edu.cn/simple

# uv 代理和镜像源（用于安装项目依赖）
UV_PROXY=
UV_INDEX_URL=https://pypi.tuna.tsinghua.edu.cn/simple

# HuggingFace 代理和镜像源（用于下载模型）
HF_PROXY=
# HF_ENDPOINT 留空则使用官方源（huggingface.co）
HF_ENDPOINT=https://hf-mirror.com
```

> **提示**: 所有代理和镜像源环境变量留空时，均默认使用官方源、无代理。

### 3. 启动服务

```bash
docker compose up
```

容器将自动完成以下步骤：
1. 克隆 IndexTTS 源码
2. 安装 Python 依赖（`uv sync --extra webui`）
3. 下载模型文件（`hf download IndexTeam/IndexTTS-2`）
4. 启动 WebUI 服务

首次启动因需要下载模型，耗时较长（取决于网速）。后续启动会自动跳过已下载的模型和已安装的依赖。

### 4. 访问 WebUI

服务启动后，在浏览器中访问：

```
http://localhost:7860
```

## 目录结构

```
docker/
├── .env                    # 环境变量配置
├── docker-compose.yml      # Docker Compose 配置
├── Dockerfile              # 容器镜像构建文件
├── entrypoint.sh           # 容器启动入口脚本
└── volumes/                # 数据持久化目录（自动创建）
    ├── checkpoints/        # 模型文件
    ├── cache/              # HuggingFace 缓存
    ├── outputs/            # 生成的音频文件
    ├── prompts/            # 参考音频
    └── venv/               # Python 虚拟环境
```

## 配置说明

| 环境变量 | 说明 | 默认值（未配置时）|
|---------|------|--------|
| `TZ` | 时区 | `Asia/Shanghai` |
| `GIT_PROXY` | Git 代理 | 无 |
| `GITHUB_URL` | GitHub 源码地址 | 官方仓库（github.com） |
| `HF_PROXY` | HuggingFace 代理 | 无 |
| `HF_ENDPOINT` | HuggingFace 镜像地址 | 官方源（huggingface.co） |
| `PIP_PROXY` | pip 代理 | 无 |
| `PIP_INDEX_URL` | pip 镜像源 | 官方源（pypi.org） |
| `UV_PROXY` | uv 代理 | 无 |
| `UV_INDEX_URL` | uv 镜像源 | 官方源（pypi.org） |
| `APT_PROXY` | APT 代理 | 无 |
| `APT_MIRROR` | APT 镜像源 | 官方源（archive.ubuntu.com） |

> **说明**: 默认 `.env` 文件已预填国内速度较快的镜像源，开箱即用。如需恢复默认行为，将对应变量留空即可使用官方源。

## 常见问题

### 容器启动失败

检查 NVIDIA Container Toolkit 是否正确安装：

```bash
docker run --rm --gpus all nvidia/cuda:12.8.2-runtime-ubuntu24.04 nvidia-smi
```

### 模型下载速度慢

- 编辑 `.env`，设置 `HF_ENDPOINT=https://hf-mirror.com` 使用国内镜像
- 或配置 `HF_PROXY` 使用代理

### 如何更新 IndexTTS 代码

删除 volume 中的源码目录后重新构建：

```bash
docker compose down
docker compose build --no-cache
docker compose up
```

## 引用

如果本项目对你有帮助，请引用 IndexTTS2 原论文：

```bibtex
@article{zhou2025indextts2,
  title={IndexTTS2: A Breakthrough in Emotionally Expressive and Duration-Controlled Auto-Regressive Zero-Shot Text-to-Speech},
  author={Siyi Zhou, Yiquan Zhou, Yi He, Xun Zhou, Jinchao Wang, Wei Deng, Jingchen Shu},
  journal={arXiv preprint arXiv:2506.21619},
  year={2025}
}
```

## 致谢

- [index-tts/index-tts](https://github.com/index-tts/index-tts) - 原始 TTS 项目
