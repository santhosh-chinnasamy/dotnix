{ pkgs, inputs, ... }:
{
  imports = [
    inputs.mac-app-util.darwinModules.default
    inputs.home-manager.darwinModules.home-manager
  ];

  # Define the primary macOS user for Homebrew and system activation
  system.primaryUser = "santhoshc";

  # Enable Nix daemon & experimental features
  nix.enable = true;
  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];

  # System platform and unfree packages configuration
  nixpkgs.hostPlatform = "aarch64-darwin";
  nixpkgs.config.allowUnfree = true;

  launchd.daemons.limit-maxfiles = {
    serviceConfig = {
      Label = "limit.maxfiles";
      ProgramArguments = [
        "/bin/launchctl"
        "limit"
        "maxfiles"
        "65536"
        "524288"
      ];
      RunAtLoad = true;
    };
  };

  # Enable system Zsh shell
  programs.zsh.enable = true;
  # Launch T3 Code (Beta) with the gateway credentials from ~/.envrc. `open`
  # does not forward shell variables, and a running instance keeps the
  # environment it started with, so quit it first and pass them with --env.
  environment.systemPackages = [
    (pkgs.writeShellScriptBin "t3-code" ''
      source ~/.envrc

      app='T3 Code \(Beta\)\.app/Contents/MacOS/'
      if pgrep -f "$app" >/dev/null; then
        osascript -e 'quit app "T3 Code (Beta)"'
        while pgrep -f "$app" >/dev/null; do sleep 0.5; done
      fi

      exec open -n -a 'T3 Code (Beta)' \
        --env "ANTHROPIC_BASE_URL=$ANTHROPIC_BASE_URL" \
        --env "ANTHROPIC_AUTH_TOKEN=$ANTHROPIC_AUTH_TOKEN" \
        --env "CLAUDE_CODE_ENABLE_GATEWAY_MODEL_DISCOVERY=$CLAUDE_CODE_ENABLE_GATEWAY_MODEL_DISCOVERY"
    '')
  ];

  # Declarative Homebrew management for macOS GUI Applications
  homebrew = {
    enable = true;
    enableZshIntegration = true;
    onActivation = {
      autoUpdate = true;
      upgrade = true;
      cleanup = "none";
    };

    taps = [
      {
        name = "TabularisDB/tabularis";
        trusted = true;
      }
      {
        name = "santhosh-chinnasamy/tap";
        trusted = true;
      }
      {
        name = "anomalyco/tap";
        trusted = true;
      }
      {
        name = "netbirdio/tap";
        trusted = true;
      }
    ];

    casks = [
      "zoom"
      "slack"
      "visual-studio-code"
      "ghostty"
      "tabularis"
      "dbeaver-community"
      "microsoft-teams"
      "cursor"
      "maccy"
      "bruno"
      "t3-code"
      "cursor-cli"
      "claude-code"
      "hex"
      "netbird-ui"
    ];

    brews = [
      "terminal-notifier"
      "cliq"
      "netbird"
    ];
  };

  # Define system user matching `whoami`
  users.users.santhoshc = {
    name = "santhoshc";
    home = "/Users/santhoshc";
  };

  # Home Manager integration
  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    backupFileExtension = "backup";
    extraSpecialArgs = { inherit inputs; };
    users.santhoshc = import ../../users/santhosh/work-mac-home.nix;
  };

  fonts.packages = with pkgs; [
    nerd-fonts.jetbrains-mono
  ];

  # Enable Touch ID authentication for sudo
  security.pam.services.sudo_local.touchIdAuth = true;

  system.stateVersion = 6;
}
