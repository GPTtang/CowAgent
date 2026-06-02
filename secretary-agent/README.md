# 社长秘书 Agent(基于 CowAgent)

一个面向「社长 / 会长 / 总裁」的私人秘书 Agent,作为 **覆盖层(overlay)** 构建在 [CowAgent](../README.md) 之上 —— **不修改 CowAgent 源码**,只通过工作区文件(人设 / 规则)、自定义技能、配置与 MCP 对接来定制。CowAgent 升级时本项目不冲突。

## 它能做什么

- **每日简报**:早晨主动推送当天日程、重要待办、天气(`skills/daily-briefing`,配合 CowAgent 的 `scheduler` 定时)
- **会议安排**:解析需求 → 查空档 → 发邀请 → 设提醒(`skills/meeting-scheduler`)
- **周报汇总**:按周收集进展、自动成稿(`skills/weekly-report`)
- **长期记忆**:记住社长的偏好、人脉、决策口径(CowAgent 三层记忆 + Deep Dream)
- **多渠道**:微信 / 飞书 / 钉钉 / 企微 / Web 任选(CowAgent channel)
- **企业系统对接**:日历、邮件、OA、CRM 通过 MCP 零代码挂接(`workspace/mcp.json.example`)

## 设计原则

1. **覆盖而非分叉**:所有定制都落在 `workspace/`(对应 `~/cow`)和 `config.json`,不碰 `agent/`、`channel/`、`models/` 源码。
2. **先确认再行动**:对外动作(代发消息、改日程、发邮件)默认先向社长确认,见 `workspace/RULE.md`。
3. **单主人 + 白名单**:只服务社长本人,其他人无法驱动,见部署文档的白名单配置。
4. **保密优先**:敏感信息只落本地工作区,部署在可信环境。

## 快速开始

```bash
# 1. 先装好并能跑通 CowAgent(见上级 README)
# 2. 把本覆盖层同步进 CowAgent 工作区(默认 ~/cow)
cd secretary-agent
bash install.sh                 # 同步 workspace/* 到 ~/cow(会先备份已有文件)

# 3. 用秘书配置启动 CowAgent
cp config.json.example ../config.json   # 然后填入你的模型 key / 渠道配置
cd .. && python app.py
```

填写 `~/cow/USER.md`(社长档案)、按需配置 `~/cow/mcp.json`(日历/邮件),即可开始使用。

详见 [`docs/deployment.md`](docs/deployment.md)。

## 目录结构

```
secretary-agent/
├── README.md
├── install.sh                  # 把 workspace/ 同步进 ~/cow(带备份)
├── config.json.example         # 为秘书场景调好的 CowAgent 配置
├── workspace/                  # 部署时叠加到 ~/cow 的内容
│   ├── AGENT.md                # 秘书人设(语气、汇报格式、行为准则)
│   ├── USER.md                 # 社长档案模板(请填写)
│   ├── RULE.md                 # 硬规则:确认机制 / 保密 / 白名单
│   ├── mcp.json.example        # 日历 / 邮件等 MCP 服务占位配置
│   └── skills/                 # 秘书专属技能
│       ├── daily-briefing/SKILL.md
│       ├── meeting-scheduler/SKILL.md
│       └── weekly-report/SKILL.md
└── docs/
    └── deployment.md           # 部署、白名单、定时、安全
```
