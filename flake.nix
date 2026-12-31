{
  description = "Xochipilli: local browser, page-indexing, JSON-processing and terminal-viewing tools";

  inputs = {
    # Keep the same Elixir/OTP build as witness, tezcatlipoca, Xipe Totec and Citlalpol.
    nixpkgs.url = "github:NixOS/nixpkgs/6201e203d09599479a3b3450ed24fa81537ebc4e";
    witness.url = "github:Crux-xurC/witness";
    witness.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs = { self, nixpkgs, witness }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs { inherit system; };
      beamPackages = pkgs.beam.packages.erlang_27;

      # An external module written in Rust: its directory, named as its program.
      rustModule = pname: root: pkgs.rustPlatform.buildRustPackage {
        inherit pname;
        version = "0.1.0";
        src = pkgs.lib.fileset.toSource {
          inherit root;
          fileset = pkgs.lib.fileset.unions [
            (root + "/Cargo.toml")
            (root + "/Cargo.lock")
            (root + "/src")
          ];
        };
        cargoLock.lockFile = root + "/Cargo.lock";
      };

      timeLimit = rustModule "xochipilli-time-limit" ./tools/nd_tools/modules/time_limit;
      htmlIndexYt = rustModule "html_index_yt" ./tools/parser/modules/html_index_yt;

      # The modules by the names the launchers are given.
      modules = pkgs.runCommand "xochipilli-modules" { } ''
        mkdir -p $out/bin
        ln -s ${timeLimit}/bin/xochipilli-time-limit $out/bin/time-limit
        ln -s ${htmlIndexYt}/bin/html_index_yt $out/bin/html_index_yt
      '';

      xochipilli = pkgs.stdenvNoCC.mkDerivation {
        pname = "xochipilli";
        version = "0.1.0";
        src = pkgs.lib.fileset.toSource {
          root = ./.;
          fileset = pkgs.lib.fileset.unions [
            ./main.exs
            ./bin
            ./sites
            ./tools
            ./workflows
            ./documents
          ];
        };
        nativeBuildInputs = [ pkgs.makeWrapper ];
        installPhase = ''
          mkdir -p $out/share/xochipilli $out/bin
          cp main.exs $out/share/xochipilli/
          cp -r bin sites tools workflows documents $out/share/xochipilli/
          makeWrapper $out/share/xochipilli/bin/xochipilli $out/bin/xochipilli \
            --set XOCHIPILLI_ELIXIR ${beamPackages.elixir}/bin/elixir \
            --prefix PATH : ${modules}/bin \
            --set ELIXIR_ERL_OPTIONS "+fnu"
        '';
        meta.mainProgram = "xochipilli";
      };
    in
    {
      packages.${system} = {
        default = xochipilli;
        inherit xochipilli;
        inherit timeLimit htmlIndexYt;
      };

      # On synthetic pages; the sandbox has no browser, so capture is tested by hand (test/tools_test.exs).
      checks.${system}.tools = pkgs.runCommand "xochipilli-tools-test"
        { nativeBuildInputs = [ beamPackages.elixir modules ]; ELIXIR_ERL_OPTIONS = "+fnu"; } ''
          export HOME=$TMPDIR
          cp -r ${xochipilli}/share/xochipilli src
          chmod -R u+w src
          mkdir -p src/test
          cp ${./test/tools_test.exs} src/test/tools_test.exs
          elixir src/test/tools_test.exs
          touch $out
        '';

      apps.${system}.default = {
        type = "app";
        program = "${xochipilli}/bin/xochipilli";
      };

      devShells.${system}.default = pkgs.mkShell {
        packages = [
          beamPackages.elixir
          beamPackages.erlang
          pkgs.cargo
          pkgs.rustc
          pkgs.rustfmt
          modules
          witness.packages.${system}.default
        ];

        shellHook = ''
          export XOCHIPILLI_DIR="$PWD"
          export ELIXIR_ERL_OPTIONS="+fnu"
          echo "Xochipilli dev shell: $(elixir --short-version 2>/dev/null) / OTP $(erl -noshell -eval 'io:put_chars(erlang:system_info(otp_release)), halt().')" >&2
        '';
      };
    };
}
