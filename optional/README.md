# Dark Optimized

Install [JetBrains Mono](https://www.jetbrains.com/lp/mono/) for the same typography. Close Inalterm and back up your settings and themes first.

1. Open %APPDATA%\inalterm or your INALTERM_CONFIG_DIR override.
2. Copy [dark-optimized.json](dark-optimized.json) into the themes subfolder.
3. Merge the desired top-level keys from [settings.toml](settings.toml) into your settings.toml. Replace existing values and place new keys before any table headers.
4. Reopen Inalterm and check the theme and font. The shell stays unchanged unless you explicitly enable the Nushell example.

To revert, restore the backup and remove the added theme file if it was new.
