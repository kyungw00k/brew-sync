# brew-sync

> Keep your Homebrew packages synchronized across multiple Macs

## What does it do?

**The Problem**: You have multiple Macs and want the same apps and tools on all of them.

**The Solution**: Two simple commands that backup and restore everything.

```bash
# On your first Mac
brew-sync backup

# On your second Mac  
brew-sync restore
```

That's it! All your Homebrew packages, GUI apps, and Mac App Store apps are now synchronized.

## Key Features

- **Smart setup**: First-time interactive setup with intelligent defaults
- **Multi-Mac sync**: Organized by profiles for different use cases  
- **Flexible storage**: iCloud, Dropbox, Google Drive, Git, or local-only
- **Local option**: `.brew-sync` for single-Mac or privacy-conscious users
- **Complete coverage**: Homebrew + Cask apps + Mac App Store apps  
- **App adoption**: Hand manually-installed apps over to Homebrew with `adopt`
- **Automatic backups**: `auto on` refreshes the backup after every brew change
- **Profiles**: Different setups for work, personal, development
- **Machine-specific defaults**: Automatically loads per-machine default profile
- **Safe profile editing**: Edit package lists with diff preview and confirmation
- **Backup history**: View and rollback to previous backup versions
- **Interactive rollback**: Select from backup history with simple numbered menu
- **Clean CLI interface**: Minimal output by default, detailed with `--verbose`
- **Smart help system**: Context-aware help with `--help` for most commands
- **Preview mode**: `--dry-run` to see what will be installed/restored
- **History management**: Automatic cleanup of old backups with configurable retention
- **Simple**: Just `backup` and `restore` - auto-detects everything
- **Auto-migration**: Existing host-based setups automatically migrate to profiles

## Installation

```bash
curl -fsSL https://raw.githubusercontent.com/kyungw00k/brew-sync/main/install.sh | bash
```

## Basic Usage

### First Run (Interactive Setup)
```bash
# On first run, brew-sync guides you through setup
brew-sync backup

# 🍺 Welcome to brew-sync!
# Choose your backup storage location:
#
#  1) Git Repository 🔄 Version control and manual sync
#  2) iCloud Drive (recommended for multiple Macs) 📱 
#  3) Local storage (.brew-sync) 💻 Stays on this Mac only
#
# Select storage (1-3, press Enter for 2): 
#
# After storage setup, you'll configure your default profile:
#
# 🔧 Profile Setup
#
# Found existing profiles:
# Profiles (icloud):
# default      2024-12-15T14:32:10+09:00    brew(85) cask(15) mas(12)
# work         2024-12-14T09:15:42+09:00    brew(67) cask(8) mas(5)
#
# Setup options:
# 1) Use 'default' profile (recommended)
# 2) Use existing profile from list above
# 3) Create new profile based on hostname ('MacBook-Pro')
# 4) Enter custom profile name
#
# Select option (1-4): 
```

### Daily Usage
```bash
# Backup packages (minimal output by default)
brew-sync backup
brew-sync backup --verbose     # Show detailed progress

# Restore packages (always preview first!)
brew-sync restore --dry-run    # Preview first (recommended)
brew-sync restore              # Actually install
brew-sync restore --verbose    # Show installation details

# Use profiles for different setups
brew-sync backup work
brew-sync restore work

# Note: Commands without profile use your default profile
# (configured per-machine in ~/.config/brew-sync/default_profile)

# Profile management commands
brew-sync status                   # List all profiles
brew-sync status work              # Show details of work profile
brew-sync edit work                # Edit work profile packages safely
brew-sync edit                     # Edit default profile or select one
brew-sync set work                 # Set work as default profile
brew-sync remove old               # Remove old profile (except 'default')

# History and rollback
brew-sync history                  # Show backup history for default profile
brew-sync history work             # Show backup history for specific profile
brew-sync rollback                 # Interactive rollback for default profile
brew-sync rollback work 2          # Rollback work profile to 2nd backup
# Adopt apps installed outside Homebrew
brew-sync adopt --dry-run          # See which apps brew could take over
brew-sync adopt                    # Adopt the confident matches
brew-sync adopt --quit             # Close running apps as needed

# Automatic backups
brew-sync auto on                  # Back up after every brew change
brew-sync auto status              # Check what is enabled

brew-sync update               # Update to latest version
brew-sync update --check       # Check for updates only
brew-sync uninstall            # Uninstall brew-sync
brew-sync help                 # Get help

# Get detailed help for specific commands  
brew-sync backup --help         # Show backup options and usage
brew-sync restore --help        # Show restore options and usage
brew-sync <command> --help      # Most commands support --help

# Commands with --help support (12 out of 15 commands):
# backup, restore, status, history, rollback, edit, set, remove, adopt, auto, cleanup, update
# Note: 'help' shows all commands, 'uninstall' and 'profile' (deprecated) are without --help
```

