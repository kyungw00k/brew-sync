# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

`brew-sync` is a Homebrew package synchronization tool that enables users to backup and restore Homebrew packages across multiple Macs using a profile-based system. The project consists of a single bash script (`brew-sync`) that handles all operations, with automatic migration from legacy host-based setups.

## Core Commands

Development and testing commands:
```bash
# Test the script locally
./brew-sync help
./brew-sync backup --dry-run
./brew-sync restore --dry-run

# Test with verbose output
./brew-sync backup --verbose --dry-run
./brew-sync restore --verbose --dry-run

# Test profile editing
./brew-sync profile edit --verbose

# Install/uninstall locally for testing
./install.sh
./uninstall.sh
```

The script supports multiple storage backends (iCloud, Dropbox, Google Drive, Git, local) and profiles for different use cases.

## Architecture

### Main Script Structure (`brew-sync`)
- **Configuration**: Lines 8-48 - Version, paths, colors, global flags, and defaults
- **Enhanced Logging System**: Lines 50-86 - Clean CLI logging with verbose support
- **Migration System**: Lines 88-607 - Complete host-to-profile migration with interactive dialogs
- **Core Functions**: 
  - `do_backup()` - Handles profile-based backup operations with storage detection and verbose support
  - `do_restore()` - Handles profile-based restore operations with verbose support  
  - `manage_profiles()` - Profile management (list, show, remove, edit profiles)
  - `edit_profile()` - Safe profile editing with diff-based package management
  - `list_backups()` - Lists available backups by profile across storage types
  - `do_cleanup()` - Cleanup old backups across all profiles
  - `do_adopt()` - Matches installed `.app` bundles to casks and hands them to Homebrew
  - `do_auto()` - Installs/removes the shell hook and launchd agent for automatic backups
- **Storage Detection**: `detect_backup_location()` and `detect_all_storages()` - Auto-detect available storage backends
- **Interactive Setup**: Migration dialogs, storage selection, and profile management
- **Helper Functions**: Profile validation, path generation, migration utilities, Brewfile parsing

### Key Design Patterns
- **Profile-Based Architecture**: Each profile (`default`, `work`, `dev`, etc.) maintains independent Brewfiles and metadata
- **Storage Abstraction**: The script detects and works with multiple storage backends transparently
- **Clean CLI Interface**: Concise default output with optional verbose mode for detailed information
- **Safe Profile Editing**: Temporary file editing with diff-based change detection and user confirmation
- **Auto-Migration System**: Seamlessly migrates from legacy host-based to profile-based structure
- **Interactive Migration**: Smart migration dialogs for 1, 2, or 3+ existing host backups
- **Validation & Safety**: Profile name validation, input sanitization, and rollback mechanisms
- **Modular Functions**: Large functions split into focused helpers for better maintainability
- **Metadata Tracking**: JSON metadata files track profile creation, sources, and migration history

### App Adoption (`adopt`)
- `brew-sync-cask-index` (Python) builds the cask index and scores each `.app`
  against it; `brew-sync` consumes its TSV output. Installed beside `brew-sync`
  in Homebrew's bin directory by `install.sh`.
- Buckets: `adopt`, `replace`, `installer`, `app-store`, `unsure`, `managed`,
  `bundled`, `no-cask`. The confidence gate (85) runs before every branch that
  moves files.
- **Invariant**: nothing is deleted. Every branch that has to make room moves the
  bundle into `~/.config/brew-sync/recovery/<timestamp>/` first, and a failed
  install undoes every move it made. `brew install --cask --force` must never
  appear - `tests/adopt_test.sh` asserts this.
- A session rule in `/etc/sudoers.d/brew-sync-session` is taken up front for
  casks with `pkg`/`installer`/`preflight_steps`/`postflight_steps` artifacts,
  validated with `visudo -c`, and removed by the EXIT trap.

### Automatic Backups (`auto`)
- Shell hook: a `brew()` wrapper appended to `~/.zshrc` / `~/.bashrc` /
  `~/.bash_profile` between marker lines, backing up after mutating commands.
- launchd agent `com.github.kyungw00k.brew-sync.watch` with `WatchPaths` on
  Cellar, Caskroom and Taps, plus a daily `StartInterval`.
- Both are removed by `auto off`, by `uninstall.sh`, and by `brew-sync uninstall`.

### Configuration Management
- Config stored in `~/.config/brew-sync/`
- `sudo_minutes` and `quit_wait` are single-value files read by `adopt`
- Last storage preference saved in `last_storage` file
- Profile structure: `backup_dir/profiles/{profile_name}/`
- Migration state tracked in `backup_dir/.migration/migrated`
- Supports both permanent and temporary storage overrides
- Profile metadata in JSON format for extensibility

## Development Notes

- The script is ~4900+ lines of bash with comprehensive error handling
- Profile-based architecture replaces legacy host-based system
- Clean CLI interface with concise output and optional verbose mode
- Safe profile editing system with diff-based change management
- Interactive migration system handles existing user data safely
- Extensive validation and helper functions for maintainability
- Enhanced logging system with emoji-free, color-coded output
- Tests live in `tests/` and run against stubs in a temp directory - they touch
  neither `/Applications` nor Homebrew:
  - `bash tests/adopt_test.sh` - the adoption path, including what is left on disk
    when an install fails halfway through (which `--dry-run` never reaches)
  - `python3 tests/classify_test.py` - the bucket classification and confidence gate
  The suite sources `brew-sync` with `BREW_SYNC_LIB_ONLY=1`, which stops the
  script before its command dispatch so its functions can be called directly.
- Outside `tests/`, testing is done manually with `--dry-run` flags
- Install/uninstall scripts handle Homebrew integration
- Version management through GitHub releases with self-update capability
- All operations support preview mode before execution

### Recent Major Changes

#### Profile Editing System (Latest)
- Added intelligent `profile edit` command with diff-based package management
- Implemented temporary file editing to prevent accidental overwrites
- Created interactive change preview with user confirmation
- Built package-by-package install/uninstall system replacing aggressive cleanup
- Added comprehensive Brewfile parsing and comparison functions

#### CLI Interface Improvements (Latest)
- Removed emoji/unicode characters from all output messages
- Implemented clean, professional CLI interface with color-coding only
- Added global `--verbose` flag support across all commands
- Created concise default output with detailed verbose mode
- Enhanced logging system with proper categorization

#### Profile Migration (Previous)
- Completely refactored from host-based to profile-based backup structure
- Added comprehensive migration system with user choice dialogs
- Removed `--host` and `--merged` options in favor of `--profile`
- Enhanced profile management commands (`list`, `show`, `remove`, `edit`)
- Split large migration functions into focused helper functions
- Added robust profile name validation and error handling
- Updated cleanup system to work with profile directories

## Storage Backends Supported
- iCloud Drive (default on macOS)
- Dropbox, Google Drive, OneDrive
- Git repositories
- Local storage (`~/.brew-sync`)
- USB drives (temporary)
- Custom paths

When working with this codebase, focus on the main `brew-sync` script as it contains all core functionality. The project prioritizes user experience with interactive setup, seamless migration, and comprehensive help systems. The recent profile migration represents a major architectural change that maintains backward compatibility through automatic migration.