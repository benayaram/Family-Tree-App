import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app_badge_plus/app_badge_plus.dart';
import '../services/api_service.dart';

class ChatProvider with ChangeNotifier {
  List<dynamic> _messages = [];
  List<dynamic> _directMessages = [];
  List<dynamic> _familyUsers = [];
  String? _activeRecipientId;
  bool _isLoading = false;
  String? _errorMessage;

  // Real-time SSE Connection
  http.Client? _sseClient;
  StreamSubscription? _sseSubscription;
  bool _isListening = false;
  String? _currentFamilyId;
  String? _currentUserId;

  // DM messages store to track unread counts across all users
  final Map<String, List<dynamic>> _dmMessagesByUser = {};

  // Unread badge counts state
  int _unreadGroupCount = 0;
  Map<String, int> _unreadDms = {};
  String? _groupLastReadTime;
  Map<String, String> _dmLastReadTimes = {};

  List<dynamic> get messages => _messages;
  List<dynamic> get directMessages => _directMessages;
  List<dynamic> get familyUsers => _familyUsers;
  String? get activeRecipientId => _activeRecipientId;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  // Getters for unread counts
  int get unreadGroupCount => _unreadGroupCount;
  int get totalUnreadDmCount => _unreadDms.values.fold(0, (sum, val) => sum + val);
  int get totalUnreadCount => _unreadGroupCount + totalUnreadDmCount;

  int getUnreadDmCountForUser(String userId) {
    return _unreadDms[userId] ?? 0;
  }

  ChatProvider();

  // --- Initialize Chat and Unread Counts ---
  Future<void> initChat(String familyId, String currentUserId) async {
    _currentFamilyId = familyId;
    _currentUserId = currentUserId;
    await loadLastReadTimes();
    await fetchMessages();
    await fetchFamilyUsers();

    // Fetch message history for all family users to calculate unread DM counts accurately
    for (var user in _familyUsers) {
      final uId = user['_id'];
      try {
        final dms = await ApiService.getDirectMessages(uId);
        _dmMessagesByUser[uId] = dms;
      } catch (e) {
        debugPrint('Error loading DMs for user $uId: $e');
      }
    }

    _recalculateUnreadCounts();
    startSseListener(familyId);
  }

  Future<void> fetchMessages() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _messages = await ApiService.getChatMessages();
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> fetchFamilyUsers() async {
    try {
      _familyUsers = await ApiService.getFamilyUsers();
      notifyListeners();
    } catch (e) {
      debugPrint('Fetch family users error: $e');
    }
  }

  // --- Load and Save last read times using SharedPreferences ---
  Future<void> loadLastReadTimes() async {
    final prefs = await SharedPreferences.getInstance();
    _groupLastReadTime = prefs.getString('group_last_read_time');
    final dmTimesJson = prefs.getString('dm_last_read_times');
    if (dmTimesJson != null) {
      try {
        _dmLastReadTimes = Map<String, String>.from(jsonDecode(dmTimesJson));
      } catch (_) {
        _dmLastReadTimes = {};
      }
    } else {
      _dmLastReadTimes = {};
    }
  }

  void _recalculateUnreadCounts() {
    _unreadGroupCount = 0;
    _unreadDms = {};

    final groupReadDT = _groupLastReadTime != null ? DateTime.parse(_groupLastReadTime!) : null;
    for (var m in _messages) {
      if (m['senderId'] == _currentUserId) continue;
      final msgTime = DateTime.parse(m['createdAt']);
      if (groupReadDT == null || msgTime.isAfter(groupReadDT)) {
        _unreadGroupCount++;
      }
    }

    _dmMessagesByUser.forEach((userId, dms) {
      final lastReadStr = _dmLastReadTimes[userId];
      final lastReadDT = lastReadStr != null ? DateTime.parse(lastReadStr) : null;
      int count = 0;
      for (var m in dms) {
        if (m['senderId'] == _currentUserId) continue;
        final msgTime = DateTime.parse(m['createdAt']);
        if (lastReadDT == null || msgTime.isAfter(lastReadDT)) {
          count++;
        }
      }
      if (count > 0) {
        _unreadDms[userId] = count;
      }
    });

    notifyListeners();
    _syncToAppLauncherBadge();
  }

  Future<void> markGroupChatAsRead() async {
    _groupLastReadTime = DateTime.now().toIso8601String();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('group_last_read_time', _groupLastReadTime!);
    _recalculateUnreadCounts();
  }

  Future<void> markDmAsRead(String userId) async {
    _dmLastReadTimes[userId] = DateTime.now().toIso8601String();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('dm_last_read_times', jsonEncode(_dmLastReadTimes));
    _recalculateUnreadCounts();
  }

  Future<void> _syncToAppLauncherBadge() async {
    try {
      final count = totalUnreadCount;
      if (count > 0) {
        await AppBadgePlus.updateBadge(count);
      } else {
        await AppBadgePlus.updateBadge(0);
      }
    } catch (e) {
      debugPrint('AppBadgePlus error ignored on unsupported device: $e');
    }
  }

