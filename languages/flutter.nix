{ pkgs, ... }:

{
  extraPackages ? [ ],
  withEmulator ? false,
  # Android 组件由项目声明：不同插件会要求不同的 platform / NDK / CMake。
  # 默认值是一组已知可用的，项目可以只保留自己需要的。
  androidPlatforms ? [
    "36"
    "35"
    "28"
  ],
  androidBuildTools ? [
    "36.0.0"
    "35.0.0"
    "28.0.3"
  ],
  androidNdk ? [ "28.2.13676358" ],
  androidCmake ? [ "3.22.1" ],
}:

let
  inherit (pkgs) lib;

  common = import ./common.nix { inherit pkgs; };

  androidComposition = pkgs.androidenv.composeAndroidPackages {
    buildToolsVersions = androidBuildTools;
    platformVersions = androidPlatforms;
    # nix 的 SDK 是只读的，缺组件时 sdkmanager 装不进去，会在构建期报错。
    includeCmake = androidCmake != [ ];
    cmakeVersions = androidCmake;
    includeNDK = androidNdk != [ ];
    ndkVersions = androidNdk;
    abiVersions = [
      "armeabi-v7a"
      "arm64-v8a"
    ]
    ++ lib.optional withEmulator "x86_64";

    includeEmulator = withEmulator;
    includeSystemImages = withEmulator;
  };

  androidSdk = androidComposition.androidsdk;

  # Key the patched-SDK cache by the store hash so it is rebuilt automatically
  # when nixpkgs updates.
  flutterStoreHash = builtins.substring 11 32 "${pkgs.flutter}";
  patchedSdk = "/tmp/flutter-sdk-${flutterStoreHash}-v4";

  vscodeSettings = {
    "dart.flutterSdkPath" = ".flutter-sdk";
    "dart.sdkPath" = ".flutter-sdk/bin/cache/dart-sdk";
    "flutter.sdkPath" = ".flutter-sdk";
  };

  zedSettings = {
    "languages" = {
      "Dart" = {
        "format_on_save" = "on";
        "language_servers" = [ "dart" ];
      };
    };
    "lsp" = {
      "dart" = {
        "binary" = {
          "path" = "__PROJECT_DIR__/.zed/lsp/dart";
        };
        "initialization_options" = {
          "onlyAnalyzeProjectsWithOpenFiles" = false;
          "suggestFromUnimportedLibraries" = true;
        };
      };
    };
  };

