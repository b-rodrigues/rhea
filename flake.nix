{
  description = "rhea — Helper utilities and S7 session interface for driving Dodo from R";

  inputs = {
    nixpkgs.url = "github:rstats-on-nix/nixpkgs/2026-12-22";
    flake-utils.url = "github:numtide/flake-utils";
    dodo = {
      url = "github:b-rodrigues/dodo/main";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-utils.follows = "flake-utils";
    };
  };

  outputs = { self, nixpkgs, flake-utils, dodo }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = nixpkgs.legacyPackages.${system};
        dodoPkg = dodo.packages.${system}.dodo;

        rpkgs = builtins.attrValues {
          inherit (pkgs.rPackages)
            codetools
            codemetar
            devtools
            diffviewer
            haven
            httr
            jsonlite
            knitr
            languageserver
            lintr
            pkgdown
            processx
            rhub
            rmarkdown
            S7
            styler
            sys
            testthat
            urlchecker
            usethis;
        };

        tex = pkgs.texliveSmall.withPackages (ps: with ps; [
          inconsolata
        ]);

        system_packages = builtins.attrValues {
          inherit (pkgs)
            air-formatter
            glibcLocales
            glibcLocalesUtf8
            nix
            pandoc
            R;
        };
      in
      {
        packages.dodo = dodoPkg;

        devShells.default = pkgs.mkShell {
          LOCALE_ARCHIVE =
            if pkgs.stdenv.hostPlatform.isx86_64 && pkgs.stdenv.hostPlatform.isLinux then
              "${pkgs.glibcLocales}/lib/locale/locale-archive"
            else
              "";
          LANG = "en_US.UTF-8";
          LC_ALL = "en_US.UTF-8";
          LC_TIME = "en_US.UTF-8";
          LC_MONETARY = "en_US.UTF-8";
          LC_PAPER = "en_US.UTF-8";
          LC_MEASUREMENT = "en_US.UTF-8";

          buildInputs = pkgs.lib.flatten [
            rpkgs
            tex
            system_packages
            dodoPkg
          ];
        };
      });
}
