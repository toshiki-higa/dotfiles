{ pkgs, username, ... }:

{
  nixpkgs = {
    hostPlatform = "aarch64-darwin";
    config.allowUnfree = true;
  };

  # Determinate manages the Nix daemon and nix.conf. Let nix-darwin manage
  # the rest of the system without replacing that installation.
  nix.enable = false;

  # Let Determinate Nix keep ownership of /etc/zshrc.
  programs.zsh.enable = false;

  # Allow sudo authentication with Touch ID.
  security.pam.services.sudo_local.touchIdAuth = true;

  # Pin and install Homebrew itself through the flake. autoMigrate adopts the
  # existing official /opt/homebrew installation on the first activation.
  nix-homebrew = {
    enable = true;
    user = username;
    autoMigrate = true;
    enableRosetta = false;
  };

  system = {
    primaryUser = username;
    stateVersion = 6;

    defaults = {
      NSGlobalDomain = {
        AppleShowAllExtensions = true;
        InitialKeyRepeat = 14;
        KeyRepeat = 1;
        ApplePressAndHoldEnabled = false;
        "com.apple.trackpad.scaling" = 3.0; # cursor speed by trackpad = max
      };

      finder = {
        AppleShowAllFiles = true;
        FXEnableExtensionChangeWarning = false;
        ShowPathbar = true;
        ShowStatusBar = true;
      };

      dock = {
        autohide = true;
        expose-group-apps = true;
        show-recents = false;
        mru-spaces = false;
        tilesize = 48;
      };

      trackpad.Clicking = true;

      menuExtraClock = {
        Show24Hour = true;
        ShowAMPM = false;
        ShowSeconds = false;
        ShowDayOfWeek = false;
        ShowDate = 1; # always show the date
      };

      CustomUserPreferences = {
        "com.apple.desktopservices" = {
          DSDontWriteNetworkStores = true;
          DSDontWriteUSBStores = true;
        };

        # Menu bar (18: show, 24: hide)
        "~${username}/Library/Preferences/ByHost/com.apple.controlcenter" = {
          WiFi = 24;
          Bluetooth = 24;
          Battery = 18;
          AirDrop = 24;
          FocusModes = 24;
          Display = 24;
          Sound = 24;
          NowPlaying = 24;
        };
        "com.apple.TextInputMenu".visible = true;
        "com.apple.Siri".StatusMenuVisible = false;
        "com.apple.Spotlight".MenuItemHidden = 1;

        "com.apple.symbolichotkeys".AppleSymbolicHotKeys = {
          "28".enabled = false; # Disable Command-Shift-3 (save screenshot to file)
          "29".enabled = false; # Disable Command-Control-Shift-3 (copy screenshot to clipboard)
          "30".enabled = false; # Disable Command-Shift-4 (save selected-area screenshot to file)
          "31".enabled = false; # Disable Command-Control-Shift-4 (copy selected-area screenshot to clipboard)
          "64".enabled = false; # Disable Command-Space (Spotlight search)
          "65".enabled = false; # Disable Option-Command-Space (Finder search window)
        };
      };
    };
  };

  system.activationScripts.postActivation.text = ''
    # Disable CursorUIViewService to prevent memory growth
    /bin/mkdir -p /Library/Preferences/FeatureFlags/Domain
    /usr/bin/defaults write \
      /Library/Preferences/FeatureFlags/Domain/UIKit.plist \
      redesigned_text_cursor -dict-add Enabled -bool NO

    # Reload symbolic hotkeys
    /usr/bin/sudo -u ${username} /usr/bin/defaults read \
      com.apple.symbolichotkeys.plist >/dev/null
    /usr/bin/sudo -u ${username} \
      /System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings -u

    # Enable the registered Bitwarden passkey extension for the logged-in user.
    if [ "$(/usr/bin/stat -f %Su /dev/console)" = "${username}" ]; then
      bitwarden_uid=$(/usr/bin/id -u "${username}")
      bitwarden_extension=com.bitwarden.desktop.autofill-extension

      bitwarden_pluginkit() {
        /bin/launchctl asuser "$bitwarden_uid" \
          /usr/bin/sudo -n -u "${username}" /usr/bin/pluginkit "$@"
      }

      if bitwarden_matches=$(bitwarden_pluginkit -m -i "$bitwarden_extension") &&
        /usr/bin/grep -Fq "$bitwarden_extension" <<< "$bitwarden_matches"; then
        bitwarden_pluginkit -e use -i "$bitwarden_extension" ||
          printf '%s\n' 'Could not enable the Bitwarden passkey extension' >&2
      fi
    fi
  '';

  users.users.${username}.home = "/Users/${username}";

  # macOS-only packages via nixpkgs
  environment.systemPackages = with pkgs; [
    mole-cleaner
  ];

  # Homebrew is intentionally limited to GUI applications and Mac App Store
  # apps. CLI packages belong to Home Manager, and runtimes/tools to mise.
  homebrew = {
    enable = true;

    onActivation = {
      autoUpdate = false;
      upgrade = true;
      cleanup = "none";
    };

    # Required for homebrew.masApps (brew bundle does not install mas itself).
    # Custom-tap CLIs that are not practical to manage via nixpkgs.
    # Homebrew 6 requires non-official taps/formulae to be explicitly trusted.
    taps = [
      {
        name = "yetanotherbrowser/tap";
        trusted = true;
      }
      {
        name = "rjyo/moshi";
        trusted = true;
      }
      {
        name = "nikitabobko/tap";
        trusted = true;
      }
      {
        name = "felixkratz/formulae";
        trusted = true;
      }
      {
        name = "abue-ammar/tinycast";
        trusted = true;
      }
    ];
    brews = [
      "mas"
      "moshi-hook"
      "borders"
    ];

    casks = [
      # General utilities
      "yab"
      "readdle-spark"
      "tinycast"
      "shottr"
      "thaw"
      "notchnook"
      "aerospace"

      # Input utilities
      "karabiner-elements"
      "azookey"
      "superwhisper"

      # Developer tools
      "zed"
      "ghostty"
      "rex-app"
      "orbstack"
      "tailscale-app"
      "macfuse"

      # AI
      "openusage"
      "vibeproxy"

      # iOS
      # Related: https://github.com/mrdrvt99/Altstore-Repository
      "altserver"

      # Android
      "soduto"

      # Work
      "slack"
      "meetingbar"

      # Other Tools
      "raspberry-pi-imager"
    ];

    masApps = {
      Bitwarden = 1352778147;
      "Microsoft Word" = 462054704;
      "Microsoft Excel" = 462058435;
      "Microsoft PowerPoint" = 462062816;
    };
  };

  # Clean old profiles and unreachable store paths every Sunday at 03:15.
  # Run as a root daemon so nix-darwin system generations are included.
  launchd.daemons.nh-clean.serviceConfig = {
    ProgramArguments = [
      "${pkgs.nh}/bin/nh"
      "clean"
      "all"
      "--keep-since"
      "30d"
      "--keep-one"
    ];
    StartCalendarInterval = [
      {
        Weekday = 7;
        Hour = 3;
        Minute = 15;
      }
    ];
    StandardOutPath = "/var/log/nh-clean.log";
    StandardErrorPath = "/var/log/nh-clean.error.log";
  };

  programs.secure-enclave-key = {
    enable = true;

    identities.git-signing = {
      keyFile = "~/.ssh/id_git_sign";
      label = "git-signing-nix-secure-enclave-key";
      protection = "none";
      autoEnsure = true;
      github = {
        autoAdd = true;
        type = "signing";
      };
    };

    signingIdentity = "git-signing";
    signByDefault = true;
  };

}