  // --- Real-time SSE Connection ---
  void startSseListener(String familyId) {
    if (_isListening) {
      stopSseListener();
    }

    _isListening = true;
    _sseClient = http.Client();

    final request = http.Request(
      'GET',
      Uri.parse('${ApiService.baseUrl}/chat/stream'),
    );
    request.headers.addAll(ApiService.headers);

    _sseClient!
        .send(request)
        .then((response) {
          if (response.statusCode == 200) {
            _sseSubscription = response.stream
                .toStringStream()
                .transform(const LineSplitter())
                .listen(
                  (line) {
                    if (line.startsWith('data: ')) {
                      final dataStr = line.substring(6).trim();
                      if (dataStr.isNotEmpty) {
                        try {
                          final message = jsonDecode(dataStr);
                          if (message['type'] != 'connected') {
                            if (message['isDirect'] == true) {
                              final otherId =
                                  message['senderId'] == _currentUserId
                                  ? message['recipientId']
                                  : message['senderId'];
                              
                              if (!_dmMessagesByUser.containsKey(otherId)) {
                                _dmMessagesByUser[otherId] = [];
                              }
                              final exists = _dmMessagesByUser[otherId]!.any(
                                (m) => m['_id'] == message['_id'],
                              );
                              if (!exists) {
                                _dmMessagesByUser[otherId]!.add(message);
                              }

                              if (otherId == _activeRecipientId) {
                                final existsDM = _directMessages.any(
                                  (m) => m['_id'] == message['_id'],
                                );
                                if (!existsDM) {
                                  _directMessages.add(message);
                                }
                                markDmAsRead(otherId);
                              } else {
                                _recalculateUnreadCounts();
                              }
                            } else {
                              final exists = _messages.any(
                                (m) => m['_id'] == message['_id'],
                              );
                              if (!exists) {
                                _messages.add(message);
                              }
                              if (_activeRecipientId == null) {
                                // We are currently on Group Chat
                                markGroupChatAsRead();
                              } else {
                                _recalculateUnreadCounts();
                              }
                            }
                          }
                        } catch (e) {
                          debugPrint('Error parsing SSE event: $e');
                        }
                      }
                    }
                  },
                  onError: (err) {
                    debugPrint('SSE Subscription Error: $err');
                    _reconnectSse(familyId);
                  },
                  onDone: () {
                    debugPrint('SSE Subscription Done');
                    _reconnectSse(familyId);
                  },
                );
          } else {
            debugPrint('SSE Connection returned status: ${response.statusCode}');
            _reconnectSse(familyId);
          }
        })
        .catchError((err) {
          debugPrint('SSE Connection Error: $err');
          _reconnectSse(familyId);
        });
  }

  void _reconnectSse(String familyId) {
    if (!_isListening || _currentFamilyId != familyId) return;

    if (_sseSubscription != null) _sseSubscription!.cancel();
    if (_sseClient != null) _sseClient!.close();

    Future.delayed(const Duration(seconds: 5), () {
      if (_isListening && _currentFamilyId == familyId) {
        startSseListener(familyId);
      }
    });
  }

  void stopSseListener() {
    _isListening = false;
    _currentFamilyId = null;
    if (_sseSubscription != null) {
      _sseSubscription!.cancel();
      _sseSubscription = null;
    }
    if (_sseClient != null) {
      _sseClient!.close();
      _sseClient = null;
    }
  }

  // --- Send Messages ---
  Future<void> sendTextMessage(String content) async {
    try {
      final msg = await ApiService.sendTextMessage(content);
      final exists = _messages.any((m) => m['_id'] == msg['_id']);
      if (!exists) {
        _messages.add(msg);
      }
      await markGroupChatAsRead();
    } catch (e) {
      _errorMessage = e.toString();
      rethrow;
    }
  }

  Future<void> sendImageMessage(String url) async {
    try {
      final msg = await ApiService.sendTextMessage(url, type: 'image');
      final exists = _messages.any((m) => m['_id'] == msg['_id']);
      if (!exists) {
        _messages.add(msg);
      }
      await markGroupChatAsRead();
      notifyListeners();
    } catch (e) {
      _errorMessage = e.toString();
      rethrow;
    }
  }

  // --- Direct Messaging Helpers ---
  Future<void> fetchDirectMessages(String recipientId) async {
    _isLoading = true;
    _errorMessage = null;
    _activeRecipientId = recipientId;
    notifyListeners();

    try {
      _directMessages = await ApiService.getDirectMessages(recipientId);
      _dmMessagesByUser[recipientId] = _directMessages;
      await markDmAsRead(recipientId);
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> sendDirectTextMessage(String content) async {
    if (_activeRecipientId == null) return;
    try {
      final msg = await ApiService.sendDirectTextMessage(
        _activeRecipientId!,
        content,
      );
      final exists = _directMessages.any((m) => m['_id'] == msg['_id']);
      if (!exists) {
        _directMessages.add(msg);
      }
      if (!_dmMessagesByUser.containsKey(_activeRecipientId!)) {
        _dmMessagesByUser[_activeRecipientId!] = [];
      }
      final existsStore = _dmMessagesByUser[_activeRecipientId!]!.any((m) => m['_id'] == msg['_id']);
      if (!existsStore) {
        _dmMessagesByUser[_activeRecipientId!]!.add(msg);
      }
      await markDmAsRead(_activeRecipientId!);
    } catch (e) {
      _errorMessage = e.toString();
      rethrow;
    }
  }

  Future<void> sendDirectImageMessage(String recipientId, String url) async {
    try {
      final msg = await ApiService.sendDirectTextMessage(recipientId, url, type: 'image');
      final exists = _directMessages.any((m) => m['_id'] == msg['_id']);
      if (!exists) {
        _directMessages.add(msg);
      }
      if (!_dmMessagesByUser.containsKey(recipientId)) {
        _dmMessagesByUser[recipientId] = [];
      }
      final existsStore = _dmMessagesByUser[recipientId]!.any((m) => m['_id'] == msg['_id']);
      if (!existsStore) {
        _dmMessagesByUser[recipientId]!.add(msg);
      }
      await markDmAsRead(recipientId);
      notifyListeners();
    } catch (e) {
      _errorMessage = e.toString();
      rethrow;
    }
  }

  void clearActiveRecipient() {
    _activeRecipientId = null;
    _directMessages = [];
    notifyListeners();
  }

  @override
  void dispose() {
    stopSseListener();
    super.dispose();
  }
}
