{ config, pkgs, flake, ... }:
let
  rtk-hook = pkgs.callPackage ./rtk-hook.nix { };

  # llm-proxy security guardrail rejects the whole request with 403
  # ("Malicious MCP detected. Invalid tools: ...") if any of these servers'
  # tools are present; a server-level deny strips them from the request.
  # time/whiteboard are flagged for their OAuth `authenticate` stub tools.
  mcpDeny = map (s: "mcp__plugin_hm_${s}") [
    "context7"
    "playwright"
    "time"
    "whiteboard"
  ];

  # Claude Code has no pi-style per-provider api override: it always speaks the
  # Anthropic Messages protocol to ANTHROPIC_BASE_URL. No obstacle for GLM
  # though — the SA endpoint serves /v1/messages natively (pi only uses its
  # OpenAI side); verified for Bearer auth, SSE thinking deltas and tool_use.
  mkPclaude =
    { name, model, smallModel, label, baseUrl, authToken, contextWindow ? null }:
    let
      settings = pkgs.writeText "${name}-settings.json" (builtins.toJSON {
        inherit model;
        permissions.deny = mcpDeny;
        # claude.ai connectors can't load with a custom auth token anyway;
        # opting out explicitly silences the "connectors are disabled" warning.
        disableClaudeAiConnectors = true;
      });
      # An id Claude Code doesn't resolve makes it assume a 200k window and
      # compact far below the model's real one; declaring the window (pi's
      # catalog value) fixes both. For unrecognized ids the variable applies on
      # its own (needs Claude Code >= 2.1.193; installed 2.1.312).
      ctxWindowLine = pkgs.lib.optionalString (contextWindow != null)
        "export CLAUDE_CODE_MAX_CONTEXT_TOKENS=${toString contextWindow}";
    in
    pkgs.writeShellApplication {
      inherit name;
      text = ''
        ${ctxWindowLine}
        ANTHROPIC_BASE_URL=$(cat ${baseUrl}) \
        ANTHROPIC_AUTH_TOKEN=$(cat ${authToken}) \
        ANTHROPIC_CUSTOM_MODEL_OPTION=${model} \
        ANTHROPIC_CUSTOM_MODEL_OPTION_NAME="${label}" \
        ANTHROPIC_DEFAULT_HAIKU_MODEL=${smallModel} \
        exec claude --settings ${settings} "$@"
      '';
    };
in
{
  sops.secrets."pclaude/anthropic-auth-token" = { };
  sops.secrets."pclaude/anthropic-base-url" = { };
  sops.secrets."llm-proxy/sa-auth-token" = { };
  sops.secrets."llm-proxy/base-url" = { };

  home.packages = [
    # opus-5-5 is also available on the proxy, but needs Claude Code >= 2.1.280.
    (mkPclaude {
      name = "pclaude";
      model = "anthropic/claude-opus-5";
      smallModel = "anthropic/claude-haiku-4-5-20251001";
      label = "Claude Opus 5 (llm-proxy)";
      baseUrl = config.sops.secrets."pclaude/anthropic-base-url".path;
      authToken = config.sops.secrets."pclaude/anthropic-auth-token".path;
    })
    (mkPclaude {
      name = "pclaude-sa";
      model = "selectel/z-ai/glm-5.3";
      # GLM fills the haiku slot too: the SA token's quota covers only this one
      # id — glm-5.3-flash, gpt-4.1-mini etc. answer 404 "quota not found". A
      # cheap tgpt/* haiku is out as well: 400 "unsupported endpoint" on
      # /v1/messages on either proxy (tgpt's serving stack has no anthropic
      # route) and 404 "quota not found" on /v1/chat/completions.
      smallModel = "selectel/z-ai/glm-5.3";
      contextWindow = 1310720;
      label = "GLM-5.3 (llm-proxy SA)";
      baseUrl = config.sops.secrets."llm-proxy/base-url".path;
      authToken = config.sops.secrets."llm-proxy/sa-auth-token".path;
    })
  ];

  programs.claude-code = {
    enable = true;
    enableMcpIntegration = true;
    skills = config.me.ai.skills;
    commands = config.me.ai.commands;

    plugins = {
      rust-analyzer-lsp = "${flake.inputs.claude-plugins-official}/plugins/rust-analyzer-lsp";
    };

    settings = {
      model = "opus";
      preferredNotifChannel = "notifications_disabled";
      remoteControlAtStartup = false;
      agentPushNotifEnabled = false;
      attribution = {
        commit = "";
        sessionUrl = false;
      };
      hooks = {
        PreToolUse = [
          {
            matcher = "Bash";
            hooks = [{
              type = "command";
              command = "${rtk-hook}/bin/rtk-rewrite-hook";
            }];
          }
        ];
      };
    };
  };
}
