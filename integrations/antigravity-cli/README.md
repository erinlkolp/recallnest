# Antigravity CLI Integration

> Antigravity CLI (`agy`) integration guide: one-click setup for MCP, tool permissions, and continuity rules so Antigravity CLI proactively restores stable context in fresh windows.

## Quick Start

```bash
bash integrations/antigravity-cli/setup.sh
```

## What It Does

- Adds RecallNest as an MCP server in `~/.gemini/config/mcp_config.json` (with `resume_context`, `search_memory`, and `checkpoint_session` marked `eager: true` for single-turn invocation while keeping the remaining tools lazy-loaded)
- Adds `mcp(recallnest/*)` to `permissions.allow` in `~/.gemini/antigravity-cli/settings.json` so RecallNest MCP tools run without repeated approval prompts
- Installs a managed RecallNest continuity block in `~/.gemini/config/GEMINI.md`

## Continuity Rules

The managed block comes from [gemini-md-snippet.md](gemini-md-snippet.md) and tells Antigravity CLI to:

- call `resume_context` at the start of fresh windows or continuity-sensitive tasks
- run lightweight `search_memory` on task pivots inside the same project before repo exploration drifts
- reuse known `scope` / `sessionId` and the resolved scope returned by `resume_context` in follow-up recall calls
- treat recalled or startup-hook repo state as unverified until this window explicitly checks the repo
- save `checkpoint_session` before leaving resumable work
- do not inspect repo state just to enrich a close-window checkpoint unless the user explicitly asked for repo state
- do not write unverified repo-state claims into `checkpoint_session`
- capture durable facts with `store_memory` and reusable workflows with `store_workflow_pattern`

## Shared Index

Antigravity CLI shares the same LanceDB index as Claude Code and Codex. Memories ingested from any source are searchable by all three.

## Manual Setup

### 1. Add the MCP server

Using the `agy` CLI:

```bash
agy mcp add recallnest -- bun run RECALLNEST_PATH/src/mcp-server.ts
```

Or add directly to `~/.gemini/config/mcp_config.json` (includes eager loading for core continuity tools):

```json
{
  "mcpServers": {
    "recallnest": {
      "command": "bun",
      "args": ["run", "RECALLNEST_PATH/src/mcp-server.ts"],
      "tools": {
        "resume_context": { "eager": true },
        "search_memory": { "eager": true },
        "checkpoint_session": { "eager": true }
      }
    }
  }
}
```

Replace `RECALLNEST_PATH` with your actual path.

### 2. Allow RecallNest MCP tools (optional)

By default, Antigravity CLI prompts before MCP tool calls. To auto-allow RecallNest tools, add `mcp(recallnest/*)` to `permissions.allow` in `~/.gemini/antigravity-cli/settings.json`:

```json
{
  "permissions": {
    "allow": [
      "mcp(recallnest/*)"
    ]
  }
}
```

### 3. Add global continuity rules

Copy [gemini-md-snippet.md](gemini-md-snippet.md) into `~/.gemini/config/GEMINI.md` (or a workspace `GEMINI.md` / `AGENTS.md`) if you are not using `setup.sh`.

## Verify

Check that RecallNest is registered:

```bash
agy mcp list
```

Then start `agy` (or run `/mcp` in an active session to confirm `recallnest` is connected) and ask:

> "resume my context for RecallNest continuity work"

If `resume_context` or `search_memory` is called, you're set.
