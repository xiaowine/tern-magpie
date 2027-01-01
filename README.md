# tern-magpie

English · [简体中文](README.zh-CN.md)

See how much quota each [Magpie](https://usemagpie.ai/) account has left and when it resets, right in the [Tern](https://build.stencil.so/tern) sidebar. Accounts with a prepaid balance show the amount remaining.

![Tern sidebar showing remaining quotas and a balance, alongside Magpie Settings with only the weekly quota selected for the second Codex account](screenshots/en.png)

Each quota period gets its own row. In the first row, `5h` is the quota period, `84%` is what's left, and `3h` is the time until reset.

## Requirements

- The quota panel appears at the bottom of the sidebar only in Tern’s **Rail** layout or when **vertical tabs** are enabled.
- Magpie must be running locally with the gateway active and at least one account configured.

## Install

Choose one of the following methods.

### Install from GitHub (recommended)

If you have Git installed, open a terminal and run the following command.

```sh
tern plugin install github.com/xiaowine/tern-magpie
```

### Install from a ZIP file (no Git required)

1. On this project’s GitHub page, click **Code → Download ZIP** and extract the ZIP file.
2. Open the extracted `tern-magpie-main` folder. You should see a file named `plugin.toml`.
3. Open a terminal in that folder and run the command below. Include the final `.` to tell Tern to install from the current folder.

```sh
tern plugin install .
```

## Use the sidebar

- **Choose what to show.** Click the gear, select accounts and quota periods, then click **Save**. **Select all** also includes accounts you add later.
- **Reorder accounts.** Drag the handle on the right of an account to move it, then click **Save**. The order survives refreshes and restarts. New accounts appear at the end.
- **Refresh quotas.** The sidebar reads Magpie’s cached data every 30 seconds. Click the refresh button to request an update for all accounts, including hidden ones. Magpie may reuse cached data within 30 seconds of a refresh.
- **Show or hide the panel.** Press `Ctrl+Shift+P` (`⌘K` on macOS), search for `Magpie`, and choose **Magpie · Show or hide sidebar quotas**. Settings and refresh are available there too.

The plugin uses Simplified Chinese on Chinese-language systems and English elsewhere.
