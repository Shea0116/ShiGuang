# 拾光（Luma）服务器部署手册

> Collect moments, cherish time.
> 收集瞬间，珍藏时光。

本文适用于以下环境：

- 一台位于中国大陆、已安装 Docker 的 Linux 服务器
- 4 核 CPU、4 GB 内存
- 一个已经备案的域名
- 拾光（Luma）Flutter 项目当前版本
- 仅供个人使用，不开放注册

部署完成后，整体结构如下：

```text
手机 / 电脑上的拾光 App
             │
             │ HTTPS
             ▼
   luma.soulshea.vip
             │
          Nginx
             │
          FastAPI
             │
        PostgreSQL
```

PostgreSQL 不会暴露到公网，外部只能通过 HTTPS API 访问数据。

---

## 一、部署前需要准备什么

请提前准备：

1. API 域名 `luma.soulshea.vip`
2. 服务器公网 IP
3. 服务器 SSH 登录账户
4. 项目代码所在的私有 Git 仓库，或者将项目上传到服务器的方法
5. 服务器安全组或防火墙的管理权限

不需要单独购买 SSL 证书。宿主机上的 Nginx 提供反向代理，Certbot 负责申请
并续期 HTTPS 证书。

本文已经使用正式 API 域名 `luma.soulshea.vip`。

---

## 二、解析 API 子域名

进入域名服务商的 DNS 管理页面，添加一条记录：

| 配置项 | 填写内容 |
|---|---|
| 记录类型 | `A` |
| 主机记录 | `luma` |
| 记录值 | 服务器公网 IP |
| TTL | 默认值 |

主域名为 `soulshea.vip`，配置完成后的 API 地址就是：

```text
https://luma.soulshea.vip
```

等待几分钟后，可以在本地电脑检查：

```bash
ping luma.soulshea.vip
```

`ping` 被服务器禁用也不代表解析失败，更可靠的检查方式是：

```bash
nslookup luma.soulshea.vip
```

输出的 IP 应当与服务器公网 IP 一致。

如果域名位于中国大陆服务器上，请确认该主域名已经完成 ICP 备案，并按云厂商
要求完成公安备案或其他必要配置。

---

## 三、开放服务器端口

在云服务器安全组中放行：

| 协议 | 端口 | 用途 |
|---|---:|---|
| TCP | 22 | SSH，仅建议对自己的 IP 开放 |
| TCP | 80 | Certbot 验证及 HTTP 跳转 |
| TCP | 443 | HTTPS API |

不要放行 PostgreSQL 的 `5432` 端口。

如果服务器启用了 UFW，可以执行：

```bash
sudo ufw allow 80/tcp
sudo ufw allow 443/tcp
sudo ufw status
```

执行前请确认 SSH 端口已经被允许，避免把自己锁在服务器外。

---

## 四、检查 Docker 环境

登录服务器：

```bash
ssh 你的用户名@服务器公网IP
```

检查 Docker：

```bash
docker --version
docker compose version
```

两个命令都应正常输出版本信息。如果像下面这样提示 `docker: command not
found`，说明 Docker 尚未安装：

```text
Command 'docker' not found
```

建议使用 Docker 官方 APT 仓库安装 Docker Engine 与 Compose 插件，不要使用
Snap 版，也不要只安装 Ubuntu 提示的 `docker.io` 包。

先安装仓库所需工具：

```bash
sudo apt update
sudo apt install -y ca-certificates curl
sudo install -m 0755 -d /etc/apt/keyrings
```

添加 Docker 官方签名密钥：

```bash
sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg \
  -o /etc/apt/keyrings/docker.asc
sudo chmod a+r /etc/apt/keyrings/docker.asc
```

添加 Docker 官方 APT 仓库：

```bash
sudo tee /etc/apt/sources.list.d/docker.sources > /dev/null <<EOF
Types: deb
URIs: https://download.docker.com/linux/ubuntu
Suites: $(. /etc/os-release && echo "${UBUNTU_CODENAME:-$VERSION_CODENAME}")
Components: stable
Architectures: $(dpkg --print-architecture)
Signed-By: /etc/apt/keyrings/docker.asc
EOF
```

安装 Docker Engine、Buildx 和 Compose：

```bash
sudo apt update
sudo apt install -y \
  docker-ce \
  docker-ce-cli \
  containerd.io \
  docker-buildx-plugin \
  docker-compose-plugin
```

启动 Docker 并设置开机自动启动：

