{
  # Accounts themselves are declared by the host, using `users.users`.
  flake.modules.nixos.user = {
    users.mutableUsers = false;
  };
}
