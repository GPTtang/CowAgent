# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

CowAgent (formerly `chatgpt-on-wechat`) is an open-source **Agent Harness**: messages arrive through one or more **Channels** (Web console, WeChat, Feishu, DingTalk, WeCom, QQ, Telegram, terminal), the **Agent Core** plans and reasons over memory, knowledge, tools, and skills, a pluggable **Model** (Claude, GPT, Gemini, DeepSeek, Qwen, GLM, Kimi, etc.) generates the response, and the reply flows back out the originating channel. Every layer is decoupled. Codebase is primarily Python; comments and prompts are a mix of English and Chinese.

## Running & developing

- **Run from source:** `python app.py` (starts channels from `config.json`; Web console auto-starts on `:9899` unless `web_console=false`). `python app.py --cmd` runs an interactive terminal channel for quick local testing.
- **Config:** copy `config-template.json` → `config.json` at the repo root and fill in keys. `config.py` defines every recognized setting in the `available_setting` dict (top of file) and `load_config()`; unknown keys are still readable via `conf().get()`. Access config anywhere with `from config import conf` then `conf().get("key", default)`.
- **Dependencies:** `pip install -r requirements.txt` (core) and `pip install -r requirements-optional.txt` (voice, tiktoken, document parsing for `web_fetch`, etc.). Browser tool needs `pip install playwright && playwright install chromium`.
- **Tests:** plain `unittest` (no pytest). Run all: `python -m unittest discover tests`. Single file: `python -m unittest tests.test_minimax_provider`. Single case: `python -m unittest tests.test_minimax_provider.TestMinimaxConst`. Each test file adds the repo root to `sys.path`, so it can also be run directly (`python tests/test_minimax_provider.py`).
- **Service management:** `run.sh` (bash management script) or the `cow` CLI (installed via `pip install -e .`, entry point `cow = cli.cli:main`). Both expose `start | stop | restart | status | logs | update`; `cow` adds `skill`, `knowledge`, `context`, `install-browser`. The CLI manages a backgrounded `app.py` via `.cow.pid`.

## Runtime data lives outside the repo

The agent's working state is **not** in the repo — it lives in the workspace dir (`conf().get("agent_workspace", "~/cow")`, expand with `common.utils.expand_path`):
- `~/cow/skills/` — installed skills (builtins from repo `skills/` are copied here on every startup by `_sync_builtin_skills`).
- `~/cow/mcp.json` — MCP server config (supports both `mcpServers` dict and `mcp_servers` list forms); hot-reloaded.
- `~/cow/AGENT.md`, `USER.md`, `RULE.md`, `MEMORY.md` — context/persona/long-term-memory files re-read into the system prompt on every turn.
- `~/.cow/.env` — API keys auto-synced from `config.json` on startup (see `_migrate_config_to_env`).
- SQLite conversation store + memory/knowledge data under the workspace.

## Architecture: message → reply flow

1. **Channel** (`channel/<name>/`) receives a platform message, normalizes it to a `Context` (`bridge/context.py`), and calls `Channel.build_reply_content` (`channel/channel.py`).
2. If `conf().get("agent", True)` (the default), it routes to `Bridge().fetch_agent_reply(...)`; otherwise to the legacy `fetch_reply_content` (plain chat completion). **Agent mode is the primary path.**
3. **`Bridge`** (`bridge/bridge.py`, a `@singleton`) maps the configured `model` name → bot type (`btype["chat"]`) and lazily builds bots. `get_agent_bridge()` returns the shared **`AgentBridge`**.
4. **`AgentBridge`** (`bridge/agent_bridge.py`) keeps **one `Agent` per `session_id`** for conversation isolation, registers a cancel token, restores/persists conversation history, then calls `agent.run_stream(...)`. `AgentLLMModel` (also in this file) adapts CowAgent's existing `models/` bot infrastructure to the agent's `LLMModel` interface — any OpenAI-compatible bot is dynamically enhanced with `call_with_tools` via `add_openai_compatible_support`.
5. **`AgentInitializer`** (`bridge/agent_initializer.py`) builds each agent: ensures the workspace, sets up memory + embeddings, loads tools, wires the scheduler, loads context files & skills, and builds the system prompt via `PromptBuilder`.
6. **`Agent`** (`agent/protocol/agent.py`) + **`AgentStreamExecutor`** (`agent/protocol/agent_stream.py`) run the tool-call loop: stream LLM output → execute tools → feed results back → repeat until no tool calls or `max_steps`. The full system prompt is **rebuilt from disk on every `run_stream`** (`get_full_system_prompt`), so edits to `AGENT.md`/skills/tools take effect immediately.