```bash
sudo systemctl enable --now docker
sudo systemctl status docker --no-pager
```

运行官方测试容器：

```bash
sudo docker run --rm hello-world
```

如果最后看到 `Hello from Docker!`，说明 Docker Engine 工作正常。

将当前用户加入 Docker 用户组：

```bash
sudo usermod -aG docker "$USER"
```

然后退出当前 SSH 会话并重新登录。重新登录后验证：

```bash
docker --version
docker compose version
docker ps
```

不要使用旧的 `docker-compose` 命令，本文统一使用新版
`docker compose`。

---

## 五、确认 Nginx 和本地转发端口

执行：

```bash
sudo systemctl status nginx --no-pager
sudo nginx -t
sudo ss -lntup | grep -E ':(80|443)([[:space:]]|$)'
```

80 和 443 端口应当由现有 Nginx 监听。不要停止 Nginx，否则服务器上的其他
网站也会中断。

拾光 API 默认只映射到宿主机回环地址的 8001 端口。确认该端口空闲：

```bash
sudo ss -lntup | grep -E ':8001([[:space:]]|$)'
```

没有输出表示可以继续。如果已经被占用，在后面的 `deploy/.env` 中把
`API_HOST_PORT` 改为其他空闲端口，并将 Nginx 配置中的端口同步修改。

不要使用 `grep -E ':80|:443'` 判断端口，因为它会把 `8000`、`8001` 等端口
误认为 80 端口。

---

## 六、将项目上传到服务器

建议把代码放在：

```text
/opt/shiguang
```

创建目录：

```bash
sudo mkdir -p /opt/shiguang
sudo chown -R "$USER":"$USER" /opt/shiguang
```

### 方式 A：从私有 Git 仓库克隆

```bash
git clone 你的私有仓库地址 /opt/shiguang
cd /opt/shiguang
```

### 方式 B：从本地电脑上传

在本地项目根目录执行：

```bash
rsync -av \
  --exclude '.git' \
  --exclude '.dart_tool' \
  --exclude 'build' \
  --exclude 'backend/.venv' \
  --exclude 'deploy/.env' \
  --exclude 'deploy/backups' \
  ./ 你的用户名@服务器公网IP:/opt/shiguang/
```

上传后回到服务器：

```bash
cd /opt/shiguang
ls
```

应当能够看到 `backend`、`deploy`、`lib` 和 `pubspec.yaml`。

---

## 七、创建生产环境配置

进入项目目录：

```bash
cd /opt/shiguang
cp deploy/.env.example deploy/.env
```

生成数据库密码：

```bash
openssl rand -hex 24
```

生成 JWT 密钥：

```bash
openssl rand -hex 32
```

保存这两个命令的输出，然后编辑配置：

```bash
nano deploy/.env
```

示例：

```dotenv
API_HOST_PORT=8001
PYPI_INDEX_URL=https://mirrors.cloud.tencent.com/pypi/simple
POSTGRES_PASSWORD=这里填写第一个随机字符串
JWT_SECRET=这里填写第二个随机字符串
ACCESS_TOKEN_MINUTES=15
REFRESH_TOKEN_DAYS=90
BACKUP_RETENTION_DAYS=14
ALLOWED_ORIGINS=[]
```

注意：

- `API_HOST_PORT` 只监听在 `127.0.0.1`，不需要在安全组或 UFW 中开放。
- `PYPI_INDEX_URL` 仅用于构建 API 镜像时下载 Python 依赖。腾讯云服务器默认
  使用腾讯云 PyPI 镜像。
- `POSTGRES_PASSWORD` 和 `JWT_SECRET` 不要使用示例值。
- `.env` 不要上传到 Git。
- 不要把真实密码复制到聊天、截图或公开文档中。

限制配置文件权限：

```bash
chmod 600 deploy/.env
```

---

## 八、启动服务

在项目根目录执行：

```bash
docker compose \
  --env-file deploy/.env \
  -f deploy/compose.yml \
  up -d --build
```

第一次启动需要下载镜像和 Python 依赖，可能需要几分钟。

检查容器状态：

```bash
docker compose \
  --env-file deploy/.env \
  -f deploy/compose.yml \
  ps
```

应当看到以下服务：

- `db`
- `api`
- `backup`

其中 `db` 和 `api` 应处于 `healthy` 状态。

查看所有服务日志：

```bash
docker compose \
  --env-file deploy/.env \
  -f deploy/compose.yml \
  logs --tail=200
```

