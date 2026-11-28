{pkgs, ...}: {
  core = with pkgs; [
    ansible

    smartmontools
    # nixos stuff
    home-manager
    asusctl
    stress-ng

    # cli utils
    dbeaver-bin
    devenv
    lf
    lsof
    wget
    htop
    btop
    libcap
    google-cloud-sdk
    google-cloud-sdk-gce
    gnumake
    gdb
    git
    git-lfs
    jq
    bind.dnsutils
    perf
    iptables
    man-pages
    man-pages-posix
    skopeo
    tree
    trippy
    tmux
    unzip
    neovim
    nixpkgs-fmt
    nixd
    ngrok

    # os utils
    pavucontrol
    pass
    libnotify
    grim
    slurp
    cudatoolkit
    sysstat

    wgnord
    wdisplays
    xdg-utils
    dconf-editor
    playerctl
    libappindicator
    glib
    wl-clipboard
    nvtopPackages.full

    obsidian
    bun
    ripgrep
    neovide
    element-desktop
    gtk4
    gsettings-desktop-schemas
    ironbar
    awww
    spotify
    slack
    discord
    telegram-desktop
    zoom-us
    vscode
    python3Packages.west

    # languages
    cargo
    rustc
    rustup
    pnpm
    uv

    brave
    nil
    alejandra
    ruff

    # cli junk
    awscli2
    postman
    kubectl
    kubernetes-helm
    fluxcd
    killall

    clang
    gcc
    go
  ];
}