in
common.mkShell {
  editor = {
    inherit vscodeSettings zedSettings;
    servers = {
      dart = "dart language-server";
    };
  };

  ANDROID_SDK_ROOT = "${androidSdk}/libexec/android-sdk";

  buildInputs =
    with pkgs;
    [
      flutter
      androidSdk
      jdk17
      gradle
      cmake
      ninja
      pkg-config
      sysprof
      libsysprof-capture
      clang
      chromium
      gtk3
      glib
      mesa-demos
      libx11
      libxcursor
      libxrandr
      libxi
      libxkbcommon
      libGL
      libglvnd
      wayland
      curl
      unzip
      zip
      which
    ]
    ++ extraPackages;

  shellHook = ''
    ln -sfn "${pkgs.flutter}" .flutter-sdk

    # NixOS: flutter_tester in the nix store lacks +x permission.
    # Create a writable SDK mirror with executable engine in /tmp (keyed by store hash).
    PATCHED_SDK="${patchedSdk}"
    if [ ! -d "$PATCHED_SDK" ]; then
      FLUTTER_ORIG="${pkgs.flutter}"
      mkdir -p "$PATCHED_SDK"
      for d in "$FLUTTER_ORIG"/*; do
        name=$(basename "$d")
        if [ "$name" != "bin" ] && [ "$name" != "packages" ]; then
          ln -sfn "$d" "$PATCHED_SDK/$name"
        fi
      done
      mkdir "$PATCHED_SDK/bin"
      for f in "$FLUTTER_ORIG/bin"/*; do
        name=$(basename "$f")
        [ "$name" != "cache" ] && ln -sfn "$f" "$PATCHED_SDK/bin/$name"
      done
      mkdir "$PATCHED_SDK/bin/cache"
      for f in "$FLUTTER_ORIG/bin/cache"/*; do
        name=$(basename "$f")
        [ "$name" != "artifacts" ] && ln -sfn "$f" "$PATCHED_SDK/bin/cache/$name"
      done

      # Mirror every artifact directory, not just engine: Flutter also needs
      # gradle_wrapper, material_fonts, ios-deploy, etc.
      mkdir -p "$PATCHED_SDK/bin/cache/artifacts"
      for f in "$FLUTTER_ORIG/bin/cache/artifacts"/*; do
        name=$(basename "$f")
        if [ "$name" != "engine" ]; then
          ln -sfn "$f" "$PATCHED_SDK/bin/cache/artifacts/$name"
          continue
        fi

        mkdir -p "$PATCHED_SDK/bin/cache/artifacts/engine"
        for e in "$f"/*; do
          ename=$(basename "$e")
          if [ "$ename" != "linux-x64" ]; then
            ln -sfn "$e" "$PATCHED_SDK/bin/cache/artifacts/engine/$ename"
            continue
          fi

          # flutter_tester needs a real writable copy with +x. Everything
          # else (including the flutter_linux headers and shader_lib
          # directories) can stay symlinked into the read-only store.
          mkdir -p "$PATCHED_SDK/bin/cache/artifacts/engine/linux-x64"
          for l in "$e"/*; do
            lname=$(basename "$l")
            if [ "$lname" = "flutter_tester" ]; then
              cp "$l" "$PATCHED_SDK/bin/cache/artifacts/engine/linux-x64/$lname"
              chmod +x "$PATCHED_SDK/bin/cache/artifacts/engine/linux-x64/$lname"
            else
              ln -sfn "$l" "$PATCHED_SDK/bin/cache/artifacts/engine/linux-x64/$lname"
            fi
          done
        done
      done
      # Gradle's includeBuild needs a writable plugin directory. Mirror the
      # packages tree, but copy flutter_tools/gradle instead of symlinking it
      # to the read-only store.
      mkdir -p "$PATCHED_SDK/packages"
      for p in "$FLUTTER_ORIG/packages"/*; do
        name=$(basename "$p")
        if [ "$name" = "flutter_tools" ]; then
          mkdir -p "$PATCHED_SDK/packages/flutter_tools"
          for f in "$p"/*; do
            fname=$(basename "$f")
            if [ "$fname" = "gradle" ]; then
              cp -r "$f" "$PATCHED_SDK/packages/flutter_tools/gradle"
              chmod -R u+w "$PATCHED_SDK/packages/flutter_tools/gradle"
            else
              ln -sfn "$f" "$PATCHED_SDK/packages/flutter_tools/$fname"
            fi
          done
        else
          if [ "$name" = "integration_test" ]; then
            # Gradle 9 把它当成一个项目目录，只读的符号链接会被判成不可用。
            cp -r "$p" "$PATCHED_SDK/packages/$name"
            chmod -R u+w "$PATCHED_SDK/packages/$name"
          else
            ln -sfn "$p" "$PATCHED_SDK/packages/$name"
          fi
        fi
      done

      echo "✅ Flutter engine patched for NixOS (cached at $PATCHED_SDK)"
    fi
    export FLUTTER_ROOT="$PATCHED_SDK"

    # Set pkg-config paths for Linux desktop development
    export PKG_CONFIG_PATH="${pkgs.libsysprof-capture}/lib/pkgconfig:${pkgs.sysprof}/lib/pkgconfig:${pkgs.glib.dev}/lib/pkgconfig:${pkgs.gtk3}/lib/pkgconfig:${pkgs.libx11}/lib/pkgconfig"

    export PATH="$ANDROID_SDK_ROOT/cmdline-tools/latest/bin:$PATH"
    export CHROME_EXECUTABLE=${pkgs.chromium}/bin/chromium
  '';
}
