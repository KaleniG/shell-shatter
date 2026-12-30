{ lib
, stdenv
, fetchurl
, makeWrapper
, makeDesktopItem
, copyDesktopItems
, qemu_kvm
, libarchive
, cpio
, coreutils
, e2fsprogs
, gnugrep
, libnotify
, util-linux
, zenity
  # Where the game and its progress are kept, e.g. "$HOME/Games/ShellShatter".
  # null: ~/.local/share/shell-shatter
, gameFolder ? null
}:

let
  # A free Android for PCs. Version 7.1, the newest one there is for 32-bit
  # processors: the game has no 64-bit code.
  android = fetchurl {
    url = "https://downloads.sourceforge.net/project/android-x86/Release%207.1/android-x86-7.1-r5-k419.iso";
    name = "android-x86-7.1-r5-k419.iso";
    hash = "sha256-zBGDpWYUa1c69LbMSmbIcOngrssYuqAYNFYBNFC2Htg=";
  };

  wrapperArgs = [
    "--set" "SHELLSHATTER_PACKAGED" "1"
    "--prefix" "PATH" ":" (lib.makeBinPath [ qemu_kvm coreutils e2fsprogs gnugrep libnotify util-linux zenity ])
  ] ++ lib.optionals (gameFolder != null) [
    # Double quotes, so that $HOME in it works.
    "--run" ''export SHELLSHATTER_DIR="''${SHELLSHATTER_DIR:-${gameFolder}}"''
  ];
in
stdenv.mkDerivation {
  pname = "shell-shatter";
  version = "1.0.0";

  src = lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.unions [ ./shell-shatter ./icon.png ./android ];
  };

  nativeBuildInputs = [ makeWrapper copyDesktopItems libarchive cpio ];
  hardeningDisable = [ "all" ]; # controls.c has no C library to go with it
  dontConfigure = true;

  desktopItems = [
    (makeDesktopItem {
      name = "shell-shatter";
      desktopName = "Shell Shatter";
      comment = "A puzzle with shells";
      exec = "shell-shatter choose";
      icon = "shell-shatter";
      categories = [ "Game" ];
      startupWMClass = "qemu";
      actions.full = { name = "Play in Full Screen"; exec = "shell-shatter play"; };
      actions.window = { name = "Play in a Small Window"; exec = "shell-shatter window"; };
    })
  ];

  buildPhase = ''
    runHook preBuild
    mkdir system
    bsdtar -xf ${android} -C system kernel initrd.img
    chmod u+w system/*
    mv system/initrd.img system/initrd-android.img
    CC=$CC TIME=1 bash android/build.sh system
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    install -Dm755 shell-shatter $out/bin/shell-shatter
    install -Dm644 icon.png $out/share/icons/hicolor/256x256/apps/shell-shatter.png
    system=$out/share/shell-shatter
    install -Dm644 -t $system system/kernel system/initrd.img
    install -Dm755 -t $system system/gamepad system/window.so
    ln -s ${android} $system/android.iso
    runHook postInstall
  '';

  postFixup = ''
    wrapProgram $out/bin/shell-shatter --set SHELLSHATTER_SYSTEM $out/share/shell-shatter ${lib.escapeShellArgs wrapperArgs}
  '';

  meta = {
    description = "Plays the Android game Shell Shatter on a PC, with keyboard, mouse or gamepad; the game itself is not included";
    homepage = "https://github.com/KaleniG/shell-shatter";
    license = lib.licenses.mit;
    mainProgram = "shell-shatter";
    platforms = [ "x86_64-linux" ];
  };
}