## Profile Editing

The `profile edit` feature lets you safely modify your package lists with a diff-based approach:

```bash
# Edit your work profile
$ brew-sync edit work
Editing profile 'work'

Press any key to continue...

# After editing and saving in your editor:
Brewfile edited successfully

Changes to be applied to profile 'work':

INSTALL:
  + brew "htop"
  + cask "notion"

REMOVE:
  - brew "bat"  

Apply these changes? [y/N]: y
Installing brew package: htop
Installing cask: notion  
Removing brew package: bat
Package changes applied successfully
Profile 'work' updated with your changes
Profile 'work' synchronized successfully
```

### Key Benefits
- **Safe editing**: Edit a temporary copy, not your actual profile
- **Smart preview**: See exactly what will be installed/removed before applying
- **User control**: Confirm changes before any system modifications
- **Package-specific**: Only install/remove the exact packages you changed
- **No surprises**: No aggressive cleanup that removes unrelated packages

### Usage Patterns
```bash
# Edit specific profile
brew-sync edit work

# Edit default profile (or select if none set)
brew-sync edit

# Typical workflow
brew-sync edit work        # Make your changes
# Review the preview carefully
# Type 'y' to apply or 'N' to cancel
```

## Backup History & Recovery

brew-sync automatically maintains a complete history of your backups, making it easy to recover from mistakes or revert to previous configurations.

### View Backup History
```bash
# Show all backups for default profile
brew-sync history

# Show all backups for work profile
brew-sync history work

# Output:
# Backup history for 'default':
# [1] 2d ago (103 packages)
# [2] 5d ago (98 packages)
# [3] 1w ago (95 packages)
# [4] 2w ago (92 packages)
# [5] 3w ago (90 packages)
```

### Rollback to Previous Backup
```bash
# Interactive rollback for default profile - shows menu to select
brew-sync rollback
# Select backup [1-5]: 2

# Interactive rollback for work profile - shows menu to select
brew-sync rollback work
# Select backup [1-5]: 2

# Direct rollback to specific backup
brew-sync rollback work 2

# Preview rollback without making changes
brew-sync rollback work 2 --dry-run
```

### Backup Management
```bash
# Preview backup changes
brew-sync backup work --dry-run

# Clean up old backups (keep only 5 most recent per profile)
brew-sync cleanup --keep-history 5

# Preview cleanup actions
brew-sync cleanup --keep-history 3 --dry-run
```

### Safety Features
- **Automatic backup**: Current state is automatically backed up before any rollback
- **User confirmation**: Always prompts before making changes
- **Preview mode**: `--dry-run` shows exactly what will happen
- **Smart retention**: Configurable history cleanup prevents unlimited storage growth

## Adopting apps you installed by hand

Most Macs have apps that never came from Homebrew: downloaded from a vendor's
site, dragged out of a DMG, or installed from the App Store. They are invisible
to `backup`, so they never reach your other Mac.

`brew-sync adopt` scans `/Applications` and `~/Applications`, matches each
`.app` against the cask catalogue, and hands the confident matches over to
Homebrew — reusing the copy already on disk wherever the versions line up.

```bash
$ brew-sync adopt --dry-run

to adopt (3)
  Parallels Desktop                  26.4.1             -> parallels
  Antigravity IDE                    2.5.5              -> antigravity-ide
  Flux                               42.2               -> flux-app

to replace (5)
  Google Chrome                      151.0.7922.173     -> google-chrome
  ChatGPT                            26.727.51351       -> chatgpt
  ...

vendor installer (6)
  Citrix Workspace                   23.01.0            -> citrix-workspace
  zoom.us                            7.1.0 (83064)      -> zoom
  ...
```

Once adopted, the apps show up in `brew list --cask`, land in your Brewfile on
the next backup, and `brew-sync restore` installs them on your other Mac.

### How the matching decides

Each `.app` is matched using five signals, strongest first: the `.app` filename
declared in a cask's `app` artifact, a bundle identifier from the cask's
`uninstall` stanza, an exact name match, lexical kinship between the app name
and the cask token, and finally a bundle identifier from the `zap` stanza.
Candidates are then corrected: a token whose name is unrelated to the app loses
points, and a cask publishing bundle identifiers from a *different* vendor than
the app's own is penalised heavily.

That last rule matters more than it sounds. Elgato Camera Hub ships
DisplayLink's drivers and claims `com.displaylink.DisplayLinkUserAgent` in its
`uninstall` stanza, so a naive bundle-ID match sends `DisplayLink Manager.app`
to the wrong cask. Copilot Money installs as `Copilot.app`, colliding with
Microsoft Copilot. Both are caught.