### Tools (`agent/tools/`)

`ToolManager` (`agent/tools/tool_manager.py`) is a **singleton**. It discovers tool classes from `agent/tools/__init__.py`'s `__all__`, instantiates per agent, and merges per-tool config from `config.json`'s `tools.<name>` section. Each tool subclasses `BaseTool` (`agent/tools/base_tool.py`), declares a `name`, a JSON schema, a `ToolStage` (`PRE_PROCESS` = model-callable, `POST_PROCESS` = runs after the turn), and returns a `ToolResult`. Built-ins: `read`/`write`/`edit`/`ls`, `bash`, `send`, `web_fetch`, `web_search`, `vision`, `browser`, `scheduler`, `env_config`, `memory_search`/`memory_get`, plus dynamic **MCP** tools.

- **Conditional tools:** `web_search` is only loaded when a search provider key exists (`WebSearch.is_available()`); it's hot-added/removed by `_refresh_conditional_tools` when env vars change.
- **MCP:** servers boot **asynchronously in a background thread** so first-message latency isn't blocked by `npx`/`uvx` downloads. `mcp.json` is hot-reloaded after each message (diff-based: add/remove/restart only changed servers) via `refresh_mcp_if_changed` + `sync_mcp_into_agent`.
- **Adding a tool:** create `agent/tools/<name>/<name>.py` with a `BaseTool` subclass, export it from `agent/tools/__init__.py`'s `__all__`. Tools needing the workspace cwd / memory are configured in `AgentInitializer._load_tools`.

### Skills (`agent/skills/`, builtins in `skills/`)

Skills are higher-level workflows defined by a `SKILL.md` (YAML frontmatter `name`/`description` + Markdown body) plus optional bundled resources. `SkillManager` loads them from the workspace `skills/` dir and injects a skills catalog into the system prompt. Builtin skills (`skill-creator`, `knowledge-wiki`, `image-generation`) live in the repo `skills/` and are synced to the workspace on startup.

### Memory & Knowledge (`agent/memory/`, `agent/knowledge/`)

Three-tier long-term memory: conversation context (short) → daily summaries (mid) → `MEMORY.md` (long). A nightly **Deep Dream** pass (`_daily_flush_loop` at ~23:55, `_flush_all_agents`) distills daily memories into refined entries. Retrieval is hybrid keyword + vector; embeddings are provider-pluggable (`embedding_provider` config, default legacy OpenAI→LinkAI auto-pick). On a dim mismatch, vector search silently no-ops and keyword search takes over until `/memory rebuild-index`.

### Models (`models/`) & Channels (`channel/`)

- `models/bot_factory.py` creates the bot for a `bot_type` (`const.py` holds the type constants). Most providers are OpenAI-compatible; `Bridge.__init__` and `AgentLLMModel._resolve_bot_type` both map model-name prefixes (`claude`/`gemini`/`glm`/`qwen`/`deepseek`/`doubao`/`kimi`/`ernie`/`minimax`...) → bot type — **keep these two maps in sync when adding a provider.**
- `channel/channel_factory.py` instantiates channels by name. `ChannelManager` (`app.py`) runs each channel in its own daemon thread and supports dynamic add/remove/restart at runtime (used by the web console). To add a channel, follow `channel/feishu/feishu_channel.py` as the reference and register it in `channel_factory.py` (and `_clear_singleton_cache` in `app.py` if it's a singleton).

## Conventions & gotchas

- **`channel_type` is multi-valued.** Parse it with the list/CSV/string logic in `app.py:_parse_channel_type`; never assume it's a plain string (it may be a list).
- **Conversation history is text-only across turns.** `_filter_text_only_messages` strips all `tool_use`/`tool_result` chains and intermediate thoughts when persisting/restoring — only the user query and final assistant text survive. This is deliberate: it avoids cross-model tool-format 400s and saves tokens. Don't try to round-trip tool calls through the conversation store.
- **Scheduler sessions** use `scheduler_`-prefixed session IDs with tighter context windows and sliding-window pruning (`_SCHEDULED_MARKER`); the `scheduler` tool is excluded during scheduled-task execution to prevent recursion.
- **Cost knobs:** `agent_max_steps`, `agent_max_context_tokens`, `agent_max_context_turns`, `enable_thinking`, `reasoning_effort` — all in `config.json`.
- Failures in memory/MCP/persistence are designed to be **non-fatal and logged**, never to break the reply path. Preserve that when editing those code paths.
- Use `from common.log import logger` for logging.
