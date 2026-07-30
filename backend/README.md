# 拾光（Luma）同步 API

FastAPI 服务提供四个主要能力：

- `POST /auth/login`：用户名或邮箱登录
- `POST /auth/refresh`：轮换 Refresh Token
- `POST /sync/push`：批量、幂等地提交本地操作
- `GET /sync/pull?cursor=0`：按 revision 增量拉取变化

完整交互结构可在服务启动后查看 `/docs`。生产环境不提供公开注册接口，账户
只能通过 `python -m app.cli create-user` 创建。

## 同步数据表

- `notes`、`moment_events`：当前实体与软删除墓碑
- `sync_changes`：单调递增的变化序号
- `processed_operations`：客户端重试去重
- `refresh_tokens`：可撤销、可轮换的登录会话

写入时客户端必须提交 `base_version`。版本不匹配时操作不会覆盖服务器数据，
响应状态为 `conflict` 并带回服务器当前实体。