Results are bucketed, and only the confident buckets are acted on by default:

| Bucket | Meaning | Action |
| --- | --- | --- |
| `to adopt` | versions match | `--adopt` in place — no download, no move |
| `to replace` | versions differ | download, set the old copy aside, install |
| `vendor installer` | cask ships a `pkg` | download, set the old copy aside, run the vendor installer |
| `unsure` | confidence below 85 | only with `--include-unsure` |
| `App Store` | confident match **and** a `_MASReceipt` | only with `--include-mas` |
| `already in brew` | the cask is installed already | nothing to do |
| `part of another cask` | helper app of a cask already listed | never |
| `no cask` | no match | never |

The confidence gate runs before the App Store check, not after it: a
`_MASReceipt` on an app whose cask match scored 55 puts it in `unsure`, never in
a bucket that moves the bundle. Apple's own apps (`com.apple.*`) are skipped
entirely.

Note that `to replace` means the versions *differ*, not that the cask is ahead.
A hand-updated app can be newer than its cask, and adopting it is then a
downgrade — the copy set aside is how you get back.

### Nothing is deleted

No bucket removes an app and no bucket overwrites one in place. Every bucket
that has to make room — the version swap, the vendor installer, the App Store
replacement, or a move out of `~/Applications` into the cask `appdir` — *moves*
the existing bundle into a per-run recovery directory first, and prints where it
went:

```
~/.config/brew-sync/recovery/2026-09-10_143012/Copilot.app
```

The order is fixed and has no exception: download, set aside, install. If the
recovery directory cannot be created, adoption stops *before* the install rather
than printing a warning and carrying on. If the install fails anyway, every move
that run made is undone and the app returns to its original path.

`brew install --cask --force` is deliberately not used anywhere, and there is a
test asserting it never appears. `--force` deletes whatever occupies the target
before installing and keeps no copy of it, so an install that fails afterwards
leaves you with no app and nothing to roll back to.

The recovery directory is left for you to delete once the new version has proven
itself.

An app that is currently running is skipped rather than replaced — overwriting
the bundle of a live process can corrupt it. `--quit` closes those apps instead
(asking politely, then `TERM`, then `KILL`) and reopens them once the run
finishes.

`brew-sync adopt` exits non-zero if anything was left undone — a failed install,
an app skipped for a missing sudo ticket, an app skipped for being open — so
`brew-sync adopt -y || exit 1` in a provisioning script means what it looks like.

### The sudo guard

Cask installs can need `sudo` partway through. If `sudo` cannot prompt — no TTY,
a cron job, an agent-driven shell — Homebrew rolls back by **deleting the app
and purging its backup**, leaving you with nothing.

So the ticket is taken up front, before anything is touched. If any cask in the
run declares a `pkg`, `installer`, `preflight_steps` or `postflight_steps`
artifact, `brew-sync adopt` asks for the password once and installs a session
rule so it is not asked again from the pseudo-terminals Homebrew opens for those
steps. With no TTY it cannot ask, so those casks are **skipped and reported,
never started**.

The rule lives in `/etc/sudoers.d/brew-sync-session`, applies only to the user
who started the run, is validated with `visudo -c` before it is installed, and
is removed when the run ends. A run killed outright can leave it behind:
`brew-sync adopt --sudo-status` says whether one is there,
`brew-sync adopt --sudo-clean` removes it.

### Adopt options

```bash
brew-sync adopt --dry-run           # Show the scan and stop
brew-sync adopt                     # Adopt the confident matches
brew-sync adopt --quit              # Close running apps as needed, reopen after
brew-sync adopt --include-unsure    # Also adopt matches below the threshold
brew-sync adopt --include-mas       # Also replace App Store versions
brew-sync adopt -y                  # Skip the confirmation prompt
```

Two settings live in `~/.config/brew-sync/`, one value per file:

| File | Default | Meaning |
| --- | --- | --- |
| `sudo_minutes` | `30` | lifetime of the session sudo rule, digits only |
| `quit_wait` | `15` | seconds `--quit` waits for an app to close before `TERM` |

## Automatic backups

`brew-sync auto on` keeps the backup fresh without being asked, in two layers:

```bash
brew-sync auto on        # Enable
brew-sync auto status    # See what is enabled
brew-sync auto off       # Disable and clean up
```

- **Shell hook** — wraps `brew` in your startup file, so every `install`,
  `upgrade`, `uninstall`, `tap`, `link` or `pin` refreshes the backup within
  seconds of the command finishing.
