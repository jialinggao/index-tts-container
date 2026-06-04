# Docker 使用指南（新手入门）

本指南面向完全没有 Docker 经验的用户，帮助你从零开始，一步步完成环境准备到启动项目。

---

## 1. 什么是 Docker？

Docker 是一个「容器化」工具，可以把整个运行环境（操作系统、软件依赖、配置文件）打包成一个独立的容器。你不需要在本地安装各种复杂的依赖，只需要安装 Docker，就能一键运行项目。

---

## 2. 安装 Docker

### Windows 用户

1. 下载 **Docker Desktop for Windows**：[https://www.docker.com/products/docker-desktop/](https://www.docker.com/products/docker-desktop/)
2. 双击安装包，按默认选项安装
3. 安装完成后重启电脑
4. 启动 Docker Desktop，等待右下角出现绿色图标（Docker 引擎已启动）

> **注意**: 首次启动 Docker Desktop 时可能会要求你开启 **WSL 2**，按照提示操作即可。
>
> 如果 WSL 更新超时、失败或非常缓慢，可打开 PowerShell 运行以下命令通过直连方式下载：
> ```powershell
> wsl --update --web-download
> ```

### 配置 Docker 镜像加速器（国内用户强烈建议）

由于网络原因，国内用户从 Docker Hub 拉取镜像可能非常缓慢甚至失败。建议配置 Docker 镜像加速器：

1. 打开 Docker Desktop，点击右上角 **齿轮图标** 进入设置

   ![](1.png)

2. 左侧选择 **Docker Engine**，在 JSON 配置中添加 `registry-mirrors`，例如：

   ```json
   {
     "builder": {
       "gc": {
         "defaultKeepStorage": "20GB",
         "enabled": true
       }
     },
     "experimental": false,
     "registry-mirrors": [
       "https://docker.m.daocloud.io"
     ]
   }
   ```

   ![](2.png)

3. 点击右下角 **Apply & Restart**，等待 Docker 重启即可

> **提示**: 如果某个镜像源失效，可尝试更换其他源，如 `https://docker.1ms.run`、`https://dockerpull.com` 等。

### macOS 用户

1. 下载 **Docker Desktop for Mac**：[https://www.docker.com/products/docker-desktop/](https://www.docker.com/products/docker-desktop/)
2. 拖拽到 Applications 文件夹，打开即可

### Linux 用户

参考官方文档：[https://docs.docker.com/engine/install/](https://docs.docker.com/engine/install/)

---

## 3. 验证安装

打开命令行终端，运行以下命令确认 Docker 已正常工作：

**Windows**：打开 PowerShell 或 CMD

```bash
docker --version
docker compose version
```

如果正常输出版本号，说明安装成功。

---

## 5. 验证 GPU 支持（可选）

本项目需要 NVIDIA GPU 进行推理。如果你已安装 NVIDIA 显卡驱动，可以验证 Docker 是否已正确识别 GPU：

```bash
docker run --rm --gpus all nvidia/cuda:12.8.2-runtime-ubuntu24.04 nvidia-smi
```

> **注意**: 上述命令会自动拉取 `nvidia/cuda:12.8.2-runtime-ubuntu24.04` 镜像，体积较大（约数 GB），耗时较长。如果网络条件一般，可以跳过此步骤，直接按项目 README 启动即可。

如果输出显卡信息（GPU 型号、显存等），说明 GPU 配置正确。

> **注意**: Docker Desktop 安装时会自动引导配置 WSL 2 及 GPU 支持。如果上述命令失败，请前往 [NVIDIA 驱动下载](https://www.nvidia.com/Download/index.aspx) 安装最新显卡驱动。

---

## 6. 常用 Docker 操作

### 查看容器列表

```bash
docker ps          # 查看运行中的容器
docker ps -a       # 查看所有容器（含已停止的）
```

### 查看镜像列表

```bash
docker images
```

### 删除容器

```bash
docker rm <容器ID>       # 删除已停止的容器
docker rm -f <容器ID>    # 强制删除运行中的容器
```

### 删除镜像

```bash
docker rmi <镜像ID>      # 删除镜像
```

### 清理无用资源

```bash
docker system prune    # 清理已停止的容器、无用镜像和网络
```

### Docker Compose 常用命令

`docker compose` 是管理多容器项目的核心工具：

```bash
# 启动服务（前台运行，可查看实时日志）
docker compose up

# 启动服务（后台运行）
docker compose up -d

# 查看运行日志
docker compose logs -f

# 停止并删除容器
docker compose down

# 停止服务（保留容器）
docker compose stop

# 重新启动已停止的服务
docker compose start

# 重新构建镜像
docker compose build

# 查看容器状态
docker compose ps
```

---

## 7. 常见问题

### Docker Desktop 启动后一直卡在 "Starting"

- 确保 WSL 2 已启用：打开 PowerShell 运行 `wsl --install`
- 重启电脑后再次尝试
- 在 Docker Desktop 设置中尝试切换到 Hyper-V 后端（如果有）

### 提示 "permission denied" 或 "access denied"

- Windows：确保 Docker Desktop 已启动
- Linux：将当前用户加入 docker 组：`sudo usermod -aG docker $USER`，然后重新登录

### 拉取镜像失败或非常缓慢

- 参考上方「配置 Docker 镜像加速器」部分，配置国内镜像源
- 检查网络连接是否正常

### 端口被占用

如果容器提示端口已被占用，可以修改 `docker-compose.yml` 中的端口映射：

```yaml
ports:
  - "新端口:容器内端口"
```
