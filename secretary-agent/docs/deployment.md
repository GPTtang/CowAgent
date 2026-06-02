# 部署指南:社长秘书 Agent

本项目是 CowAgent 的覆盖层。部署 = 跑通 CowAgent + 叠加本层文件 + 做好单主人/安全配置。

## 1. 跑通 CowAgent

按 CowAgent 主 README 安装并能正常启动(本地 / Docker / 服务器均可)。确认 Web 控制台或目标 IM 渠道可收发消息。

## 2. 叠加秘书覆盖层

```bash
cd secretary-agent
bash install.sh          # 同步 AGENT/USER/RULE.md 与 skills 到 ~/cow(自动备份)
```

如工作区不在默认位置:`COW_WORKSPACE=/your/path bash install.sh`(需与 config 里的 `agent_workspace` 一致)。

填写 `~/cow/USER.md`(社长档案),这是秘书"认识"社长的基础。

## 3. 选模型与渠道

```bash
cp config.json.example ../config.json   # 在 CowAgent 根目录
```

编辑 `config.json`:
- `model` + 对应 `*_api_key`:推荐能力强的模型(秘书要做规划/判断),如 `claude-opus-4-8`。
- `channel_type`:社长常用的渠道(`feishu` / `weixin` / `dingtalk` / `wecom_bot` / `web`),可多选用逗号分隔。
- 成本控制:`agent_max_steps`、`agent_max_context_turns`、`enable_thinking`、`reasoning_effort`。秘书常驻,注意 token 成本。

启动:`python app.py`(或 `cow start` / `./run.sh start`)。

## 4. 单主人 + 白名单(重要)

秘书只应服务社长本人。CowAgent 框架按 `session_id` 隔离会话,但**默认不限制谁能对话**,需要你在渠道层加白名单:

- **简单做法**:用 `godcmd` 插件把社长设为管理员,并在 `plugins/` 层对非白名单用户拒绝服务;或
- **渠道层过滤**:在所用渠道的 `*_channel.py` 入口处校验发送者 ID(企业 IM 通常带稳定 user_id),非社长本人直接忽略或回固定话术。
- `RULE.md` 已写入身份核验约束作为"提示词层"兜底,但**不能替代渠道层鉴权**——提示词可被绕过,真正的访问控制要落在渠道层。

> 这是本项目唯一建议改动 CowAgent 源码(渠道入口)的地方;若想保持零侵入,可改用插件实现。

## 5. 定时主动汇报

让秘书每天早晨自动推简报、每周五汇总周报 —— 直接对秘书说一句即可,它会用 `scheduler` 工具落地,例如:

> "以后每天早上 8 点给我发当日简报"
> "每周五下午 5 点把本周周报整理给我"

定时任务以独立 session 运行,结果会回注到社长的会话(CowAgent 的 `scheduler_inject_to_session` 机制),便于追问。

## 6. 安全与保密

- 部署在**可信环境**:Agent 有本地系统访问权限(`bash` 工具等),记忆/知识以明文落在 `~/cow`。
- Web 控制台对外开放时,务必设 `web_password`,并限制 `9899` 端口访问来源。
- 企业系统密钥放 `~/cow/mcp.json` 的 `env` 或 `~/.cow/.env`,不要写进对话或提交到仓库。
- 定期审阅 `~/cow/MEMORY.md` 与知识库,确认没有不该长期留存的敏感信息。

## 升级 CowAgent

因为是覆盖层,升级 CowAgent 主体后,本层文件不受影响。若 `SKILL.md` 格式或 config 键有变动,对照主仓库 `CLAUDE.md` 调整即可。
