class IdeStatus {
  const IdeStatus({
    required this.connected,
    this.workspaceName,
    this.workspacePath,
    this.activeFile,
    this.languageId,
    this.selectionPreview,
    required this.dirtyCount,
    required this.openEditors,
    this.gitBranch,
    required this.laptopName,
    required this.port,
    required this.lanAddresses,
    required this.updatedAt,
  });

  final bool connected;
  final String? workspaceName;
  final String? workspacePath;
  final String? activeFile;
  final String? languageId;
  final String? selectionPreview;
  final int dirtyCount;
  final int openEditors;
  final String? gitBranch;
  final String laptopName;
  final int port;
  final List<String> lanAddresses;
  final DateTime updatedAt;

  factory IdeStatus.fromJson(Map<String, dynamic> json) {
    return IdeStatus(
      connected: json['connected'] as bool? ?? true,
      workspaceName: json['workspaceName'] as String?,
      workspacePath: json['workspacePath'] as String?,
      activeFile: json['activeFile'] as String?,
      languageId: json['languageId'] as String?,
      selectionPreview: json['selectionPreview'] as String?,
      dirtyCount: json['dirtyCount'] as int? ?? 0,
      openEditors: json['openEditors'] as int? ?? 0,
      gitBranch: json['gitBranch'] as String?,
      laptopName: json['laptopName'] as String? ?? 'laptop',
      port: json['port'] as int? ?? 8765,
      lanAddresses: (json['lanAddresses'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }

  String get activeFileName {
    final path = activeFile;
    if (path == null || path.isEmpty) return 'No file open';
    final parts = path.split(RegExp(r'[\\/]'));
    return parts.isEmpty ? path : parts.last;
  }
}

class CompanionEvent {
  const CompanionEvent({
    required this.level,
    required this.message,
    required this.at,
  });

  final String level;
  final String message;
  final DateTime at;

  factory CompanionEvent.fromJson(Map<String, dynamic> json) {
    return CompanionEvent(
      level: json['level'] as String? ?? 'info',
      message: json['message'] as String? ?? '',
      at: DateTime.tryParse(json['at'] as String? ?? '') ?? DateTime.now(),
    );
  }
}