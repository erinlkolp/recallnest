#!/usr/bin/env bash
# RecallNest — Antigravity CLI (agy) MCP setup (idempotent)
# Usage: bash integrations/antigravity-cli/setup.sh

set -euo pipefail

AGY_CONFIG_DIR="$HOME/.gemini/config"
AGY_MCP_CONFIG="$AGY_CONFIG_DIR/mcp_config.json"
AGY_GEMINI_MD="$AGY_CONFIG_DIR/GEMINI.md"
AGY_CLI_DIR="$HOME/.gemini/antigravity-cli"
AGY_SETTINGS="$AGY_CLI_DIR/settings.json"
LEGACY_GEMINI_MD="$HOME/.gemini/GEMINI.md"

RECALLNEST_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
MCP_ENTRY="$RECALLNEST_DIR/src/mcp-server.ts"
RULES_SNIPPET="$RECALLNEST_DIR/integrations/antigravity-cli/gemini-md-snippet.md"
RULES_HELPER="$RECALLNEST_DIR/integrations/shared/install-managed-block.sh"

if [[ ! -f "$MCP_ENTRY" ]]; then
  echo "ERROR: $MCP_ENTRY not found. Run this from the recallnest repo root." >&2
  exit 1
fi

if [[ ! -f "$RULES_HELPER" ]]; then
  echo "ERROR: $RULES_HELPER not found." >&2
  exit 1
fi

if ! command -v bun >/dev/null 2>&1; then
  echo "ERROR: bun is required to configure RecallNest MCP." >&2
  exit 1
fi

# 1. Configure RecallNest MCP server in ~/.gemini/config/mcp_config.json
mkdir -p "$AGY_CONFIG_DIR"
if [[ ! -f "$AGY_MCP_CONFIG" ]]; then
  echo '{}' > "$AGY_MCP_CONFIG"
  echo "Created $AGY_MCP_CONFIG"
fi

if bun -e '
  const fs = require("fs");
  const raw = fs.readFileSync(process.argv[1], "utf8").trim();
  const c = JSON.parse(raw || "{}");
  process.exit(c.mcpServers?.recallnest ? 0 : 1);
' "$AGY_MCP_CONFIG" 2>/dev/null; then
  echo "RecallNest MCP already configured in $AGY_MCP_CONFIG — skipping."
else
  bun -e '
    const fs = require("fs");
    const [configPath, mcpEntry] = process.argv.slice(1);
    const raw = fs.readFileSync(configPath, "utf8").trim();
    const c = JSON.parse(raw || "{}");
    if (!c.mcpServers || typeof c.mcpServers !== "object") c.mcpServers = {};
    c.mcpServers.recallnest = {
      command: "bun",
      args: ["run", mcpEntry],
      tools: {
        resume_context: { eager: true },
        search_memory: { eager: true },
        checkpoint_session: { eager: true }
      }
    };
    fs.writeFileSync(configPath, JSON.stringify(c, null, 2) + "\n");
  ' "$AGY_MCP_CONFIG" "$MCP_ENTRY"
  echo "Added RecallNest MCP to $AGY_MCP_CONFIG"
fi

# 2. Allow RecallNest MCP tools in ~/.gemini/antigravity-cli/settings.json
mkdir -p "$AGY_CLI_DIR"
if [[ ! -f "$AGY_SETTINGS" ]]; then
  echo '{}' > "$AGY_SETTINGS"
  chmod 600 "$AGY_SETTINGS"
  echo "Created $AGY_SETTINGS"
fi

if bun -e '
  const fs = require("fs");
  const raw = fs.readFileSync(process.argv[1], "utf8").trim();
  const c = JSON.parse(raw || "{}");
  const allow = Array.isArray(c.permissions?.allow) ? c.permissions.allow : [];
  process.exit(allow.includes("mcp(recallnest/*)") ? 0 : 1);
' "$AGY_SETTINGS" 2>/dev/null; then
  echo "RecallNest MCP permission already allowed in $AGY_SETTINGS — skipping."
else
  bun -e '
    const fs = require("fs");
    const settingsPath = process.argv[1];
    const raw = fs.readFileSync(settingsPath, "utf8").trim();
    const c = JSON.parse(raw || "{}");
    if (!c.permissions || typeof c.permissions !== "object") c.permissions = {};
    if (!Array.isArray(c.permissions.allow)) c.permissions.allow = [];
    if (!c.permissions.allow.includes("mcp(recallnest/*)")) {
      c.permissions.allow.push("mcp(recallnest/*)");
    }
    fs.writeFileSync(settingsPath, JSON.stringify(c, null, 2) + "\n");
  ' "$AGY_SETTINGS"
  echo "Added mcp(recallnest/*) allow rule to $AGY_SETTINGS"
fi

# 3. Install managed continuity rules in ~/.gemini/config/GEMINI.md
. "$RULES_HELPER"
install_managed_markdown_block "$RULES_SNIPPET" "$AGY_GEMINI_MD" "recallnest-continuity"
echo "Installed RecallNest continuity rules in $AGY_GEMINI_MD"

if [[ -f "$LEGACY_GEMINI_MD" ]] && grep -q '<!-- recallnest-continuity:start -->' "$LEGACY_GEMINI_MD"; then
  echo ""
  echo "NOTE: Found an older recallnest-continuity block in $LEGACY_GEMINI_MD."
  echo "Antigravity CLI loads both $LEGACY_GEMINI_MD and $AGY_GEMINI_MD."
  echo "Consider removing the old block from $LEGACY_GEMINI_MD to avoid duplicate rules."
fi

echo ""
echo "Setup complete. Restart Antigravity CLI (agy) or run /mcp to reload."
echo ""
echo "Verify MCP registration:"
echo "  agy mcp list"
echo ""
echo "Continuity baseline seed:"
echo "  (cd \"$RECALLNEST_DIR\" && bun run seed:continuity)"
echo ""
echo "Managed snippet source:"
echo "  $RULES_SNIPPET"