- **launchd watcher** — watches `Cellar`, `Caskroom` and `Taps`, catching `brew`
  run outside an interactive shell (scripts, other agents), plus a daily sweep.

Both back up to your default profile and are quiet: they write to the backup
only when the package list actually changed, so your history does not fill up
with identical snapshots. `brew-sync auto off` removes the hook from every
startup file it touched and unloads the launchd agent.

## Real-world example

```bash
# Work MacBook: backup your development setup (minimal output)
$ brew-sync backup work
Backup completed (67 packages)

# With verbose output:
$ brew-sync backup work --verbose
Using last saved storage: icloud (/Users/john/Library/Mobile Documents/com~apple~CloudDocs/brew-backup)
Using profile: work
  Starting backup for profile 'work' on host 'MacBook-Pro'
  Generating current package list...
  Package list generated successfully
Backup completed (67 packages)
  Location: /Users/john/Library/Mobile Documents/com~apple~CloudDocs/brew-backup/profiles/work
  Packages: 67 brew, 8 cask, 5 mas

# Home iMac: restore the same setup  
$ brew-sync restore work --dry-run
=== DRY RUN mode - No actual installation will be performed ===

  Actual installation: brew-sync restore --profile work
Restore source: Profile 'work'
Brewfile path: /Users/john/Library/Mobile Documents/com~apple~CloudDocs/brew-backup/profiles/work/Brewfile
Profile information:
  Last backup: 2024-12-14T09:15:42+09:00
  From host: MacBook-Pro
  Packages: brew(67) cask(8) mas(5)

Package information to restore:
  - Homebrew packages: 67
  - Cask apps: 8
  - Mac App Store apps: 5

[DRY-RUN] Copying Brewfile to temporary directory
[DRY-RUN] Packages that need installation:
[DRY-RUN] Following command will be executed:
[DRY-RUN] brew bundle --file="/var/folders/ab/1234567890/T/tmp.abc123def/Brewfile" 
[DRY-RUN] For actual installation, run again without -d option

Recommended command:
  Actual installation: brew-sync restore --profile work
Cleaned up temporary files

$ brew-sync restore work
Restore completed successfully!

# With verbose output:
$ brew-sync restore work --verbose  
Starting package installation from /var/folders/ab/1234567890/T/tmp.abc123def/Brewfile
Executing: brew bundle --file="/var/folders/ab/1234567890/T/tmp.abc123def/Brewfile" --no-upgrade
Using node, python, docker, git, vscode, slack, cursor...
`brew bundle` complete! 80 Brewfile dependencies now installed.
Restore completed successfully!
```

## Common Options

### Storage Options
```bash
# Use your configured storage (default)
brew-sync backup                    # Uses saved preference

# Temporary storage override (doesn't change your default)
brew-sync backup --icloud           # iCloud Drive (temporary)
brew-sync backup --dropbox          # Dropbox (temporary)
brew-sync backup --google-drive     # Google Drive (temporary)
brew-sync backup --git              # Git repository (temporary)
brew-sync backup --path ~/backup    # Custom path (temporary)
brew-sync backup --path /Volumes/MyUSB/brew-backup  # USB drive (temporary)

# Change your default storage
brew-sync backup --select-storage   # Interactive selection (saves new default)
```

### Restore Options
```bash
# What to restore
brew-sync restore                   # Default profile backup (loads machine-specific default)
brew-sync restore work    # Work profile backup
brew-sync restore dev     # Development profile backup

# Where to restore from (temporary overrides)
brew-sync restore work --icloud # From iCloud, work profile
brew-sync restore dev --git     # From Git, dev profile

# Preview and change defaults
brew-sync restore --dry-run         # Preview only (recommended)
brew-sync restore --select-storage  # Choose storage and restore
```

### Verbose Output
```bash
# Show detailed progress information
brew-sync backup --verbose          # Detailed backup process  
brew-sync restore --verbose         # Detailed installation process
brew-sync edit work --verbose    # Detailed editing process

# Combine with other options
brew-sync backup work --verbose
brew-sync restore --dry-run --verbose
```

### Update Options
```bash
brew-sync update                     # Update to latest version
brew-sync update --check            # Check for updates only
```

## Requirements

### Essential
- macOS 10.12+
- Homebrew (latest recommended)
- Python 3.9+ (ships with macOS) — only for `brew-sync adopt`

### Optional (based on your choice)
- **Multi-Mac sync**: iCloud Drive, Dropbox, Google Drive, OneDrive, or Git repository
- **Single Mac**: No additional requirements (uses local `~/.brew-sync` storage)
- **Existing users**: Your current setup continues working unchanged

## License

MIT License - see [LICENSE](LICENSE) file for details.