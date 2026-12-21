# Google Antigravity pack: Google's agentic coding tools, kept together in this one file.
# To remove the whole pack, delete this file and its `imports` line in ./packages.nix.
# All of it is unfree (allowed in ../../modules/nix.nix); each signs in with a Google
# account on first start.
{
  inputs,
  pkgs,
  pkgs-unstable,
  ...
}:
let
  llm-agents = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};
in
{
  home.packages = [
    # Antigravity: the desktop app that runs and manages agents across projects
    # (`antigravity`). From llm-agents.nix like agent-browser: newer than nixpkgs, and
    # numtide's cache has it. Update with `just upp llm-agents`.
    llm-agents.antigravity-hub
    # Antigravity CLI: the agent in a terminal (`agy`). `agy acp` serves the same agent to
    # editors that speak ACP (Zed, JetBrains): add it as an agent server there.
    llm-agents.antigravity-cli

    # Also available, not enabled:
    # Gemini CLI (`gemini`): Google's open-source terminal agent, separate from Antigravity.
    # llm-agents.gemini-cli
    # Jules (`jules`): Google's asynchronous coding agent; works on GitHub repos in
    # Google's cloud, this is its terminal client.
    # llm-agents.jules
    # Standalone ACP server (`agy_acp_server`), the ACP Registry build. `agy acp` above
    # already does this.
    # pkgs.antigravity-acp
  ];
}
