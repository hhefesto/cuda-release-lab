# One backend of the lab's cache (nix/cache.nix), alone: a builder that signs
# nothing, the cache, a client that takes signed paths only. The same test
# for every backend, `checks.cache-<backend>`:
#   put       the cache takes a closure from the builder, signed on the way in
#   foreign   a client that trusts another key refuses it
#   fetch     the client that trusts lab-cache-1 takes it; its signature is
#             lab-cache-1's
#   down/up   the serving units stop: :5000 stops answering; they start: it
#             answers again (the lab's cache-down drill does the same)
{
  pkgs,
  lib,
  backend,
}:
let
  keys = import ./keys.nix { inherit pkgs; };
  b = (import ./cache.nix { inherit pkgs lib keys; }).${backend};
  path = pkgs.hello; # in the builder's store only
  common = {
    networking.firewall.enable = false;
    nix.settings.substituters = lib.mkForce [ ];
    documentation.enable = false;
  };
in
{
  name = "cuda-release-lab-cache-${backend}";
  globalTimeout = 3600;
  nodes = {
    builder = {
      imports = [ common ];
      virtualisation.additionalPaths = [ path ];
      services.harmonia.cache.enable = true;
    };
    cache = {
      imports = [
        common
        b.module
      ];
      virtualisation.memorySize = b.ram;
      environment.systemPackages = [ b.put ];
    };
    client = {
      imports = [ common ];
      nix.settings = {
        trusted-public-keys = lib.mkForce [ (lib.fileContents "${keys}/cache.public") ];
        require-sigs = true;
      };
      environment.systemPackages = [ pkgs.curl ];
    };
  };
  testScript = ''
    start_all()
    builder.wait_for_unit("harmonia.socket")
    cache.wait_for_unit("multi-user.target")
    ${lib.concatMapStringsSep "\n" (u: "cache.wait_for_unit(\"${u}\")") b.ready}
    cache.wait_for_open_port(5000)
    client.wait_for_unit("multi-user.target")

    with subtest("put"):
        print(cache.succeed("lab-cache-put ${path} http://builder:5000 2>&1"))
        client.wait_until_succeeds("curl -sf http://cache:5000/nix-cache-info", timeout=120)
        print(client.succeed("curl -sf http://cache:5000/$(basename ${path} | cut -c1-32).narinfo"))

    with subtest("foreign"):
        out = client.fail("nix --extra-experimental-features nix-command copy --option trusted-public-keys '${lib.fileContents "${keys}/other.public"}' --from http://cache:5000 ${path} 2>&1")
        print(out)
        assert "signature" in out or "trusted" in out, out

    with subtest("fetch"):
        client.succeed("nix --extra-experimental-features nix-command copy --from http://cache:5000 ${path}")
        sigs = client.succeed("nix --extra-experimental-features nix-command path-info --sigs ${path}")
        print(sigs)
        assert "lab-cache-1:" in sigs, sigs
        client.succeed("${path}/bin/hello")

    with subtest("down and up"):
        cache.succeed("systemctl stop ${toString b.units}")
        client.wait_until_fails("curl -sf http://cache:5000/nix-cache-info", timeout=120)
        cache.succeed("systemctl start ${toString b.units}")
        client.wait_until_succeeds("curl -sf http://cache:5000/nix-cache-info", timeout=300)
  '';
}