持续查看日志：

```bash
docker compose \
  --env-file deploy/.env \
  -f deploy/compose.yml \
  logs -f
```

按 `Ctrl+C` 只会退出日志查看，不会停止服务。

---

## 九、配置 Nginx 并验证 HTTPS

先验证 Docker API 可以从宿主机访问：

```bash
curl http://127.0.0.1:8001/health
```

正常响应：

```json
{"status":"ok"}
```

如果修改过 `API_HOST_PORT`，这里也要使用修改后的端口。

创建 Nginx 站点配置：

```bash
sudo nano /etc/nginx/sites-available/luma.soulshea.vip
```

写入：

```nginx
server {
    listen 80;
    listen [::]:80;
    server_name luma.soulshea.vip;

    location / {
        proxy_pass http://127.0.0.1:8001;
        proxy_http_version 1.1;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_connect_timeout 10s;
        proxy_read_timeout 60s;
        proxy_send_timeout 60s;
    }
}
```

启用站点并重新加载 Nginx：

```bash
sudo ln -s /etc/nginx/sites-available/luma.soulshea.vip \
  /etc/nginx/sites-enabled/luma.soulshea.vip
sudo nginx -t
sudo systemctl reload nginx
```

如果符号链接已经存在，不需要重复创建。先检查 HTTP 转发：

```bash
curl http://luma.soulshea.vip/health
```

安装 Certbot 的 Nginx 插件并申请证书：

```bash
sudo apt update
sudo apt install -y certbot python3-certbot-nginx
sudo certbot --nginx -d luma.soulshea.vip
```

选择将 HTTP 自动重定向到 HTTPS。然后验证：

```bash
curl https://luma.soulshea.vip/health
sudo certbot renew --dry-run
```

也可以在电脑浏览器打开：

```text
https://luma.soulshea.vip/health
```

如果申请失败，先确认域名已经解析到当前服务器，并查看 Nginx 日志：

```bash
sudo tail -n 200 /var/log/nginx/error.log
```

---

## 十、创建自己的登录账户

拾光没有公开注册页面，账户必须在服务器上创建。

执行：

```bash
docker compose \
  --env-file deploy/.env \
  -f deploy/compose.yml \
  exec api python -m app.cli create-user \
  --username 你的用户名 \
  --email 你的邮箱
```

终端会要求输入两次密码。输入过程中不会显示字符，这是正常现象。

密码至少 12 位，建议使用密码管理器生成。

用户名要求：

- 长度 3～64 位
- 只能包含小写字母、数字、点、横线和下划线

创建成功后会显示用户 ID。

不要重复运行创建命令，否则会提示用户名或邮箱已经存在。

---

## 十一、让 Flutter 客户端连接服务器

API 地址通过 Flutter 的 `dart-define` 写入构建产物。

### Android

```bash
flutter build apk --release \
  --dart-define=API_BASE_URL=https://luma.soulshea.vip
```

生成文件通常位于：

```text
build/app/outputs/flutter-apk/app-release.apk
```

### macOS

```bash
flutter build macos --release \
  --dart-define=API_BASE_URL=https://luma.soulshea.vip
```

### Windows

在 Windows 电脑上执行：

```powershell
flutter build windows --release `
  --dart-define=API_BASE_URL=https://luma.soulshea.vip
```

### iOS

```bash
flutter build ios --release \
  --dart-define=API_BASE_URL=https://luma.soulshea.vip
