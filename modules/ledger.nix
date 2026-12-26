{
  flake.modules.homeManager.ledger =
    { pkgs, ... }:
    {
      home.packages = with pkgs; [
        fzf
        hledger
        hledger-ui
        poppler-utils
      ];
    };
}
