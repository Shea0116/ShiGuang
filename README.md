# 拾光（Luma）

> Collect moments, cherish time.
> 收集瞬间，珍藏时光。

一款使用 Flutter 构建的四端便签与重要日子应用，支持 macOS、iOS、Windows
和 Android。数据会先保存在本机 SQLite 中，再通过自建 FastAPI 服务同步到
PostgreSQL，因此断网时也能正常新增、编辑和删除内容。

## 功能

- 便签的新建、编辑、删除、搜索、置顶与颜色分类
- 实时倒计时与累计纪念日
- 用户名或邮箱登录，关闭公开注册
- SQLite 离线存储与待同步操作队列
- 多设备增量同步、幂等重试、软删除与版本冲突保护
- 旧版 `shared_preferences` 数据自动迁移
- 手机底部导航与桌面侧边导航自适应

## 项目结构

```text
.
├── lib/          Flutter 客户端
├── backend/      FastAPI、SQLAlchemy、Alembic 和后端测试
└── deploy/       PostgreSQL、API 和备份容器
```

## 本地运行 Flutter

后端默认地址为 `http://127.0.0.1:8000`：

```bash
flutter pub get
flutter run
```

连接其他 API 地址时通过编译参数传入，地址不会硬编码进仓库：

```bash
flutter run --dart-define=API_BASE_URL=https://luma.soulshea.vip
```

Android 模拟器连接电脑上的本地后端时，使用
`http://10.0.2.2:8000`。正式版本必须使用 HTTPS：

```bash
flutter build apk \
  --dart-define=API_BASE_URL=https://luma.soulshea.vip
```

## 本地运行后端

需要 Python 3.12 以上和 PostgreSQL。也可以直接使用下一节的 Docker
部署方式。

```bash
cd backend
python3 -m venv .venv
.venv/bin/pip install -e '.[dev]'
cp .env.example .env
alembic upgrade head
uvicorn app.main:app --reload
```

测试：

```bash
backend/.venv/bin/pytest backend/tests
flutter analyze
flutter test
```

## 服务器部署

以下操作在服务器上的项目根目录执行。建议将 API 放在独立子域名，例如
`luma.soulshea.vip`。

完整的逐步部署教程见
[《拾光（Luma）服务器部署手册》](docs/server-deployment.md)。

### 1. 配置 DNS 和防火墙

- 为 API 子域名添加指向服务器公网 IP 的 `A` 记录。
- 放行 TCP 80 和 TCP 443。
- 不要向公网开放 PostgreSQL 的 5432 端口。
- 宿主机 Nginx 继续监听 80、443，并将 API 域名转发到
  `http://127.0.0.1:8001`。

### 2. 创建生产配置

```bash
cp deploy/.env.example deploy/.env
openssl rand -hex 24
openssl rand -hex 32
```

将第一个结果填入 `POSTGRES_PASSWORD`，第二个结果填入 `JWT_SECRET`。
`API_HOST_PORT` 默认为 `8001`；如果宿主机已经占用该端口，可以换成其他未
使用的本地端口。`PYPI_INDEX_URL` 默认使用腾讯云 PyPI 镜像，供 API 镜像
构建时下载 Python 依赖。建议使用上述十六进制密码，避免数据库 URL 中的
特殊字符需要额外转义。

### 3. 启动服务

```bash
docker compose --env-file deploy/.env -f deploy/compose.yml up -d --build
docker compose --env-file deploy/.env -f deploy/compose.yml ps
```

数据库迁移会在 API 容器启动时自动执行。验证：

```bash
curl http://127.0.0.1:8001/health
curl https://luma.soulshea.vip/health
```

正常响应为：

```json
{"status":"ok"}
```

公网 HTTPS 地址需要先按照部署手册配置宿主机 Nginx 和 Certbot。

### 4. 创建唯一账户

不传 `--password` 时会在终端中隐藏输入，避免密码进入 Shell 历史：

```bash
docker compose --env-file deploy/.env -f deploy/compose.yml \
  exec api python -m app.cli create-user \
  --username yourname --email you@example.com
```

随后使用该用户名或邮箱登录客户端。

### 5. 构建客户端

所有设备必须使用相同的正式 API 地址构建：

```bash
flutter build apk \
  --dart-define=API_BASE_URL=https://luma.soulshea.vip

flutter build macos \
  --dart-define=API_BASE_URL=https://luma.soulshea.vip
```

iOS 和 Windows 同样传入 `API_BASE_URL`。切换 API 地址后需要重新构建应用。

macOS 与 iOS 使用系统 Keychain 保存登录令牌，Xcode 工程因此启用了
Keychain Sharing entitlement。构建 Apple 平台前，需要在 Xcode 的
Signing & Capabilities 中选择自己的 Development Team；未配置证书时，
macOS/iOS 会在签名阶段停止。

## 数据同步规则

客户端每次修改都会立即写入 SQLite，并以实体为单位合并待上传操作。服务端
按递增 `revision` 返回变化，客户端保存游标后只拉取后续记录。

每条记录带有 `version`。如果某台离线设备提交的基础版本已落后，服务端返回
当前版本，客户端采用服务端内容，避免旧设备复活已删除数据。第一版不会合并
同一条便签中两台设备同时修改的文字。

应用在以下时机尝试同步：

- 登录并打开本地数据库后
- 新增、编辑或删除之后
- 应用重新回到前台时
- 用户点击顶部同步状态时

同步失败不会删除本地修改，操作会保留到下次重试。

## 备份与恢复

`backup` 容器每天生成一次 PostgreSQL 自定义格式备份，默认保留 14 天：

```text
deploy/backups/shiguang-YYYYMMDDTHHMMSSZ.dump
```

该目录仍在同一台服务器上。正式使用后，应再通过对象存储、另一台机器或
加密同步工具定期复制到异地。

恢复前先停止 API，并确认目标数据库可以被覆盖：

```bash
docker compose --env-file deploy/.env -f deploy/compose.yml stop api
docker compose --env-file deploy/.env -f deploy/compose.yml \
  exec -T db pg_restore \
  --clean --if-exists --no-owner \
  -U shiguang -d shiguang < deploy/backups/备份文件.dump
docker compose --env-file deploy/.env -f deploy/compose.yml start api
```

## 安全说明

- `deploy/.env`、`backend/.env` 和本地备份均已加入 `.gitignore`。
- 密码使用 Argon2 哈希，服务端不保存明文密码。
- Access Token 有效期短，Refresh Token 会轮换并可在退出时撤销。
- PostgreSQL 仅位于 Docker 内部网络。
- Nginx 只向本机回环地址上的 API 转发请求，Certbot 管理 TLS 证书。
- 当前便签正文未做端到端加密，服务器数据库管理员可以读取内容。