```

macOS 和 iOS 使用 Keychain 保存登录令牌，因此必须在 Xcode 中打开工程，在
`Signing & Capabilities` 中选择自己的 Apple Development Team。

每次更换 API 域名后，都需要重新构建客户端。

---

## 十二、第一次登录和旧数据迁移

安装新版本后：

1. 打开拾光。
2. 输入刚刚创建的用户名或邮箱。
3. 输入密码并登录。
4. 等待顶部状态从“正在同步”变成“已同步”。

如果设备上已经安装过旧版本：

- 原有 `shared_preferences` 数据会自动导入 SQLite。
- 导入后的数据会加入上传队列。
- 网络正常时会自动同步到服务器。
- 每台旧设备只会执行一次迁移。

建议先选一台保存了完整旧数据的设备登录，等它显示“已同步”后，再登录其他
设备。

---

## 十三、验证多端同步

建议按以下方式测试：

1. 在设备 A 新建便签“同步测试 A”。
2. 等待顶部显示“已同步”。
3. 在设备 B 打开拾光或将应用切回前台。
4. 确认设备 B 出现该便签。
5. 让设备 B 断网，编辑这张便签。
6. 恢复网络，点击顶部同步状态。
7. 确认设备 A 最终收到更新。
8. 再测试删除便签和新增重要日子。

如果两个设备离线时同时修改同一条内容，当前版本会保留服务器已经接受的较新
版本，防止旧设备覆盖或复活已删除记录。

---

## 十四、数据库备份

`backup` 容器会每天生成一次备份，默认保留 14 天。

备份目录：

```text
/opt/shiguang/deploy/backups/
```

查看备份：

```bash
ls -lh deploy/backups
```

仅保存在同一台服务器上的备份无法防止硬盘损坏或服务器丢失。建议再增加一种
异地备份：

- 云对象存储
- 另一台服务器
- 定期下载到本地电脑
- 加密后同步到网盘

手动立即备份：

```bash
mkdir -p deploy/backups
docker compose \
  --env-file deploy/.env \
  -f deploy/compose.yml \
  exec -T db pg_dump \
  --format=custom \
  -U shiguang \
  -d shiguang \
  > "deploy/backups/manual-$(date +%Y%m%d-%H%M%S).dump"
```

---

## 十五、从备份恢复

恢复操作会覆盖当前数据库。开始前先额外保存一次当前数据。

停止 API：

```bash
docker compose \
  --env-file deploy/.env \
  -f deploy/compose.yml \
  stop api
```

恢复指定备份：

```bash
docker compose \
  --env-file deploy/.env \
  -f deploy/compose.yml \
  exec -T db pg_restore \
  --clean \
  --if-exists \
  --no-owner \
  -U shiguang \
  -d shiguang \
  < deploy/backups/你的备份文件.dump
```

重新启动 API：

```bash
docker compose \
  --env-file deploy/.env \
  -f deploy/compose.yml \
  start api
```

检查：

```bash
curl https://luma.soulshea.vip/health
```

---

## 十六、以后如何更新服务

更新前先备份数据库。

如果使用 Git：

```bash
cd /opt/shiguang
git pull
```

重新构建并启动：

```bash
docker compose \
  --env-file deploy/.env \
  -f deploy/compose.yml \
  up -d --build
```

数据库迁移会在 API 容器启动时自动执行。

查看状态和日志：

```bash
docker compose \
  --env-file deploy/.env \
  -f deploy/compose.yml \
  ps

docker compose \
  --env-file deploy/.env \
  -f deploy/compose.yml \
  logs --tail=200 api
```

不要执行会删除数据卷的命令，例如：

```text
docker compose down -v
```

`-v` 会删除 PostgreSQL 数据卷。

---

## 十七、常用维护命令

查看状态：

```bash
docker compose --env-file deploy/.env -f deploy/compose.yml ps
```

查看 API 日志：

```bash
docker compose \
  --env-file deploy/.env \
  -f deploy/compose.yml \
  logs --tail=200 api
```

查看数据库日志：

```bash
docker compose \
  --env-file deploy/.env \
  -f deploy/compose.yml \
  logs --tail=200 db
```

重启 API：

```bash
docker compose \
  --env-file deploy/.env \
  -f deploy/compose.yml \
  restart api
```

停止所有服务但保留数据：

```bash
docker compose \
  --env-file deploy/.env \
  -f deploy/compose.yml \
  down
```

重新启动：

```bash
docker compose \
  --env-file deploy/.env \
  -f deploy/compose.yml \
  up -d
```

查看磁盘空间：

```bash
df -h
docker system df
du -sh deploy/backups
```

---

## 十八、常见问题排查

### 1. `curl` 无法连接

检查：

```bash
docker compose --env-file deploy/.env -f deploy/compose.yml ps
curl http://127.0.0.1:8001/health
sudo nginx -t
```

确认云服务器安全组和系统防火墙都放行了 80、443。

### 2. Certbot 无法申请证书

检查：

- DNS 是否已经指向当前服务器
- 80、443 是否开放
- 域名是否被其他服务器代理
- 服务器时间是否正确
- Nginx 中是否存在重复的 `server_name`

查看日志：

```bash
sudo tail -n 300 /var/log/letsencrypt/letsencrypt.log
sudo tail -n 200 /var/log/nginx/error.log
```

### 3. API 容器不断重启

查看：

```bash
docker compose \
  --env-file deploy/.env \
  -f deploy/compose.yml \
  logs --tail=300 api
