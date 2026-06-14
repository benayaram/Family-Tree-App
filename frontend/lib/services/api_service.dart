import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApiService {
  // Configurable base URL: default to localhost for desktop/web development.
  // Note: For Android emulators, you might want to use http://10.0.2.2:5000/api.
  static String baseUrl = 'http://192.168.1.118:5000/api';
  static String? _token;

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString('auth_token');
  }

  static String? get token => _token;

  static Future<void> setToken(String? token) async {
    _token = token;
    final prefs = await SharedPreferences.getInstance();
    if (token != null) {
      await prefs.setString('auth_token', token);
    } else {
      await prefs.remove('auth_token');
    }
  }

  static Map<String, String> get headers {
    final headersMap = {'Content-Type': 'application/json'};
    if (_token != null) {
      headersMap['Authorization'] = 'Bearer $_token';
    }
    return headersMap;
  }

  // --- Auth API ---

  static Future<void> saveFcmToken(String fcmToken) async {
    final response = await http.post(
      Uri.parse('$baseUrl/auth/fcm-token'),
      headers: headers,
      body: jsonEncode({'fcmToken': fcmToken}),
    );
    if (response.statusCode != 200) {
      throw Exception('Failed to save FCM token: ${response.statusCode}');
    }
  }

  static Future<List<dynamic>> getUnlinkedProfiles(String familyId) async {
    final response = await http.get(
      Uri.parse('$baseUrl/auth/unlinked-profiles/${familyId.trim()}'),
      headers: {'Content-Type': 'application/json'},
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception('Failed to load unlinked profiles');
    }
  }

  static Future<Map<String, dynamic>> verifyFamilyAndPasscode(
    String familyId,
    String passcode,
  ) async {
    final response = await http.post(
      Uri.parse('$baseUrl/auth/verify-family'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'familyId': familyId, 'passcode': passcode}),
    );
    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      final errorMsg =
          jsonDecode(response.body)['msg'] ?? 'Verification failed';
      throw Exception(errorMsg);
    }
  }

  static Future<Map<String, dynamic>> getFamilyInfo() async {
    final response = await http.get(
      Uri.parse('$baseUrl/auth/family-info'),
      headers: headers,
    );
    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception('Failed to load family information');
    }
  }

  static Future<Map<String, dynamic>> updateFamilyPasscode(
    String passcode,
  ) async {
    final response = await http.put(
      Uri.parse('$baseUrl/auth/family-passcode'),
      headers: headers,
      body: jsonEncode({'passcode': passcode}),
    );
    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      final errorMsg =
          jsonDecode(response.body)['msg'] ?? 'Failed to update passcode';
      throw Exception(errorMsg);
    }
  }

  static Future<Map<String, dynamic>> register(
    String name,
    String email,
    String password, {
    String? familyId,
    String? profileId,
    String? inviteCode,
    String? passcode,
  }) async {
    final body = {'name': name, 'email': email, 'password': password};
    if (familyId != null && familyId.isNotEmpty) {
      body['familyId'] = familyId;
    }
    if (profileId != null && profileId.isNotEmpty) {
      body['profileId'] = profileId;
    }
    if (inviteCode != null && inviteCode.isNotEmpty) {
      body['inviteCode'] = inviteCode;
    }
    if (passcode != null && passcode.isNotEmpty) {
      body['passcode'] = passcode;
    }

    final response = await http.post(
      Uri.parse('$baseUrl/auth/register'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );

    final data = Map<String, dynamic>.from(
      _parseResponse(response, 'Registration failed'),
    );
    await setToken(data['token']);
    return data;
  }

  static Future<Map<String, dynamic>> login(
    String email,
    String password,
  ) async {
    final response = await http.post(
      Uri.parse('$baseUrl/auth/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email, 'password': password}),
    );

    final data = Map<String, dynamic>.from(
      _parseResponse(response, 'Login failed'),
    );
    await setToken(data['token']);
    return data;
  }

  static Future<Map<String, dynamic>> getMe() async {
    final response = await http.get(
      Uri.parse('$baseUrl/auth/me'),
      headers: headers,
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception('Failed to load user info');
    }
  }

  // --- Profiles API ---

  static Future<List<dynamic>> getProfiles() async {
    final response = await http.get(
      Uri.parse('$baseUrl/profiles'),
      headers: headers,
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception('Failed to load profiles');
    }
  }

  static Future<Map<String, dynamic>> createProfile(
    Map<String, dynamic> profileData,
  ) async {
    final response = await http.post(
      Uri.parse('$baseUrl/profiles'),
      headers: headers,
      body: jsonEncode(profileData),
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception('Failed to create profile');
    }
  }

  static Future<Map<String, dynamic>> updateProfile(
    String id,
    Map<String, dynamic> profileData,
  ) async {
    final response = await http.put(
      Uri.parse('$baseUrl/profiles/$id'),
      headers: headers,
      body: jsonEncode(profileData),
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception('Failed to update profile');
    }
  }

  static Future<Map<String, dynamic>> updateInviteCode(
    String profileId,
    String inviteCode,
  ) async {
    final response = await http.put(
      Uri.parse('$baseUrl/profiles/$profileId/invite-code'),
      headers: headers,
      body: jsonEncode({'inviteCode': inviteCode}),
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      final data = jsonDecode(response.body);
      throw Exception(data['msg'] ?? 'Failed to update invite code');
    }
  }

  static Future<void> deleteProfile(String id) async {
    final response = await http.delete(
      Uri.parse('$baseUrl/profiles/$id'),
      headers: headers,
    );

    if (response.statusCode != 200) {
      final data = jsonDecode(response.body);
      throw Exception(data['msg'] ?? 'Failed to delete profile');
    }
  }

  // --- Relationships API ---

  static Future<List<dynamic>> getRelationships() async {
    final response = await http.get(
      Uri.parse('$baseUrl/relationships'),
      headers: headers,
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception('Failed to load relationships');
    }
  }

  static Future<Map<String, dynamic>> createRelationship(
    String sourceId,
    String targetId,
    String relationType,
  ) async {
    final response = await http.post(
      Uri.parse('$baseUrl/relationships'),
      headers: headers,
      body: jsonEncode({
        'sourceId': sourceId,
        'targetId': targetId,
        'relationType': relationType,
      }),
    );

    return Map<String, dynamic>.from(
      _parseResponse(response, 'Failed to create relationship'),
    );
  }

  static Future<void> deleteRelationship(String id) async {
    final response = await http.delete(
      Uri.parse('$baseUrl/relationships/$id'),
      headers: headers,
    );

    if (response.statusCode != 200) {
      throw Exception('Failed to delete relationship');
    }
  }

  // --- Notes (Memories) API ---

  static Future<List<dynamic>> getNotes(String profileId) async {
    final response = await http.get(
      Uri.parse('$baseUrl/notes/profile/$profileId'),
      headers: headers,
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception('Failed to load notes');
    }
  }

  static Future<Map<String, dynamic>> createNote(
    String profileId,
    String content,
  ) async {
    final response = await http.post(
      Uri.parse('$baseUrl/notes'),
      headers: headers,
      body: jsonEncode({'profileId': profileId, 'content': content}),
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception('Failed to save memory note');
    }
  }

  static Future<void> deleteNote(String id) async {
    final response = await http.delete(
      Uri.parse('$baseUrl/notes/$id'),
      headers: headers,
    );

    if (response.statusCode != 200) {
      throw Exception('Failed to delete note');
    }
  }

  // --- Documents API ---

  static Future<List<dynamic>> getDocuments(String profileId) async {
    final response = await http.get(
      Uri.parse('$baseUrl/documents/profile/$profileId'),
      headers: headers,
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception('Failed to load documents');
    }
  }

  static Future<Map<String, dynamic>> saveDocumentMetadata(
    String profileId,
    String fileUrl,
    String title,
    String mimeType,
  ) async {
    final response = await http.post(
      Uri.parse('$baseUrl/documents'),
      headers: headers,
      body: jsonEncode({
        'profileId': profileId,
        'cloudinaryUrl': fileUrl,
        'title': title,
        'type': mimeType,
      }),
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception('Failed to save document metadata');
    }
  }

  static Future<void> deleteDocument(String id) async {
    final response = await http.delete(
      Uri.parse('$baseUrl/documents/$id'),
      headers: headers,
    );

    if (response.statusCode != 200) {
      throw Exception('Failed to delete document');
    }
  }

  // --- Upload File API (Multer Multipart request) ---

  static Future<Map<String, dynamic>> uploadFile(
    String filePath,
    String fileName,
  ) async {
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/documents/upload'),
    );
    request.headers.addAll({'Authorization': 'Bearer $_token'});
    request.files.add(
      await http.MultipartFile.fromPath('file', filePath, filename: fileName),
    );

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception('File upload failed');
    }
  }

  // --- Chat API ---

  static Future<List<dynamic>> getChatMessages() async {
    final response = await http.get(
      Uri.parse('$baseUrl/chat'),
      headers: headers,
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception('Failed to load chat history');
    }
  }

  static Future<Map<String, dynamic>> sendTextMessage(String content, {String? type}) async {
    final response = await http.post(
      Uri.parse('$baseUrl/chat'),
      headers: headers,
      body: jsonEncode({
        'content': content,
        'type': type ?? 'text',
      }),
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception('Failed to send message');
    }
  }

  static Future<Map<String, dynamic>> sendVoiceMessage(
    String audioFilePath,
    int durationSeconds,
  ) async {
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/chat/voice'),
    );
    request.headers.addAll({'Authorization': 'Bearer $_token'});
    request.fields['duration'] = durationSeconds.toString();
    request.files.add(
      await http.MultipartFile.fromPath(
        'file',
        audioFilePath,
        filename: 'voice_note_${DateTime.now().millisecondsSinceEpoch}.m4a',
      ),
    );

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception('Voice note upload failed');
    }
  }

  // --- Direct Messaging API ---

  static Future<List<dynamic>> getFamilyUsers() async {
    final response = await http.get(
      Uri.parse('$baseUrl/chat/users'),
      headers: headers,
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception('Failed to load family users');
    }
  }

  static Future<List<dynamic>> getDirectMessages(String recipientId) async {
    final response = await http.get(
      Uri.parse('$baseUrl/chat/direct/$recipientId'),
      headers: headers,
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception('Failed to load direct messages');
    }
  }

  static Future<Map<String, dynamic>> sendDirectTextMessage(
    String recipientId,
    String content, {
    String? type,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/chat'),
      headers: headers,
      body: jsonEncode({
        'content': content,
        'isDirect': true,
        'recipientId': recipientId,
        'type': type ?? 'text',
      }),
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception('Failed to send direct message');
    }
  }

  static Future<Map<String, dynamic>> sendDirectVoiceMessage(
    String recipientId,
    String audioFilePath,
    int durationSeconds,
  ) async {
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/chat/voice'),
    );
    request.headers.addAll({'Authorization': 'Bearer $_token'});
    request.fields['duration'] = durationSeconds.toString();
    request.fields['isDirect'] = 'true';
    request.fields['recipientId'] = recipientId;
    request.files.add(
      await http.MultipartFile.fromPath(
        'file',
        audioFilePath,
        filename: 'voice_note_${DateTime.now().millisecondsSinceEpoch}.m4a',
      ),
    );

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception('Direct voice note upload failed');
    }
  }

  static Future<Map<String, dynamic>> toggleAdmin() async {
    final response = await http.post(
      Uri.parse('$baseUrl/auth/toggle-admin'),
      headers: headers,
    );

    return Map<String, dynamic>.from(
      _parseResponse(response, 'Failed to toggle admin status'),
    );
  }

  static String resolveUrl(String url) {
    if (url.isEmpty) return '';
    if (url.startsWith('http://') || url.startsWith('https://')) {
      return url;
    }
    if (url.startsWith('/') || url.startsWith('uploads/')) {
      final serverRoot = baseUrl.replaceAll('/api', '');
      if (url.startsWith('/')) {
        return '$serverRoot$url';
      }
      return '$serverRoot/$url';
    }
    return url;
  }

  static String transformCloudinaryUrl(
    String url, {
    bool isAvatar = false,
    double? width,
    double? height,
  }) {
    final resolved = resolveUrl(url);
    if (resolved.isEmpty) return '';
    if (!resolved.contains('res.cloudinary.com')) return resolved;

    if (resolved.contains('/upload/')) {
      String transformation = '';
      if (isAvatar) {
        transformation = 'w_100,h_100,c_thumb,g_face,f_auto,q_auto';
      } else {
        final w = width != null ? width.toInt() : 800;
        transformation = 'w_$w,c_limit,f_auto,q_auto';
      }
      return resolved.replaceFirst('/upload/', '/upload/$transformation/');
    }
    return resolved;
  }

  // --- Edits (Correction Queue) API ---

  static Future<Map<String, dynamic>> submitCorrection(
    String profileId,
    String correctionText,
  ) async {
    final response = await http.post(
      Uri.parse('$baseUrl/edits'),
      headers: headers,
      body: jsonEncode({
        'profileId': profileId,
        'correctionText': correctionText,
      }),
    );

    return Map<String, dynamic>.from(
      _parseResponse(response, 'Failed to submit correction'),
    );
  }

  static Future<List<dynamic>> getPendingCorrections() async {
    final response = await http.get(
      Uri.parse('$baseUrl/edits'),
      headers: headers,
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception('Failed to load correction queue');
    }
  }

  static Future<void> resolveCorrection(String id) async {
    final response = await http.put(
      Uri.parse('$baseUrl/edits/$id/resolve'),
      headers: headers,
    );

    if (response.statusCode != 200) {
      throw Exception('Failed to resolve correction');
    }
  }

  static dynamic _parseResponse(
    http.Response response,
    String defaultErrorMsg,
  ) {
    if (response.statusCode == 200) {
      try {
        return jsonDecode(response.body);
      } catch (e) {
        throw Exception('Invalid JSON response from server: $e');
      }
    } else {
      String errMsg = defaultErrorMsg;
      try {
        final data = jsonDecode(response.body);
        errMsg = data['msg'] ?? data['message'] ?? errMsg;
      } catch (_) {
        if (response.body.isNotEmpty) {
          errMsg = response.body;
        }
      }
      throw Exception(errMsg);
    }
  }
}
