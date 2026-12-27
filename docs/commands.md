## nix-collect-garbage

To remove ALL old generations, remember to run the command again with `sudo`

```sh
nixos-rebuild list-generations # list existing generations
nix-collect-garbage -d # Delete all user generations.
sudo nix-collect-garbage -d # Delete all system generations.
sudo /run/current-system/bin/switch-to-configuration boot # clear the boot menu
```

## CREATING SECRETS

```sh
# These commands will create a secret based on 256 random bits using the openssl package
openssl rand -base64 32 # can include +, /, and sometimes = padding
openssl rand -hex 32 # no special characters

# or use python
python3 -c "import secrets; print(secrets.token_urlsafe(32))"

# this command can convert a supplied value into a secret
echo -n "timotheos:password" | base64
```
