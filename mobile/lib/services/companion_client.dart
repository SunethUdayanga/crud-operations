import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../models/ide_status.dart';

enum ConnectionPhase { disconnected, connecting, authenticating, ready, error }

class CompanionClient extends ChangeNotifier {
  WebSocketChannel? _channel;
  StreamSubscription? _sub;
  final _uuid = const Uuid();
  final Map<String, Completer<Map<String, dynamic>>> _pending = {};

  ConnectionPhase phase = ConnectionPhase.disconnected;
  String? errorMessage;
  String host = '';
  int port = 8765;
  String pin = '';
  String? token;
  IdeStatus? status;
  final List<CompanionEvent> events = [];

  Future<void> loadSaved() async {
    final prefs = await SharedPreferences.getInstance();
    host = prefs.getString('host') ?? '';
    port = prefs.getInt('port') ?? 8765;
    pin = prefs.getString('pin') ?? '';
    token = prefs.getString('token');
    notifyListeners();
  }

  Future<void> saveConnection({
    required String host,
    required int port,
    required String pin,
  }) async {
    this.host = host.trim();
    this.port = port;
    this.pin = pin.trim();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('host', this.host);
    await prefs.setInt('port', this.port);
    await prefs.setString('pin', this.pin);
    notifyListeners();
  }

  Future<void> connect({
    required String host,
    required int port,
    required String pin,
  }) async {
    await disconnect();
    await saveConnection(host: host, port: port, pin: pin);

    phase = ConnectionPhase.connecting;
    errorMessage = null;
    notifyListeners();

    final uri = Uri(scheme: 'ws', host: host, port: port, path: '/ws');
    try {
      _channel = WebSocketChannel.connect(uri);
      await _channel!.ready;
      phase = ConnectionPhase.authenticating;
      notifyListeners();

      _sub = _channel!.stream.listen(
        _onMessage,
        onError: (Object err) {
          errorMessage = err.toString();
          phase = ConnectionPhase.error;
          notifyListeners();
        },
        onDone: () {
          if (phase != ConnectionPhase.disconnected) {
            phase = ConnectionPhase.disconnected;
            errorMessage ??= 'Connection closed';
            notifyListeners();
          }
        },
      );

      final auth = <String, dynamic>{'type': 'auth'};
      if (token != null && token!.isNotEmpty) {
        auth['token'] = token;
      } else {
        auth['pin'] = pin;
      }
      _send(auth);
    } catch (err) {
      phase = ConnectionPhase.error;
      errorMessage = err.toString();
      notifyListeners();
    }
  }

  Future<void> disconnect({bool notify = true}) async {
    phase = ConnectionPhase.disconnected;
    await _sub?.cancel();
    _sub = null;
    await _channel?.sink.close();
    _channel = null;
    for (final c in _pending.values) {
      if (!c.isCompleted) c.completeError(StateError('disconnected'));
    }
    _pending.clear();
    if (notify) notifyListeners();
  }

  Future<void> refreshStatus() async {
    await _request({'type': 'status.get'});
  }

  Future<void> sendPrompt(String text, {bool submit = true}) async {
    final res = await _request({
      'type': 'prompt.send',
      'text': text,
      'submit': submit,
    });
    if (res['type'] == 'error') {
      throw StateError(res['error']?.toString() ?? 'Prompt failed');
    }
  }

  Future<void> insertAtCursor(String text) async {
    final res = await _request({'type': 'editor.insert', 'text': text});
    if (res['type'] == 'error') {
      throw StateError(res['error']?.toString() ?? 'Insert failed');
    }
  }

  Future<void> runCommand(String command) async {
    final res = await _request({'type': 'command.run', 'command': command});
    if (res['type'] == 'error') {
      throw StateError(res['error']?.toString() ?? 'Command failed');
    }
  }

  void _onMessage(dynamic raw) {
    final Map<String, dynamic> msg =
        jsonDecode(raw as String) as Map<String, dynamic>;
    final id = msg['id'] as String?;
    if (id != null && _pending.containsKey(id)) {
      _pending.remove(id)!.complete(msg);
    }

    switch (msg['type']) {
      case 'auth.ok':
        token = msg['token'] as String?;
        SharedPreferences.getInstance().then((prefs) {
          if (token != null) prefs.setString('token', token!);
        });
        phase = ConnectionPhase.ready;
        _pushEvent('Connected to Cursor');
        notifyListeners();
        break;
      case 'auth.fail':
        phase = ConnectionPhase.error;
        errorMessage = msg['error']?.toString() ?? 'Auth failed';
        token = null;
        SharedPreferences.getInstance().then((p) => p.remove('token'));
        notifyListeners();
        break;
      case 'status':
        final payload = msg['status'];
        if (payload is Map<String, dynamic>) {
          status = IdeStatus.fromJson(payload);
          notifyListeners();
        }
        break;
      case 'event':
        _pushEvent(
          msg['message']?.toString() ?? '',
          level: msg['level']?.toString() ?? 'info',
          at: DateTime.tryParse(msg['at']?.toString() ?? ''),
        );
        notifyListeners();
        break;
      case 'error':
        if (id == null) {
          errorMessage = msg['error']?.toString();
          notifyListeners();
        }
        break;
    }
  }

  void _pushEvent(String message, {String level = 'info', DateTime? at}) {
    if (message.isEmpty) return;
    events.insert(
      0,
      CompanionEvent(level: level, message: message, at: at ?? DateTime.now()),
    );
    if (events.length > 40) {
      events.removeRange(40, events.length);
    }
  }

  void _send(Map<String, dynamic> payload) {
    _channel?.sink.add(jsonEncode(payload));
  }

  Future<Map<String, dynamic>> _request(Map<String, dynamic> payload) async {
    if (phase != ConnectionPhase.ready || _channel == null) {
      throw StateError('Not connected');
    }
    final id = _uuid.v4();
    final completer = Completer<Map<String, dynamic>>();
    _pending[id] = completer;
    _send({...payload, 'id': id});
    return completer.future.timeout(const Duration(seconds: 12));
  }

  @override
  void dispose() {
    // Avoid notifyListeners after dispose (async disconnect races tests).
    unawaited(disconnect(notify: false));
    super.dispose();
  }
}