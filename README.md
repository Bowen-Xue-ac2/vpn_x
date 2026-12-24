# x_vpn

[X_WORK](https://github.com/Bowen-Xue-ac2/x_work) · 04 / Network · Launch with `x_work vpn` or `x_vpn`.

My Windows terminal client for Mihomo, based on [wzk0/mihomo-tui](https://github.com/wzk0/mihomo-tui) v1.4. I use PowerShell for node and mode changes and open the terminal UI for latency tests and logs.

## Daily commands

The local X_WORK β launcher can show a Todoist panel in the network view at 72 columns or wider. `x_work vpn` uses the existing data and core mappings. The standalone launcher and command-line operations keep their previous entry points. The panel reads formatted task information from `x_todo.exe` and has no access to the API token.

```powershell
x_vpn                              # Open the X console and start the core if needed
x_vpn status --json                 # Core, node, delay, TUN, and system proxy status
x_vpn usage                         # Refresh and show subscription traffic usage
x_vpn start
x_vpn stop
x_vpn restart
x_vpn doctor                       # Check the default route, local proxy, and HTTPS paths
x_vpn nodes GLOBAL                  # Node numbers, last latency, and current selection (*)
x_vpn use GLOBAL 3                  # Select node 3 in the group
x_vpn us list                       # Measure and list selectable US nodes
x_vpn us 2                          # Pick US node 2 and retire the list
x_vpn sg list                       # Measure and list selectable Singapore nodes
x_vpn sg 1                          # Pick Singapore node 1 and retire the list
x_vpn mode                          # Show the live routing mode
x_vpn mode rule                     # rule, global, or direct
x_vpn proxy status
x_vpn proxy on
x_vpn proxy off
x_vpn logs                         # Print the latest 50 log lines once
x_vpn logs 100                     # Print up to 100 recent lines
x_vpn tun status
x_vpn tun on
x_vpn tun off
```

`x_work vpn` opens the `x_vpn` console. Existing Windows installations can keep `vpn_x` as a compatibility command. The compiled executable supports the same subcommands. Put `--data`, `--home`, and `--bin` before subcommands when using the executable. It reads the controller settings from the active `config.yaml`. Run `x_vpn --help` for profile, backup, and core-update options.

### Node selection and routing

`x_vpn nodes <group>` numbers entries from 1 in the group's current order. The latency column shows the last result recorded by Mihomo. Entries without a result show `Untested`, and failed measurements can show `Timeout`. Run `x_vpn nodes <group>` again after refreshing or changing profiles, then pass the new number to `x_vpn use <group> <number>`.

`x_vpn us list` and `x_vpn sg list` measure matching nodes before numbering them, with successful results ordered by delay. The list uses `GLOBAL` in Global mode or the selectable MATCH group in Rule mode. Only the latest regional list is usable. A valid numbered choice retires the entire list. If the mode or profile changes, list again before choosing. Direct mode uses the direct outbound.

![Windows PowerShell showing measured US nodes, a numbered selection, and the expired list message](screenshot/regional-cli-windows.png)

The screenshot uses sample node names and delays from a test controller.

In Global mode, Overview shows the final selection reached through `GLOBAL`. In Direct mode, it shows `DIRECT`. In Rule mode, **MATCH fallback** shows the default route. Use Logs to see the rule and outbound chosen for an individual connection.

`x_vpn status` uses the same route display and shows the node's last recorded delay. In JSON, `delayMs` is `null` when the delay is unavailable and `0` for a recorded timeout.

`x_vpn usage` queries the active profile's subscription and shows upload, download, used and remaining traffic, percentage used, and expiry. A local Clash Verge snapshot has no subscription URL, so VPN X reads Clash Verge's current remote profile without copying the URL. If a live refresh fails, VPN X shows the last cached report and marks it as cached.

### Windows system proxy and TUN

The system proxy and TUN have independent controls. Release each one in the existing client before enabling it with `x_vpn`. The Windows TUN adapter name and the proxy ownership label remain `vpn_x` for compatibility with existing network settings and scripts.

`x_vpn proxy` is shorthand for `x_vpn system-proxy`. `x_vpn logs [lines]` reads up to the requested number of entries from the newest 256 KiB of the core log and exits.

`x_vpn status` shows both controls. JSON reports `tun` as a boolean (or `null` when unknown), `tunDevice` when available, and `systemProxy` using the same ownership labels as `x_vpn system-proxy status`.

To enable TUN, run `x_vpn start` in an Administrator terminal, then run `x_vpn tun on`. If the core is already running without elevation, use `x_vpn restart` in that Administrator terminal before retrying. TUN and routing-mode changes apply to the running core. Run `x_vpn tun on` again after restarting the core.

### Recover network access

Run `x_vpn doctor` to check the controller, local proxy listener, Windows physical default route, and two HTTPS requests to GitHub. The request without an application proxy still follows the OS routes, including TUN when active.

- After Wi-Fi reconnects, if HTTPS via the local proxy works but TUN traffic fails, run `x_vpn recover tun` in an Administrator terminal. It rebuilds an enabled TUN once.
- If the local proxy also fails after reconnecting, check `x_vpn logs 100`. Run `x_vpn recover core` to restart the managed core once and restore its previous routing mode and TUN setting. Use an Administrator terminal if TUN was enabled.
- If Windows still points to the VPN X proxy after a reboot and the port is offline, run `x_vpn recover proxy`. This disables the stale system proxy only if it matches the active VPN X configuration. Run `x_vpn doctor` again after recovery.

## Command reference

Output of `x_vpn --help`.

```text
x_vpn 1.4 — Mihomo (Clash.Meta) terminal console

Usage:
  x_vpn [options]

General options:
  -h, --help            Show help
  -V, --version         Show version
      --data <dir>     Override the data directory (default: ~/.config/mihomo-tui)
      --home <dir>     Override the Mihomo data directory (default: ~/.config/mihomo)
      --bin <path>      Use this Mihomo executable
      --editor <Commands>   Set the profile editor

Non-interactive options:
      --status          Show core state; exit 0 if running, 1 if stopped
      --json            Output JSON with status
      --usage           Refresh and show subscription traffic usage
      --list            List profiles
      --info [Name]     Show the named profile or the active one
      --start           Start the core
      --stop            Stop the core
      --restart         Restart the core
      --selftest        Run the self-test
      --update-core     Download a Mihomo core for this platform from GitHub
      --mirror <id>     Select a download mirror for --update-core
                        direct / ghproxy / gh-proxy / akams
      --export [path]   Export profiles and settings to a ZIP in the home directory
      --import-legacy <dir>
                        Import legacy clash_tui data with data.json and config/

Commands:
  status [--json]       Show core, node, latency, TUN, and system proxy status
  usage                 Refresh and show provider-reported traffic usage
  start | stop | restart
                        Manage the core process
  nodes <group>           List node numbers, last latency, and current selection
  use <group> <number>    Select a node by its number in the group
  us list | sg list     Test and number nodes for the current routing mode
  us <number> | sg <number>
                        Select from the latest list and discard its numbers
  mode [rule|global|direct]
                        Show or change the running mode
  system-proxy [status|on|off]
                        Manage the system proxy separately from TUN
  proxy [status|on|off] Alias for system-proxy
  logs [lines]          Print recent Mihomo logs once (default: 50 lines)
  tun [status|on|off]   Manage the running core's TUN adapter
  Put --data, --home and --bin before the command.

Network diagnosis and recovery:
  doctor                Check the default route, controller, TUN, and local proxy.
                        Compare HTTPS with and without an explicit proxy.
  recover tun           Rebuild an enabled TUN after Wi-Fi reconnects.
  recover core          Restart the managed core and restore its mode and TUN state.
  recover proxy         Disable VPN X's system proxy if its local port is offline.
  Use Administrator PowerShell for TUN recovery. Run doctor again to verify.

Interactive keys:
  Tab focus   ↑↓ navigate   Enter select   ? help   q quit
  1–5 switch pages   Keyboard controls only

```

## Keyboard controls

The proxy page highlights the full cursor row in the focused column. An asterisk marks the connected node.

| Key | Action |
| --- | --- |
| `1` / `2` / `3` / `4` / `5` | Overview / Profiles / Proxies / Logs / Settings |
| `Tab` / `←→` | Change focus or switch between groups and nodes |
| `Enter` | Select a node or run an action |
| `t` / `T` | Test one node or the entire group |
| `q` | Close the interface and keep the core running |

## Moving an existing checkout

The repository moved from `Bowen-Xue-ac2/vpn_x` to `Bowen-Xue-ac2/x_vpn`. In an existing clone of this fork, update only the fork remote.

```powershell
git remote set-url origin https://github.com/Bowen-Xue-ac2/x_vpn.git
git remote -v
```

Keep `upstream` pointing to [wzk0/mihomo-tui](https://github.com/wzk0/mihomo-tui) if you use it. Moving the source directory leaves an installed core running. If a launcher references a binary in the old checkout, update that path and preserve the existing `--data`, `--home` and `--bin` values.

## Build on Windows x64

Use Dart SDK 3.13.7 and provide the Mihomo executable and your profile separately.

```powershell
dart pub get --enforce-lockfile
New-Item -ItemType Directory -Force build | Out-Null
dart compile exe bin/mihomo_tui.dart -o build/x_vpn.exe
.\build\x_vpn.exe --help
```

This build includes a Windows signal compatibility fix. For upstream profile management and backup instructions, see [the v1.4 documentation](https://github.com/wzk0/mihomo-tui/tree/v1.4).
