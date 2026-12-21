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

      xochipilli = pkgs.stdenvNoCC.mkDerivation {
        pname = "xochipilli";
        version = "0.1.0";
        src = pkgs.lib.fileset.toSource {
          root = ./.;
          fileset = pkgs.lib.fileset.unions [
            ./main.exs
            ./bin
            ./tools
            ./workflows
            ./documents
          ];
        };
        nativeBuildInputs = [ pkgs.makeWrapper ];
        installPhase = ''
          mkdir -p $out/share/xochipilli $out/bin
          cp main.exs $out/share/xochipilli/
          cp -r bin tools workflows documents $out/share/xochipilli/
          makeWrapper $out/share/xochipilli/bin/xochipilli $out/bin/xochipilli \
            --set XOCHIPILLI_ELIXIR ${beamPackages.elixir}/bin/elixir \
            --set ELIXIR_ERL_OPTIONS "+fnu"
        '';
        meta.mainProgram = "xochipilli";
      };
    in
    {
      packages.${system} = {
        default = xochipilli;
        inherit xochipilli;
      };

      apps.${system}.default = {
        type = "app";
        program = "${xochipilli}/bin/xochipilli";
      };

      devShells.${system}.default = pkgs.mkShell {
        packages = [
          beamPackages.elixir
          beamPackages.erlang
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