```

常见原因：

- `JWT_SECRET` 长度不足 32 位
- 数据库密码不一致
- `.env` 中包含多余引号或空格
- 数据库尚未健康

### 4. 构建 API 时提示 `No matching distribution found`

如果错误类似：

```text
Could not find a version that satisfies the requirement fastapi
No matching distribution found for fastapi
```

通常不是依赖版本有误，而是服务器无法稳定访问当前 PyPI 软件源。项目默认
通过腾讯云 PyPI 镜像下载依赖，并配置了较长超时和重试。确认
`deploy/.env` 包含：

```dotenv
PYPI_INDEX_URL=https://mirrors.cloud.tencent.com/pypi/simple
```

重新上传最新的 `backend/Dockerfile`、`deploy/compose.yml` 和
`deploy/.env.example` 后，不使用旧构建缓存重试：

```bash
docker compose \
  --env-file deploy/.env \
  -f deploy/compose.yml \
  build --no-cache api

docker compose \
  --env-file deploy/.env \
  -f deploy/compose.yml \
  up -d
```

如果腾讯云镜像仍不可用，可以临时将 `PYPI_INDEX_URL` 改为：

```dotenv
PYPI_INDEX_URL=https://mirrors.tuna.tsinghua.edu.cn/pypi/web/simple
```

修改后再次执行上述构建命令。

### 5. 客户端显示“离线使用”

检查：

1. 浏览器能否打开 `/health`
2. 构建客户端时是否传入了正确的 `API_BASE_URL`
3. API 地址是否为 HTTPS
4. 设备时间是否准确
5. API 日志是否出现 401 或 422

客户端离线期间的操作不会丢失，网络恢复后可以点击顶部状态重试。

### 6. 登录提示用户名或密码错误

- 用户名会自动转成小写。
- 确认账户创建命令已经成功完成。
- 确认客户端连接的是当前服务器，而不是默认的本地地址。

### 7. 服务器磁盘逐渐变满

检查：

```bash
du -sh deploy/backups
docker system df
```

备份默认只保留 14 天。不要随意删除 PostgreSQL 数据卷。

### 8. 拉取镜像时出现 `registry-1.docker.io i/o timeout`

这说明 Docker 服务已经启动，但服务器无法稳定连接 Docker Hub。腾讯云上海
地域的服务器可以优先使用腾讯云内网镜像加速地址。

备份已有 Docker 配置：

```bash
sudo mkdir -p /etc/docker
if [ -f /etc/docker/daemon.json ]; then
  sudo cp /etc/docker/daemon.json /etc/docker/daemon.json.bak
fi
```

创建镜像加速配置：

```bash
sudo tee /etc/docker/daemon.json > /dev/null <<'EOF'
{
  "registry-mirrors": [
    "https://mirror.ccs.tencentyun.com"
  ]
}
EOF
```

重新启动 Docker：

```bash
sudo systemctl daemon-reload
sudo systemctl restart docker
sudo systemctl status docker --no-pager
```

确认配置生效：

```bash
sudo docker info | sed -n '/Registry Mirrors/,+4p'
```

再次测试：

```bash
sudo docker run --rm hello-world
```

腾讯云镜像地址只支持腾讯云内网。如果服务器并非腾讯云，或者该地址仍然超时，
可以改用其他可信镜像服务或将所需镜像推送到自己的容器镜像仓库。

---

## 十九、上线检查清单

部署完成后逐项确认：

- [ ] API 子域名已经解析到服务器
- [ ] TCP 80、TCP 443 已开放
- [ ] PostgreSQL 5432 未向公网开放
- [ ] `deploy/.env` 已设置真实随机密钥
- [ ] `deploy/.env` 权限为 600
- [ ] `db`、`api`、`backup` 三个容器均正常运行
- [ ] Nginx 已将 API 域名转发到 `127.0.0.1:8001`
- [ ] `/health` 可以通过 HTTPS 访问
- [ ] 已创建个人账户
- [ ] Flutter 使用正式 API 地址重新构建
- [ ] 至少两台设备通过了同步测试
- [ ] `deploy/backups` 中已经出现备份
- [ ] 已配置异地备份
- [ ] 没有把 `.env`、密码或备份提交到 Git

完成以上检查后，拾光（Luma）就具备了个人使用所需的多端离线同步与服务器数据存储能力。
