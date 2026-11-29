{ pkgs, ... }:
let
  hypr-window-pop = pkgs.writeShellApplication {
    name = "hypr-window-pop";
    runtimeInputs = [ pkgs.hyprland ];
    text = ''
      # Float + pin so the window follows across workspaces (Omarchy pop).
      # Hyprland 0.57 Lua configs need Lua dispatchers, not legacy names.
      hyprctl dispatch "hl.dsp.window.float({ action = 'enable' })"
      hyprctl dispatch "hl.dsp.window.pin({ action = 'enable' })"
    '';
  };

  hypr-screenrecord = pkgs.writeShellApplication {
    name = "hypr-screenrecord";
    runtimeInputs = [
      pkgs.wl-screenrec
      pkgs.slurp
      pkgs.libnotify
      pkgs.coreutils
      pkgs.hyprland
      pkgs.jq
      pkgs.walker
    ];
    text = ''
      pidfile="''${XDG_RUNTIME_DIR:-/tmp}/wl-screenrec.pid"
      outdir="''${OMARCHY_SCREENRECORD_DIR:-$HOME/Videos}"
      mkdir -p "$outdir"

      running() {
        [[ -f "$pidfile" ]] && kill -0 "$(cat "$pidfile")" 2>/dev/null
      }

      stop() {
        if running; then
          kill -INT "$(cat "$pidfile")" || true
          rm -f "$pidfile"
          notify-send -a Recording "Screen recording stopped"
        else
          notify-send -a Recording "No recording in progress"
        fi
      }

      start() {
        local geom="$1" label="$2"
        [[ -n "$geom" ]] || return 0
        local outfile
        outfile="$outdir/screenrecording-$(date +%Y-%m-%d_%H-%M-%S).mp4"
        wl-screenrec -g "$geom" -f "$outfile" &
        echo $! >"$pidfile"
        notify-send -a Recording "Recording $label" "$outfile"
      }

      region() { start "$(slurp)" "region"; }

      monitor() { start "$(slurp -o)" "monitor"; }

      window() {
        local boxes
        boxes="$(hyprctl clients -j | jq -r '.[]
          | select(.mapped and (.workspace.name | startswith("special:") | not))
          | "\(.at[0]),\(.at[1]) \(.size[0])x\(.size[1])"')"
        if [[ -z "$boxes" ]]; then
          notify-send -a Recording "No windows to pick from"
          return 0
        fi
        start "$(printf '%s\n' "$boxes" | slurp -r)" "window"
      }

      if running; then
        case "''${1:-toggle}" in
          stop) stop ;;
          *) stop ;;
        esac
        exit 0
      fi

      case "''${1:-menu}" in
        region) region ;;
        monitor) monitor ;;
        window) window ;;
        stop) stop ;;
        toggle) region ;;
        menu)
          choice="$(printf 'Region\nMonitor\nWindow\n' | walker -d)" || exit 0
          case "$choice" in
            Region) region ;;
            Monitor) monitor ;;
            Window) window ;;
          esac
          ;;
        *)
          echo "usage: hypr-screenrecord menu|region|monitor|window|toggle|stop" >&2
          exit 2
          ;;
      esac
    '';
  };

  hypr-screenshot-full = pkgs.writeShellApplication {
    name = "hypr-screenshot-full";
    runtimeInputs = [
      pkgs.grim
      pkgs.satty
      pkgs.jq
      pkgs.hyprland
      pkgs.coreutils
      pkgs.wl-clipboard
    ];
    text = ''
      outdir="''${XDG_PICTURES_DIR:-$HOME/Pictures}/Screenshots"
      mkdir -p "$outdir"
      outfile="$outdir/screenshot-$(date +%Y-%m-%d_%H-%M-%S).png"
      # Capture focused monitor by output name so grim handles HiDPI scaling natively.
      # Satty auto-fits the image (config: no input-scale) and opens as a window at
      # most 80% of the screen, so the whole shot and the toolbars stay visible.
      mon="$(hyprctl monitors -j | jq -r '.[] | select(.focused) | .name')"
      grim -o "$mon" -t ppm - | satty --filename - --output-filename "$outfile" --copy-command wl-copy
    '';
  };

  hypr-screenshot-region = pkgs.writeShellApplication {
    name = "hypr-screenshot-region";
    runtimeInputs = [
      pkgs.grim
      pkgs.slurp
      pkgs.satty
      pkgs.coreutils
      pkgs.wl-clipboard
    ];
    text = ''
      outdir="''${XDG_PICTURES_DIR:-$HOME/Pictures}/Screenshots"
      mkdir -p "$outdir"
      outfile="$outdir/screenshot-$(date +%Y-%m-%d_%H-%M-%S).png"
      geom="$(slurp -d)" || exit 0
      grim -g "$geom" -t ppm - | satty --filename - --output-filename "$outfile" --copy-command wl-copy
    '';
  };

  walker-ensure = pkgs.writeShellApplication {
    name = "walker-ensure";
    runtimeInputs = [
      pkgs.procps
      pkgs.coreutils
    ];
    text = ''
      # Keep Walker's GApplication service alive for instant Super+Space launcher.
      if pgrep -x walker >/dev/null; then
        exit 0
      fi
      # walker may live under a wrapped path; prefer PATH resolution.
      if command -v walker >/dev/null; then
        nohup walker --gapplication-service >/dev/null 2>&1 &
        disown || true
      fi
    '';
  };

  hypr-ocr = pkgs.writeShellApplication {
    name = "hypr-ocr";
    runtimeInputs = [
      pkgs.grim
      pkgs.slurp
      pkgs.tesseract
      pkgs.wl-clipboard
      pkgs.libnotify
    ];
    text = ''
      geom="$(slurp)" || exit 0
      text="$(grim -g "$geom" - | tesseract stdin stdout 2>/dev/null | sed 's/[[:space:]]*$//')"
      if [[ -z "''${text//[[:space:]]/}" ]]; then
        notify-send -a OCR "No text found"
        exit 1
      fi
      printf '%s' "$text" | wl-copy
      notify-send -a OCR "Copied to clipboard" "$text"
    '';
  };

  hypr-keybinds-help = pkgs.writeShellApplication {
    name = "hypr-keybinds-help";
    runtimeInputs = [
      pkgs.ghostty
      pkgs.bat
    ];
    text = ''
      file="''${XDG_CONFIG_HOME:-$HOME/.config}/hypr/KEYBINDS.md"
      if [[ ! -f "$file" ]]; then
        file="$HOME/.config/hypr/KEYBINDS.md"
      fi
      exec ghostty --class=floating-tui -e bat --paging=always --style=plain "$file"
    '';
  };

  floating-tui = pkgs.writeShellApplication {
    name = "floating-tui";
    runtimeInputs = [ pkgs.ghostty ];
    text = ''
      if [[ $# -lt 1 ]]; then
        echo "usage: floating-tui <command> [args...]" >&2
        exit 1
      fi
      exec ghostty --class=floating-tui -e "$@"
    '';
  };

  nightlight-toggle = pkgs.writeShellApplication {
    name = "nightlight-toggle";
    runtimeInputs = [ pkgs.libnotify ];
    text = ''
      if systemctl --user is-active --quiet gammastep.service; then
        systemctl --user stop gammastep.service
        notify-send -a Nightlight "Nightlight off"
      else
        systemctl --user start gammastep.service
        notify-send -a Nightlight "Nightlight on"
      fi
    '';
  };

  # Regenerate a feature-grouped copy of the running Hyprland keybinds and open
  # it in DMS's keybind overlay. DMS auto-discovers ~/.config/dms/cheatsheets/*.json.
  hypr-keybinds-overlay = pkgs.writeShellApplication {
    name = "hypr-keybinds-overlay";
    runtimeInputs = [
      pkgs.jq
      pkgs.coreutils
      pkgs.hyprland
      pkgs.libnotify
    ];
    text = ''
      dir="''${XDG_CONFIG_HOME:-$HOME/.config}/dms/cheatsheets"
      mkdir -p "$dir"
      active="$(mktemp)"
      parsed="$(mktemp)"
      # Same filesystem as the target so the final mv is an atomic rename, and
      # the non-.json name keeps DMS from discovering a half-written file.
      out="$(mktemp "$dir/.hyprland-grouped.XXXXXX")"
      trap 'rm -f "$active" "$parsed" "$out"' EXIT

      # hyprctl prints its error on stdout, so a plain fallback would break jq.
      if ! hyprctl binds -j > "$active" 2>/dev/null; then
        notify-send -a "Keybind cheatsheet" "Hyprland is not reachable" || true
        exit 1
      fi

      dms keybinds show hyprland > "$parsed" 2>/dev/null || echo '{"binds":{}}' > "$parsed"

      if ! jq -n --slurpfile active "$active" --slurpfile parsed "$parsed" \
        -f ${./hypr-cheatsheet.jq} > "$out" || [[ ! -s "$out" ]]; then
        notify-send -a "Keybind cheatsheet" "Failed to build keybind list" || true
        exit 1
      fi
      mv "$out" "$dir/hyprland-grouped.json"

      dms ipc call keybinds toggle hyprland-grouped
    '';
  };
in
{
  home.packages = [
    hypr-window-pop
    hypr-screenrecord
    hypr-screenshot-full
    hypr-screenshot-region
    walker-ensure
    hypr-ocr
    hypr-keybinds-help
    hypr-keybinds-overlay
    floating-tui
    nightlight-toggle
    pkgs.hyprpicker
    pkgs.wl-screenrec
    pkgs.slurp
    pkgs.grim
    pkgs.satty
    pkgs.tesseract
    pkgs.wtype
    pkgs.jq
    pkgs.wl-clipboard
  ];

  services.gammastep = {
    enable = true;
    # Manual coords avoid requiring system geoclue; adjust if you travel.
    provider = "manual";
    latitude = 12.97;
    longitude = 77.59;
    temperature = {
      day = 6500;
      night = 3800;
    };
    tray = true;
  };

  xdg.configFile."satty/config.toml".text = ''
    [general]
    early-exit = true
    copy-command = "wl-copy"
    # Smart resize caps the window at 80% of the monitor, so Satty opens below
    # the DMS top bar instead of under it.
    resize = { mode = "smart" }
  '';
}
