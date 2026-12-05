{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.nimbo;

  cargoMeta = builtins.fromTOML (builtins.readFile ../Cargo.toml);
  manifest = builtins.fromTOML (builtins.readFile ../manifests/packages.toml);

  defaultNimboPkg =
    pkgs.nimbo or (pkgs.rustPlatform.buildRustPackage {
      pname = cargoMeta.package.name;
      version = cargoMeta.package.version;
      src = pkgs.lib.cleanSource ../.;
      cargoLock = {
        lockFile = ../Cargo.lock;
      };
      meta = with pkgs.lib; {
        description = cargoMeta.package.description;
        license = licenses.mit;
        platforms = platforms.linux;
        mainProgram = "nimbo";
      };
    });

  moduleNames = [
    "core"
    "shell_ui"
    "theming"
    "cli_suite"
  ];

  rawPkgNames = lib.unique (
    lib.concatMap (
      modName:
      let
        modSpec = manifest.modules.${modName} or { };
      in
      modSpec.nix or [ ]
    ) cfg.modules
  );

  partitionedNames = lib.partition (name: lib.hasPrefix "python3Packages." name) rawPkgNames;
  pythonSubNames = map (name: lib.removePrefix "python3Packages." name) partitionedNames.right;
  regularNames = partitionedNames.wrong;

  resolveRegularPkg =
    name:
    let
      candidate = lib.attrByPath (lib.splitString "." name) null pkgs;
    in
    if candidate != null && lib.isDerivation candidate then candidate else null;

  resolvedRegularPkgs = lib.filter (pkg: pkg != null) (map resolveRegularPkg regularNames);

  resolvedPythonEnv =
    let
      selectPyPkgs =
        ps:
        lib.filter (pkg: pkg != null && lib.isDerivation pkg) (
          map (sub: lib.attrByPath (lib.splitString "." sub) null ps) pythonSubNames
        );
      hasValidPyPkgs = (selectPyPkgs pkgs.python3Packages) != [ ];
    in
    lib.optional (pythonSubNames != [ ] && hasValidPyPkgs) (pkgs.python3.withPackages selectPyPkgs);
in
{
  options.programs.nimbo = {
    enable = lib.mkEnableOption "entorno Wayland Nimbo (Quickshell + Hyprland Lua) y orquestador nimbo";

    package = lib.mkOption {
      type = lib.types.package;
      default = defaultNimboPkg;
      description = "Paquete compilado de nimbo (0 dependencias externas de Cargo).";
    };

    modules = lib.mkOption {
      type = lib.types.listOf (lib.types.enum moduleNames);
      default = moduleNames;
      description = "Módulos declarativos de manifests/packages.toml a instalar desde nixpkgs.";
    };

    enableGtkQtTheming = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enlazar configuraciones Tinta Carmesí para GTK 3.0, GTK 4.0 y Qt6ct sin sobrescribir directorios de usuario.";
    };

    extraPackages = lib.mkOption {
      type = lib.types.listOf lib.types.package;
      default = [ ];
      description = "Paquetes adicionales opcionales para la sesión Nimbo.";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [ cfg.package ] ++ resolvedRegularPkgs ++ resolvedPythonEnv ++ cfg.extraPackages;

    xdg.configFile = lib.mkMerge [
      {
        "hypr".source = ../dots/hypr;
        "quickshell/nimbo".source = ../dots/quickshell;
        "kitty".source = ../dots/kitty;
        "nvim".source = ../dots/nvim;
        "matugen".source = ../dots/matugen;
        "yazi".source = ../dots/yazi;
        "starship.toml".source = ../dots/starship/starship.toml;
        "nimbo/defaults.conf".source = ../dots/nimbo/defaults.conf;
        "nimbo/emojis.txt".source = ../dots/nimbo/emojis.txt;
      }
      (lib.mkIf cfg.enableGtkQtTheming {
        "gtk-3.0/settings.ini".source = ../dots/gtk-qt/gtk-3.0/settings.ini;
        "gtk-3.0/gtk.css".source = ../dots/gtk-qt/gtk-3.0/gtk.css;
        "gtk-4.0/settings.ini".source = ../dots/gtk-qt/gtk-4.0/settings.ini;
        "gtk-4.0/gtk.css".source = ../dots/gtk-qt/gtk-4.0/gtk.css;
        "qt6ct/qt6ct.conf".source = ../dots/gtk-qt/qt6ct/qt6ct.conf;
        "qt6ct/colors/nimbo-tinta.conf".source = ../dots/gtk-qt/qt6ct/colors/nimbo-tinta.conf;
      })
    ];

    xdg.dataFile."nimbo/wallpapers".source = ../dots/wallpapers;

    home.sessionVariables = lib.mkIf cfg.enableGtkQtTheming {
      QT_QPA_PLATFORMTHEME = lib.mkDefault "qt6ct";
    };

    # Seguridad contra EROFS en /nix/store: ~/.config/nimbo/nimbo.conf se materializa
    # como archivo regular escribible (0644) en lugar de symlink inmutable al store.
    home.activation.nimboMutableConfig = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      nimbo_cfg_dir="${config.xdg.configHome}/nimbo"
      nimbo_conf="$nimbo_cfg_dir/nimbo.conf"
      nimbo_state_dir="${config.xdg.stateHome}/nimbo"

      run mkdir -p "$nimbo_cfg_dir" "$nimbo_cfg_dir/plugins" "$nimbo_state_dir"

      if [ -L "$nimbo_conf" ]; then
        target_real="$(readlink -f "$nimbo_conf" 2>/dev/null || true)"
        case "$target_real" in
          /nix/store/*)
            run rm -f "$nimbo_conf"
            if [ -n "$target_real" ] && [ -f "$target_real" ]; then
              run install -m 0644 "$target_real" "$nimbo_conf"
            fi
            ;;
        esac
      fi

      if [ ! -e "$nimbo_conf" ]; then
        run install -m 0644 ${../dots/nimbo/defaults.conf} "$nimbo_conf"
      fi
    '';
  };
}
