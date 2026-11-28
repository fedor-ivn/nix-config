{ ... }:
{
  programs.mcp = {
    enable = true;
  };

  # https://github.com/natsukium/mcp-servers-nix
  mcp-servers.programs = {
    playwright.enable = true;
  };
}
