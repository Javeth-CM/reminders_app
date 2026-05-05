# Reminders

Reminders is a macOS Flutter app for organizing tasks by folders, tracking completion activity, and visualizing upcoming work in a weekly calendar.

## Features

- Create, edit, complete, restore, and delete reminders.
- Organize reminders with folders and custom folder colors.
- Pin, rename, reorder, and delete folders.
- Move deleted reminders and deleted folders to Trash, with restore support.
- Track completed reminders, including repeat completion history.
- Filter reminder lists by priority, awaiting completion, and subfolder visibility.
- View productivity summaries and folder-based tracker charts.
- Use a weekly calendar heatmap grouped by day and hour.
- Support due dates, due times, priority flags, and repeat schedules.
- Persist local app data in a JSON-backed database on the user's machine.

## Local Database

The app stores reminders, folders, completed items, deleted items, repeat history, folder colors, and tracker selections locally.

On macOS, sandboxed app data is stored under the app container, for example:

```bash
~/Library/Containers/com.javethcalvomolina.reminders/Data/Library/Application Support/reminders_flutter/reminders_database.json
```

During development, you can override the database path:

```bash
REMINDERS_DB_PATH=/tmp/reminders_test_db.json flutter run -d macos
```

## Development

Requirements:

- Flutter SDK
- Xcode
- macOS desktop support enabled in Flutter

Run the app:

```bash
flutter run -d macos
```

Analyze:

```bash
flutter analyze
```

Build a release app:

```bash
flutter build macos --release
```

The built app is generated at:

```bash
build/macos/Build/Products/Release/Reminders.app
```

## GitHub Release

To package the app for GitHub:

```bash
ditto -c -k --sequesterRsrc --keepParent \
  build/macos/Build/Products/Release/Reminders.app \
  Reminders-v1.0.0-macos.zip
```

Upload the zip file to a GitHub Release.

## Homebrew Distribution

Homebrew installation for end users requires a public GitHub release asset and a Homebrew cask. A cask template is included at:

```bash
packaging/homebrew/reminders.rb
```

After uploading the release zip to GitHub, update the cask URL and SHA-256.
