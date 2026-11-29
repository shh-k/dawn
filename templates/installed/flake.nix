# This computer's system. Dawn updates it automatically; your own settings
# (users, language, extra options) live in configuration.nix.
{
  inputs.dawn.url = "@DAWN_URL@";

  outputs = { dawn, ... }: {
    nixosConfigurations.dawn = dawn.lib.mkSystem {
      modules = [ ./hardware-configuration.nix ./configuration.nix ];
    };
  };
}
