{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable-small";
    nixos-hardware = {
      url = "github:NixOS/nixos-hardware";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, nixos-hardware, ... }@attrs:
    let
      common = ({ pkgs, lib, ... }:
        let
          flakes = builtins.listToAttrs
            (map
              (x:
                {
                  name = x;
                  value = builtins.getFlake (toString (./packages + "/${x}"));
                }
              )
              (builtins.filter
                (x: builtins.pathExists (./packages + "/${x}/flake.nix"))
                (builtins.attrNames (builtins.readDir ./packages))
              )
            );
        in
        {
          nix = {
            settings = {
              auto-optimise-store = true;
              experimental-features = [ "nix-command" "flakes" ];
            };
            extraOptions = ''
              extra-substituters = https://devenv.cachix.org
              extra-trusted-public-keys = devenv.cachix.org-1:w1cLUi8dv3hnoSPGAuibQv+f9TZLr6cv/Hm9XgU50cw=
            '';
          };
          nixpkgs.config.allowUnfree = true;
          nixpkgs.config.chromium.commandLineArgs =
            "--enable-features=UseOzonePlatform --ozone-platform=wayland";

          system.autoUpgrade.enable = true;
          system.autoUpgrade.allowReboot = false;

          # Use the systemd-boot EFI boot loader.
          boot.loader.systemd-boot.enable = true;
          boot.loader.systemd-boot.configurationLimit = 6;
          boot.loader.efi.canTouchEfiVariables = true;
          boot.kernelPackages = pkgs.linuxPackages_latest;

          # networking.hstName = "nixos"; # Define your hostname.
          networking.wireless = {
            enable = true; # Enables wireless support via wpa_supplicant.
            userControlled = true;
            allowAuxiliaryImperativeNetworks = true;
          };

          # Set your time zone.
          time.timeZone = "Europe/Amsterdam";

          # The global useDHCP flag is deprecated, therefore explicitly set to false here.
          # Per-interface useDHCP will be mandatory in the future, so this generated config
          # replicates the default behaviour.
          networking.useDHCP = true;

          # Configure network proxy if necessary
          # networking.proxy.default = "http://user:password@proxy:port/";
          # networking.proxy.noProxy = "127.0.0.1,localhost,internal.domain";

          # Select internationalisation properties.
          # i18n.defaultLocale = "en_US.UTF-8";
          console = {
            #   font = "Lat2-Terminus16";
            keyMap = "de";
          };

          # Enable CUPS to print documents.
          # services.printing.enable = true;

          security.sudo = {
            enable = true;
            extraConfig = ''
              Defaults pwfeedback
            '';
          };
          security.rtkit.enable = true;

          systemd.user.targets.mango-session = {
            description = "mango compositor session";
            documentation = [ "man:systemd.special(7)" ];
            bindsTo = [ "graphical-session.target" ];
            wants = [ "graphical-session-pre.target" ];
            after = [ "graphical-session-pre.target" "xdg-desktop-autostart.target" ];
          };

          services = {
            upower.enable = true;

            pipewire = {
              enable = true;
              alsa.enable = true;
              alsa.support32Bit = true;
              pulse.enable = true;
            };

            fwupd.enable = true;

            printing = {
              enable = true;
              drivers = [ pkgs.gutenprint ];
            };

            avahi = {
              enable = true;
              nssmdns4 = true;
              publish.userServices = true;
            };

            tlp.enable = true;
          };


          xdg = {
            portal = {
              enable = true;
              wlr.enable = true;
              extraPortals = with pkgs; [
                xdg-desktop-portal-wlr
                xdg-desktop-portal-gtk
              ];
              config = {
                mango = {
                  default = lib.mkForce [ "wlr" "gtk" ];
                };
                river = {
                  default = [ "wlr" "gtk" ];
                };
              };
            };
            icons.enable = true;
          };

          users.users.root.initialHashedPassword = "";
          # Define a user account. Don't forget to set a password with ‘passwd’.
          users.users.plusgut = {
            isNormalUser = true;
            extraGroups = [ "wheel" "sudo" ]; # Enable ‘sudo’ for the user.
            shell = pkgs.fish;
          };

          environment.loginShellInit = ''
            ssh-add
            if [ -z $DISPLAY ] && [ "$(tty)" = "/dev/tty1" ]; then
              # river -c $XDG_CONFIG_HOME/river/init.fish
              # mango -c $XDG_CONFIG_HOME/mango/config.conf
              start-umbriel
            fi
          '';

          environment.sessionVariables = {
            MOZ_ENABLE_WAYLAND = "1";
            QT_SCALE_FACTOR = "2";
            NIXOS_OZONE_WL = "1";
            XDG_CURRENT_DESKTOP = "river";
            XDG_CONFIG_HOME = "/home/plusgut/nixos/packages";
            CHROME_BIN = "chromium";
            EDITOR = "kak";
            TERMINAL = "foot";
          };

          environment.etc = {
            "xdg/gtk-3.0/settings.ini".source = ./packages/gtk-3.0/settings.ini;
          };

          # List packages installed in system profile. To search, run:
          # $ nix search wget
          #
          environment.systemPackages =
            builtins.concatMap (flake: builtins.attrValues flake.packages.${pkgs.system}) (builtins.attrValues flakes)
            ++ (with pkgs; [
              jq
              fastmod
              fd
              typescript-language-server
              libnotify
              calc
              ripgrep
              delta
              nixfmt-rfc-style
              lsd
              pciutils
              usbutils
              brightnessctl
              wget
              bottom
              killall
              # (pkgs.wrapFirefox (pkgs.firefox-unwrapped.override { pipewireSupport = true;}) {})
              firefox
              chromium
              font-awesome
              pulsemixer
              mtr
              nmap
              xdg-utils
              nix-prefetch-scripts
              wakatime-cli
              fzf
              wl-clipboard
              zoxide
              direnv
              bat
              marksman
              rm-improved
              mpv
              fuzzel
              grim
            ]);

          hardware.graphics = {
            enable = true;
            enable32Bit = true;
          };
          # Some programs need SUID wrappers, can be configured further or are
          # started in user sessions.
          # programs.mtr.enable = true;
          # programs.gnupg.agent = {
          #   enable = true;
          #   enableSSHSupport = true;
          # };
          #
          #
          programs.dconf.enable = true;

          programs.nix-ld = {
            enable = true;
            libraries = with pkgs; [
              stdenv.cc.cc.lib
            ];
          };

          programs.xwayland.enable = true;

          programs.mango = {
            enable = true;
            package = pkgs.mango.overrideAttrs (oldAttrs: {
              patches = (oldAttrs.patches or [ ]) ++ [
                ./packages/mango/capture-shield-title.patch
              ];
            });
          };

          programs.umbriel = {
            enable = true;
          };

          programs.sway = {
            # enable = true;
            wrapperFeatures.gtk = true;
            extraPackages = with pkgs; [
              gtk-engine-murrine
              gtk_engines
              swayidle
              swaylock
              swaycons
            ];
          };

          programs.ssh.startAgent = true;

          programs.git = {
            enable = true;
            config = { init = { defaultBranch = "main"; }; };
            lfs.enable = true;
          };

          programs.fish = { enable = true; };

          fonts = {
            enableDefaultPackages = true;
            packages = with pkgs; [
              font-awesome
              nerd-fonts.fira-code
            ];
          };

          # List services that you want to enable:

          # Enable the OpenSSH daemon.
          # services.openssh.enable = true;
          # Open ports in the firewall.
          networking.firewall.allowedTCPPorts = [ ];
          # networking.firewall.allowedUDPPorts = [ ... ];
          # Or disable the firewall altogether.
          # networking.firewall.enable = false;
          # This value determines the NixOS release from which the default
          # settings for stateful data, like file locations and database versions
          # on your system were taken. It‘s perfectly fine and recommended to leave
          # this value at the release version of the first install of this system.
          # Before changing this value read the documentation for this option
          # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
          system.stateVersion = "21.11"; # Did you read the comment?
        });

    in
    {
      formatter.x86_64-linux = nixpkgs.legacyPackages.x86_64-linux.nixpkgs-fmt;
      nixosConfigurations.plusgut-dell = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        specialArgs = attrs;
        modules = [
          common
          nixos-hardware.nixosModules.dell-xps-13-9380
          ./custom-dell.nix
        ];
      };
      nixosConfigurations.plusgut-lenovo = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        specialArgs = attrs;
        modules = [
          common
          nixos-hardware.nixosModules.lenovo-thinkpad-p14s-amd-gen2
          ./custom-lenovo.nix
        ];
      };
    };
}
