{ config, pkgs, lib, ... }:
let
  quickshell = pkgs.symlinkJoin {
    name = "quickshell";
    paths = [ pkgs.quickshell ];
    nativeBuildInputs = [ pkgs.makeWrapper pkgs.libtool pkgs.libusb1 ];
    postBuild = ''
      for bin in quickshell qs; do
        if [ -e $out/bin/$bin ]; then
          wrapProgram $out/bin/$bin \
            --prefix QML_IMPORT_PATH : "${pkgs.kdePackages.qt5compat}/lib/qt-6/qml"
        fi
      done
    '';
  };
in
{
  home.stateVersion = lib.mkForce "26.05";

  home.packages = with pkgs; [
      # Shell and theming
      quickshell
      matugen
      awww
      imagemagick
      kdePackages.qt5compat
      kdePackages.qt6ct
      kdePackages.breeze
      kdePackages.breeze-icons
      adw-gtk3
      dconf

      pipx

      # fish: the same prompt and plugins as on CachyOS
      fishPlugins.pure       # the ❯ prompt with git status and command time
      fishPlugins.autopair   # closes brackets and quotes
      fishPlugins.done       # notification when a long command finishes
      # Tools CachyOS's aliases and functions use
      eza
      zoxide
      fzf

      # setwall on the PATH; runs the script straight from the repo
      (writeShellScriptBin "setwall" ''
        exec ${config.home.homeDirectory}/dotfiles/config/hypr/scripts/setwall "$@"
      '')

      # Hypr ecosystem
      hypridle
      hyprlock
      hyprsunset

      # Used by shell features
      wl-clipboard
      cliphist
      libnotify
      pavucontrol
      networkmanagerapplet
      playerctl
      xhost

      # My default apps (variables.lua)
      alacritty
      neovim
      kdePackages.dolphin
      firefox-devedition
      gnome-calculator
      btop
      fastfetch
      slurp
      satty
      grim

      # Fonts
      material-symbols
      inter
      nerd-fonts.jetbrains-mono
      jetbrains-mono
      noto-fonts-cjk-sans # the seal and kanji workspaces
      noto-fonts # Noto Serif Display for the dashboard clock

      # LazyVim Dependencies
      gcc
      tree-sitter
      gnumake
      unzip
      curl
      ripgrep
      fd
      lazygit
      nodejs
      cargo

      # Language toolchains
      cmake
      jdk

      # Laptop specific
      brightnessctl

      # Other...
      solaar

      # Hacking/firmware tools 
      ghidra
      binwalk
      p7zip
      squashfsTools
      sasquatch
      jefferson
      ubi_reader
      unblob
      ffuf
      seclists
      wireshark
      atool
      wget
      openssl
      urh
  ];

  fonts.fontconfig.enable = true;

  home.sessionVariables = {
     QML_IMPORT_PATH = "${pkgs.kdePackages.qt5compat}/lib/qt-6/qml";
  };

  home.sessionPath = [
    "~/.local/share/nvim/mason/staging/nil/bin"
  ];

  home.pointerCursor = {
    enable = true;
    name = "Bibata-Modern-Classic";
    size = 24; # Change size if needed (e.g., 16, 24, 32)
    package = pkgs.bibata-cursors;
    gtk.enable = true;
  };

  home.sessionVariables = {
    XCURSOR_THEME = "Bibata-Modern-Classic";
    XCURSOR_SIZE = "24";
    HYPRCURSOR_THEME = "Bibata-Modern-Classic";
    HYPRCURSOR_SIZE = "24";
  };

  programs.home-manager.enable = true;
}
