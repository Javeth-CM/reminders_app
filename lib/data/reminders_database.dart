import 'dart:convert';
import 'dart:io';
import 'dart:ui';

class RemindersDatabaseSnapshot {
  const RemindersDatabaseSnapshot({
    required this.tasks,
    required this.masterFolderList,
    required this.pinnedFolders,
    required this.folderColors,
    required this.deletedFolders,
    required this.selectedTrackerFolders,
    required this.showPriorityFirstByFolder,
    required this.showAwaitingOnlyByFolder,
  });

  final List<Map<String, dynamic>> tasks;
  final List<String> masterFolderList;
  final List<String> pinnedFolders;
  final Map<String, Color> folderColors;
  final List<Map<String, dynamic>> deletedFolders;
  final Set<String> selectedTrackerFolders;
  final Map<String, bool> showPriorityFirstByFolder;
  final Map<String, bool> showAwaitingOnlyByFolder;
}

class RemindersDatabase {
  RemindersDatabase({File? file}) : _providedFile = file;

  static const int _schemaVersion = 1;
  static const String _fileName = 'reminders_database.json';

  final File? _providedFile;
  File? _resolvedFile;

  Future<RemindersDatabaseSnapshot?> load() async {
    final File file = await _getFile();

    if (!await file.exists()) return null;

    try {
      final String rawJson = await file.readAsString();
      final Object? decodedJson = jsonDecode(rawJson);

      if (decodedJson is! Map<String, dynamic>) return null;

      return RemindersDatabaseSnapshot(
        tasks: _decodeMapList(decodedJson['tasks']),
        masterFolderList: _decodeStringList(decodedJson['masterFolderList']),
        pinnedFolders: _decodeStringList(decodedJson['pinnedFolders']),
        folderColors: _decodeColorMap(decodedJson['folderColors']),
        deletedFolders: _decodeMapList(decodedJson['deletedFolders']),
        selectedTrackerFolders: _decodeStringList(
          decodedJson['selectedTrackerFolders'],
        ).toSet(),
        showPriorityFirstByFolder: _decodeBoolMap(
          decodedJson['showPriorityFirstByFolder'],
        ),
        showAwaitingOnlyByFolder: _decodeBoolMap(
          decodedJson['showAwaitingOnlyByFolder'],
        ),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> save(RemindersDatabaseSnapshot snapshot) async {
    final File file = await _getFile();

    final Map<String, dynamic> payload = {
      'schemaVersion': _schemaVersion,
      'updatedAt': DateTime.now(),
      'tasks': snapshot.tasks,
      'masterFolderList': snapshot.masterFolderList,
      'pinnedFolders': snapshot.pinnedFolders,
      'folderColors': snapshot.folderColors,
      'deletedFolders': snapshot.deletedFolders,
      'selectedTrackerFolders': snapshot.selectedTrackerFolders.toList(),
      'showPriorityFirstByFolder': snapshot.showPriorityFirstByFolder,
      'showAwaitingOnlyByFolder': snapshot.showAwaitingOnlyByFolder,
    };

    const JsonEncoder encoder = JsonEncoder.withIndent('  ');
    await file.writeAsString(encoder.convert(_encodeValue(payload)));
  }

  Future<File> _getFile() async {
    if (_providedFile != null) return _providedFile;
    if (_resolvedFile != null) return _resolvedFile!;

    final String? overridePath = Platform.environment['REMINDERS_DB_PATH'];

    if (overridePath != null && overridePath.trim().isNotEmpty) {
      _resolvedFile = File(overridePath.trim());
      await _resolvedFile!.parent.create(recursive: true);
      return _resolvedFile!;
    }

    final Directory directory = await _getDefaultDatabaseDirectory();
    await directory.create(recursive: true);

    _resolvedFile = File(
      '${directory.path}${Platform.pathSeparator}$_fileName',
    );
    return _resolvedFile!;
  }

  Future<Directory> _getDefaultDatabaseDirectory() async {
    if (Platform.isMacOS) {
      final String? home = Platform.environment['HOME'];
      if (home != null && home.isNotEmpty) {
        return Directory('$home/Library/Application Support/reminders_flutter');
      }
    }

    if (Platform.isWindows) {
      final String? appData = Platform.environment['APPDATA'];
      if (appData != null && appData.isNotEmpty) {
        return Directory('$appData\\reminders_flutter');
      }
    }

    if (Platform.isLinux) {
      final String? xdgDataHome = Platform.environment['XDG_DATA_HOME'];
      final String? home = Platform.environment['HOME'];

      if (xdgDataHome != null && xdgDataHome.isNotEmpty) {
        return Directory('$xdgDataHome/reminders_flutter');
      }

      if (home != null && home.isNotEmpty) {
        return Directory('$home/.local/share/reminders_flutter');
      }
    }

    return Directory(
      '${Directory.systemTemp.path}${Platform.pathSeparator}reminders_flutter',
    );
  }

  Object? _encodeValue(Object? value) {
    if (value == null) return null;

    if (value is DateTime) {
      return {'__type': 'DateTime', 'value': value.toIso8601String()};
    }

    if (value is Color) {
      return {'__type': 'Color', 'value': value.toARGB32()};
    }

    if (value is List) {
      return value.map(_encodeValue).toList();
    }

    if (value is Set) {
      return value.map(_encodeValue).toList();
    }

    if (value is Map) {
      return value.map((key, entryValue) {
        return MapEntry(key.toString(), _encodeValue(entryValue));
      });
    }

    return value;
  }

  Object? _decodeValue(Object? value) {
    if (value is List) {
      return value.map(_decodeValue).toList();
    }

    if (value is Map) {
      final Map<String, dynamic> decodedMap = value.map((key, entryValue) {
        return MapEntry(key.toString(), _decodeValue(entryValue));
      });

      if (decodedMap['__type'] == 'DateTime') {
        final Object? rawValue = decodedMap['value'];
        if (rawValue is String) {
          return DateTime.tryParse(rawValue);
        }
      }

      if (decodedMap['__type'] == 'Color') {
        final Object? rawValue = decodedMap['value'];
        if (rawValue is int) {
          return Color(rawValue);
        }
      }

      return decodedMap;
    }

    return value;
  }

  List<Map<String, dynamic>> _decodeMapList(Object? value) {
    final Object? decodedValue = _decodeValue(value);

    if (decodedValue is! List) return <Map<String, dynamic>>[];

    return decodedValue
        .whereType<Map>()
        .map((entry) => Map<String, dynamic>.from(entry))
        .toList();
  }

  List<String> _decodeStringList(Object? value) {
    final Object? decodedValue = _decodeValue(value);

    if (decodedValue is! List) return <String>[];

    return decodedValue.map((entry) => entry.toString()).toList();
  }

  Map<String, Color> _decodeColorMap(Object? value) {
    final Object? decodedValue = _decodeValue(value);

    if (decodedValue is! Map) return <String, Color>{};

    final Map<String, Color> colorMap = {};

    decodedValue.forEach((key, entryValue) {
      if (entryValue is Color) {
        colorMap[key.toString()] = entryValue;
      }
    });

    return colorMap;
  }

  Map<String, bool> _decodeBoolMap(Object? value) {
    final Object? decodedValue = _decodeValue(value);

    if (decodedValue is! Map) return <String, bool>{};

    final Map<String, bool> boolMap = {};

    decodedValue.forEach((key, entryValue) {
      if (entryValue is bool) {
        boolMap[key.toString()] = entryValue;
      }
    });

    return boolMap;
  }
}
