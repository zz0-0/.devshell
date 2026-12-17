{ pkgs, ... }:

{
  extraPackages ? [ ],
  jdk ? pkgs.jdk25,
}:

let
  common = import ./common.nix { inherit pkgs; };

  javaMajor = pkgs.lib.versions.major jdk.version;

  vscodeSettings = {
    "java.jdt.ls.java.home" = "${jdk.home}";
    "java.configuration.runtimes" = [
      {
        "name" = "JavaSE-${javaMajor}";
        "path" = "${jdk.home}";
        "default" = true;
      }
    ];
    "java.format.enabled" = true;
    "editor.formatOnSave" = true;
  };

  zedSettings = {
    "languages" = {
      "Java" = {
        "format_on_save" = "on";
        "language_servers" = [ "jdtls" ];
      };
    };
    "lsp" = {
      "jdtls" = {
        "binary" = {
          "path" = "__PROJECT_DIR__/.zed/lsp/jdtls";
        };
        "settings" = {
          "java" = {
            "home" = "${jdk.home}";
          };
        };
        "initialization_options" = {
          "settings" = {
            "java" = {
              "home" = "${jdk.home}";
              "configuration" = {
                "runtimes" = [
                  {
                    "name" = "JavaSE-${javaMajor}";
                    "path" = "${jdk.home}";
                    "default" = true;
                  }
                ];
              };
            };
          };
        };
      };
    };
  };
in
common.mkShell {
  editor = {
    inherit vscodeSettings zedSettings;
    servers = {
      jdtls = "jdtls -data \"$PROJECT_DIR/.zed/jdtls-workspace\"";
    };
  };

  buildInputs = [
    jdk
    pkgs.jdt-language-server
    pkgs.maven
    pkgs.gradle
  ]
  ++ extraPackages;

  shellHook = ''
    export JAVA_HOME="${jdk.home}"
  '';
}
