# Edit this configuration file to define what should be installed on
# your system.  Help is available in the configuration.nix(5) man page
# and in the NixOS manual (accessible by running ‘nixos-help’).

{ config, pkgs, ... }:

{
  imports = [
    # Include the results of the hardware scan.
    ./hardware-configuration.nix
    ./hardware-embedded.nix
    ./virtualisation.nix
  ];

  # Bootloader.
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  # Keep kernel console noise off the TTY greeter (tuigreet): only critical
  # messages reach the screen; everything still lands in the journal.
  boot.consoleLogLevel = 2;

  # Use latest kernel.
  boot.kernelPackages = pkgs.linuxPackages_latest;

  boot.initrd.luks.devices."luks-74d8a3cb-1d4b-4c8a-a2f3-08887c0c5aa3".device =
    "/dev/disk/by-uuid/74d8a3cb-1d4b-4c8a-a2f3-08887c0c5aa3";
  networking.hostName = "thinkpad"; # Define your hostname.
  # networking.wireless.enable = true;  # Enables wireless support via wpa_supplicant.

  # Configure network proxy if necessary
  # networking.proxy.default = "http://user:password@proxy:port/";
  # networking.proxy.noProxy = "127.0.0.1,localhost,internal.domain";

  # Enable networking
  networking.networkmanager.enable = true;

  # Set your time zone.
  time.timeZone = "Asia/Kolkata";

  # Select internationalisation properties.
  # glibc has no en_IN.UTF-8 (only en_IN/ISO-8859-1), so the default must be
  # a UTF-8 locale for btop/ghostty. Regional formats stay en_IN.
  i18n.defaultLocale = "en_US.UTF-8";

  i18n.extraLocaleSettings = {
    LC_ADDRESS = "en_IN";
    LC_IDENTIFICATION = "en_IN";
    LC_MEASUREMENT = "en_IN";
    LC_MONETARY = "en_IN";
    LC_NAME = "en_IN";
    LC_NUMERIC = "en_IN";
    LC_PAPER = "en_IN";
    LC_TELEPHONE = "en_IN";
    LC_TIME = "en_IN";
  };

  # Enable the X11 windowing system.
  services.xserver.enable = true;

  # Login screen: "gdm" (password at boot; fingerprint at lock/unlock) or
  # "greetd" (greetd + tuigreet; fingerprint or password at boot).
  # Implemented in hosts/thinkpad/display-manager.nix.
  custom.displayManager.session = "greetd";

  # GNOME desktop packages and desktop session (independent of the login screen).
  services.desktopManager.gnome.enable = true;

  services.gnome = {
    gnome-keyring.enable = true;
  };
  programs.seahorse.enable = true;

  # Configure keymap in X11
  services.xserver.xkb = {
    layout = "us";
    variant = "";
  };

  # Enable CUPS to print documents.
  services.printing.enable = true;

  # Enable sound with pipewire.
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };

  # Enable zsh system-wide so it can be used as a login shell.
  programs.zsh.enable = true;

  # Define a user account. Don't forget to set a password with ‘passwd’.
  users.users.santhosh = {
    isNormalUser = true;
    description = "Santhosh";
    shell = pkgs.zsh;
    extraGroups = [
      "networkmanager"
      "wheel"
      "video"
      "input" # Voxtype evdev hotkeys (optional; compositor binds work without it)
    ];
    packages = with pkgs; [ ];
  };

  users.users.lisasri = {
    isNormalUser = true;
    description = "Lisasri";
    extraGroups = [
      "networkmanager"
      "video"
    ];
  };

  # Install firefox.
  programs.firefox.enable = true;

  # Allow unfree packages
  nixpkgs.config.allowUnfree = true;

  programs = {
    _1password.enable = true;
    _1password-gui = {
      enable = true;
      # Required for system authentication (fingerprint/password) to work
      polkitPolicyOwners = [ "santhosh" ];
    };
    nix-ld.enable = true;
  };

  # Enable flakes and nix command line
  nix.settings = {
    experimental-features = [
      "nix-command"
      "flakes"
    ];
    auto-optimise-store = true;
  };
  /*
    nix.gc = {
      automatic = true;
      dates = "weekly";
      randomizedDelaySec = "45min";
      options = "--delete-older-than 30d";
    };
  */

  # List packages installed in system profile. To search, run:
  # $ nix search wget
  # Some programs need SUID wrappers, can be configured further or are
  # started in user sessions.
  # programs.mtr.enable = true;
  # programs.gnupg.agent = {
  #   enable = true;
  #   enableSSHSupport = true;
  # };

  # List services that you want to enable:
  services.fprintd.enable = true;
  services.fprintd.tod = {
    enable = true;
    driver = pkgs.libfprint-2-tod1-goodix;
  };
  security = {
    polkit.enable = true;
    polkit.extraConfig = ''
      polkit.addRule(function(action, subject) {
        if (action.id == "net.reactivated.fprint.device.enroll" ||
            action.id == "net.reactivated.fprint.device.verify") {
          return polkit.Result.YES;
        }
      });
    '';
    pam.services.polkit-1.fprintAuth = true;

    pam.services.hyprlock = {
      enable = true;
      #fprintAuth = true;
      text = ''
        auth       sufficient ${pkgs.fprintd}/lib/security/pam_fprintd.so timeout=10
        auth       required   pam_unix.so try_first_pass nullok

        account    required   pam_unix.so
        password   required   pam_unix.so
        session    required   pam_unix.so
      '';
    };

    pam.services.gdm.enableGnomeKeyring = true;

    pam.services.gdm-password.enableGnomeKeyring = true;
  };

  environment.sessionVariables = {
    SSH_AUTH_SOCK = "$XDG_RUNTIME_DIR/keyring/ssh";
    XDG_DATA_DIRS = [
      "$XDG_DATA_DIRS"
      "/var/lib/flatpak/exports/share"
    ];
  };
  # Enable the OpenSSH daemon.
  # services.openssh.enable = true;

  # Remote access over the tailnet only (no public SSH).
  services.tailscale = {
    enable = true;
    openFirewall = true;
  };

  # Lid policy: stay awake (and reachable) with the lid closed on AC power,
  # suspend on battery to save power/heat.
  services.logind.settings.Login = {
    HandleLidSwitch = "suspend";
    HandleLidSwitchExternalPower = "ignore";
  };

  # Enable Flatpak
  services.flatpak = {
    enable = true;
  };

  xdg.portal = {
    extraPortals = [ pkgs.xdg-desktop-portal-gtk ];
    config.common = {
      default = "gtk";
      # Screen capture belongs to the compositor portal: the gtk backend does
      # not implement ScreenCast (it aborts on the request) and that also
      # breaks Annotate, browser screen sharing and portal recorders.
      "org.freedesktop.impl.portal.ScreenCast" = "hyprland";
      "org.freedesktop.impl.portal.Screenshot" = "hyprland";
    };
  };

  # Open ports in the firewall.
  # networking.firewall.allowedTCPPorts = [ ... ];
  # networking.firewall.allowedUDPPorts = [ ... ];
  # Or disable the firewall altogether.
  # networking.firewall.enable = false;

  # VM Variant settings for safe testing with nixos-rebuild build-vm
  /*
    virtualisation.vmVariant = {
      virtualisation = {
        memorySize = 4096;
        cores = 4;
        graphics = true;
        qemu.options = [
          "-vga" "virtio"
        ];
      };
      services.displayManager.defaultSession = "hyprland";
      services.displayManager.autoLogin = {
        enable = true;
        user = "santhosh";
      };
      users.users.santhosh.password = "password";
      users.users.root.password = "password";
    };
  */

  # This value determines the NixOS release from which the default
  # settings for stateful data, like file locations and database versions
  # on your system were taken. It‘s perfectly fine and recommended to leave
  # this value at the release version of the first install of this system.
  # Before changing this value read the documentation for this option
  # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
  system.stateVersion = "25.11"; # Did you read the comment?

}
