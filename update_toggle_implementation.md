# Update Check Toggle Implementation

## Overview

Added a new setting to allow users to toggle the automatic update check on/off.

## Changes

### Settings Model & Repository

- **`SettingsModel`**: Added `checkForUpdates` boolean field (default: `true`).
- **`SettingsRepository`**: Added persistence for `checkForUpdates` using `check_for_updates` key.
- **`SettingsNotifier`**: Added `setCheckForUpdates` method.

### UI Changes

- **`SettingsScreen`**: Added a toggle switch in the "General" section.
  - Title: "Check for Updates"
  - Subtitle: "Automatically check for new versions on startup."

### Logic Updates

- **`UpdateService`**:
  - `checkForUpdates` method now accepts `WidgetRef`.
  - Checks `settings.checkForUpdates` before proceeding with the GitHub API call.
- **`DashboardScreen`**: Updated initialization to pass `ref` to `UpdateService`.

## Verification

- Build successful.
- Settings are saved and loaded correctly.
- Update check is skipped if the toggle is off.
