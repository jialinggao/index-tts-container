# IndexTTS-Container

为 [index-tts/index-tts](https://github.com/index-tts/index-tts) 项目提供的容器化部署方案，当前默认部署 **IndexTTS-2.5**。

采用沙箱式架构：**镜像只提供运行环境，代码、依赖、模型全部在首次启动时现场准备**，并持久化到宿主机目录。

## 架构

```
┌─ 镜像（版本无关，任何 ITTS_REF 通用）─────────────┐
│  CUDA 12.8 runtime + git/git-lfs + uv + Python    │
└──────────────┬────────────────────────────────────┘
               │ 启动时 entrypoint.sh 按需准备
┌──────────────▼────────────────────────────────────┐
│  数据卷 ./volumes/root → /root                     │
│  ├── src/          源码（git，指定 ITTS_REF）      │
│  ├── .venv/        Python 依赖（uv sync）          │
│  ├── checkpoints/  模型权重（ModelScope 下载）      │
│  ├── cache/        HuggingFace 下载缓存            │
│  ├── prompts/      参考音频                         │
│  └── src/outputs/  合成结果与 WebUI 预设            │
└───────────────────────────────────────────────────┘
```

启动脚本按阶段执行，**全部幂等**：已有则跳过，中断后重启自动续接。

| 阶段 | 内容 |
|------|------|
| 0 | uv 镜像源配置（标记块方式，可随时换源） |
| 1 | 源码：`git fetch --depth 1` 指定 tag/分支，LFS 补齐 + 完整性校验 |
| 2 | 依赖：`uv sync --extra webui`（已装则秒过） |
| 3 | 主模型：ModelScope 下载到 `src/checkpoints`（增量校验） |
| 4 | 启动 WebUI；辅助模型（w2v-bert、BigVGAN 等）由程序自动补下 |

## 环境要求

- Docker 20.10+ / Docker Compose v2+
- NVIDIA GPU + NVIDIA Container Toolkit（WebUI 默认启用 GPU）

## 快速开始

```bash
git clone https://github.com/jialinggao/index-tts-container.git
cd index-tts-container/docker
docker compose up -d
```

首次启动需要 clone 代码、安装依赖、下载约 5GB 模型，耗时取决于网速；之后重启各阶段全部跳过，数秒进入服务。

浏览器访问 `http://localhost:7860`。

> 国内网络环境：`.env` 已预填可用镜像源（代码走 ghfast.top、PyPI 走 TUNA、模型走 ModelScope），开箱即用。镜像源失效时更换 `.env` 中对应变量即可（GitHub 加速源可换 `gh-proxy.com` 等逐个测试）。

## 配置说明（.env）

| 变量 | 默认 | 说明 |
|------|------|------|
| `ITTS_REF` | `v2.5.0` | 代码版本：release tag 或分支名 |
| `ITTS_MODEL` | `IndexTeam/IndexTTS-2.5` | ModelScope 模型仓库（须与代码版本匹配） |
| `ITTS_UPDATE` | `0` | 置 `1`：增量更新代码到最新 ref 并同步依赖 |
| `ITTS_REBUILD` | `0` | 置 `1`：删除源码重来（保留 checkpoints/outputs） |
| `ITTS_REPO` | 官方仓库 | 可换成 fork 地址 |
| `GITHUB_URL` | ghfast.top 加速 | 代码克隆源，失效时换 `gh-proxy.com` 等 |
| `GIT_PROXY` / `UV_PROXY` / `MS_PROXY` / `APT_PROXY` | 空 | 各阶段独立代理，留空=直连 |
| `APT_MIRROR` / `PIP_INDEX_URL` / `UV_INDEX_URL` | TUNA | 构建期 apt 源 / 运行期 Python 包源 |

## 版本管理

**升级/切换版本**：修改 `.env` 中的 `ITTS_REF` 与 `ITTS_MODEL`（例如回退 2.0：`v2.5.0` → `v2.0.0`，模型改 `IndexTeam/IndexTTS-2`），然后：

```bash
docker compose up -d -e ITTS_UPDATE=1
```

跨大版本升级建议新起干净的模型目录（或手动清理 `volumes/root/checkpoints`），避免新旧权重混存。

**完全重来**：删除 `docker/volumes/root` 后 `docker compose up -d`，回到从零初始化。

## 常见问题

<details>
<summary>GPU 不可用 / 容器启动失败</summary>

```bash
docker run --rm --gpus all nvidia/cuda:12.8.2-runtime-ubuntu24.04 nvidia-smi
```

能输出 GPU 信息则环境正常，问题在应用层，查看 `docker logs indextts2-webui`。
</details>

<details>
<summary>启动时报 <code>no file named pytorch_model.bin</code></summary>

辅助模型下载中途被打断，`src/checkpoints/hf_cache/` 残留了非空但不完整的目录，重启时被误判为已下载。删除对应子目录（如 `w2v-bert-2.0`）再启动即可。
</details>

<details>
<summary>模型下载慢 / 失败</summary>

主模型走 ModelScope，直连慢可配 `MS_PROXY`；辅助模型优先 ModelScope，个别仓库（如 BigVGAN）无镜像时程序自动回退 hf-mirror.com（代码内置行为，无需配置）。
</details>

## 批量合成（可选）

仓库提供命令行批量合成脚本，适合一次生成多段文本并按编号保存：

```bash
python tools/batch_tts.py --prompt 参考音频.wav --text segments.txt --out batch_out
```

`segments.txt` 每行一段，输出为 `0001.wav`、`0002.wav`...；已生成的编号自动跳过，中断后重跑即可续接。参数与 WebUI 高级参数对应，可用 `--help` 查看。

## 致谢

- [index-tts/index-tts](https://github.com/index-tts/index-tts) - 原始 TTS 项目

如果本项目对你有帮助，请引用 IndexTTS2 原论文：

```bibtex
@article{zhou2025indextts2,
  title={IndexTTS2: A Breakthrough in Emotionally Expressive and Duration-Controlled Auto-Regressive Zero-Shot Text-to-Speech},
  author={Siyi Zhou, Yiquan Zhou, Yi He, Xun Zhou, Jinchao Wang, Wei Deng, Jingchen Shu},
  journal={arXiv preprint arXiv:2506.21619},
  year={2025}
}
```
