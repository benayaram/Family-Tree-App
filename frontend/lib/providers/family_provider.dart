import 'package:flutter/material.dart';
import '../services/api_service.dart';

class FamilyProvider with ChangeNotifier {
  List<dynamic> _profiles = [];
  List<dynamic> _relationships = [];
  final Map<String, List<dynamic>> _profileNotes = {};
  final Map<String, List<dynamic>> _profileDocuments = {};
  List<dynamic> _pendingCorrections = [];

  bool _isLoading = false;
  String? _errorMessage;
  String? _selectedProfileId;

  List<dynamic> get profiles => _profiles;
  List<dynamic> get relationships => _relationships;
  List<dynamic> get pendingCorrections => _pendingCorrections;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String? get selectedProfileId => _selectedProfileId;

  dynamic get selectedProfile {
    if (_selectedProfileId == null) return null;
    return _profiles.firstWhere(
      (p) => p['_id'] == _selectedProfileId,
      orElse: () => null,
    );
  }

  void selectProfile(String? id) {
    _selectedProfileId = id;
    notifyListeners();
    if (id != null) {
      fetchNotesAndDocsForProfile(id);
    }
  }

  // --- Fetch All Data ---
  Future<void> fetchData() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _profiles = await ApiService.getProfiles();
      _relationships = await ApiService.getRelationships();

      // If no profile is selected yet, default to the oldest or first created profile
      if (_profiles.isNotEmpty && _selectedProfileId == null) {
        _selectedProfileId =
            _profiles.last['_id']; // oldest profile is usually the root
      }
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // --- Profile CRUD Operations ---
  Future<dynamic> addProfile({
    required String name,
    required String bio,
    required String gender,
    String? birthDate,
    String? deathDate,
    String? photoUrl,
  }) async {
    _isLoading = true;
    notifyListeners();
    try {
      final newProfile = await ApiService.createProfile({
        'name': name,
        'bio': bio,
        'gender': gender,
        'birthDate': birthDate,
        'deathDate': deathDate,
        'cloudinaryPhotoUrl': photoUrl ?? '',
      });
      _profiles.add(newProfile);
      notifyListeners();
      return newProfile;
    } catch (e) {
      _errorMessage = e.toString();
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> updateProfile(String id, Map<String, dynamic> data) async {
    _isLoading = true;
    notifyListeners();
    try {
      final updated = await ApiService.updateProfile(id, data);
      final index = _profiles.indexWhere((p) => p['_id'] == id);
      if (index != -1) {
        _profiles[index] = updated;
      }
      notifyListeners();
    } catch (e) {
      _errorMessage = e.toString();
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> deleteProfile(String id) async {
    _isLoading = true;
    notifyListeners();
    try {
      await ApiService.deleteProfile(id);
      _profiles.removeWhere((p) => p['_id'] == id);
      _relationships.removeWhere(
        (r) => r['sourceId'] == id || r['targetId'] == id,
      );
      if (_selectedProfileId == id) {
        _selectedProfileId = _profiles.isNotEmpty
            ? _profiles.first['_id']
            : null;
      }
      notifyListeners();
    } catch (e) {
      _errorMessage = e.toString();
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // --- Relationship Management ---
  Future<void> addRelationship(
    String sourceId,
    String targetId,
    String type,
  ) async {
    _isLoading = true;
    notifyListeners();
    try {
      final newRel = await ApiService.createRelationship(
        sourceId,
        targetId,
        type,
      );
      _relationships.add(newRel);
      notifyListeners();
    } catch (e) {
      _errorMessage = e.toString();
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> removeRelationship(String id) async {
    _isLoading = true;
    notifyListeners();
    try {
      await ApiService.deleteRelationship(id);
      _relationships.removeWhere((r) => r['_id'] == id);
      notifyListeners();
    } catch (e) {
      _errorMessage = e.toString();
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // --- Notes & Documents (Specific to Selected Profile) ---
  List<dynamic> getNotesForProfile(String profileId) =>
      _profileNotes[profileId] ?? [];
  List<dynamic> getDocumentsForProfile(String profileId) =>
      _profileDocuments[profileId] ?? [];

  Future<void> fetchNotesAndDocsForProfile(String profileId) async {
    try {
      final notes = await ApiService.getNotes(profileId);
      final docs = await ApiService.getDocuments(profileId);
      _profileNotes[profileId] = notes;
      _profileDocuments[profileId] = docs;
      notifyListeners();
    } catch (e) {
      debugPrint('Error loading notes/docs: $e');
    }
  }

  Future<void> addNote(String profileId, String content) async {
    try {
      final note = await ApiService.createNote(profileId, content);
      if (!_profileNotes.containsKey(profileId)) {
        _profileNotes[profileId] = [];
      }
      _profileNotes[profileId]!.insert(0, note);
      notifyListeners();
    } catch (e) {
      _errorMessage = e.toString();
      rethrow;
    }
  }

  Future<void> deleteNote(String profileId, String noteId) async {
    try {
      await ApiService.deleteNote(noteId);
      _profileNotes[profileId]?.removeWhere((n) => n['_id'] == noteId);
      notifyListeners();
    } catch (e) {
      _errorMessage = e.toString();
      rethrow;
    }
  }

  Future<void> addDocument(
    String profileId,
    String filePath,
    String fileName,
  ) async {
    _isLoading = true;
    notifyListeners();
    try {
      final uploadRes = await ApiService.uploadFile(filePath, fileName);
      final fileUrl = uploadRes['url'];
      final mimeType = uploadRes['type'];

      final doc = await ApiService.saveDocumentMetadata(
        profileId,
        fileUrl,
        fileName,
        mimeType,
      );

      if (!_profileDocuments.containsKey(profileId)) {
        _profileDocuments[profileId] = [];
      }
      _profileDocuments[profileId]!.insert(0, doc);
      notifyListeners();
    } catch (e) {
      _errorMessage = e.toString();
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> deleteDocument(String profileId, String docId) async {
    try {
      await ApiService.deleteDocument(docId);
      _profileDocuments[profileId]?.removeWhere((d) => d['_id'] == docId);
      notifyListeners();
    } catch (e) {
      _errorMessage = e.toString();
      rethrow;
    }
  }

  // --- Generational Tree Layout Computations ---
  // Given a selected focus node, compute:
  // - Parents of focus node
  // - Grandparents of focus node (parents of parents)
  // - Spouses of focus node
  // - Children of focus node (and their other parent/spouse if applicable)
  // - Siblings of focus node (sharing same parents)

  List<dynamic> getParents(String profileId) {
    final parentIds = _relationships
        .where(
          (r) =>
              r['relationType'] == 'parent-child' && r['targetId'] == profileId,
        )
        .map((r) => r['sourceId'])
        .toList();
    return _profiles.where((p) => parentIds.contains(p['_id'])).toList();
  }

  List<dynamic> getChildren(String profileId) {
    final childIds = _relationships
        .where(
          (r) =>
              r['relationType'] == 'parent-child' && r['sourceId'] == profileId,
        )
        .map((r) => r['targetId'])
        .toList();
    return _profiles.where((p) => childIds.contains(p['_id'])).toList();
  }

  List<dynamic> getSpouses(String profileId) {
    final spouseIds = _relationships
        .where(
          (r) =>
              r['relationType'] == 'spouse' &&
              (r['sourceId'] == profileId || r['targetId'] == profileId),
        )
        .map((r) => r['sourceId'] == profileId ? r['targetId'] : r['sourceId'])
        .toList();
    return _profiles.where((p) => spouseIds.contains(p['_id'])).toList();
  }

  List<dynamic> getGrandparents(String profileId) {
    final parentsList = getParents(profileId);
    final List<dynamic> grandparentsList = [];
    for (var parent in parentsList) {
      grandparentsList.addAll(getParents(parent['_id']));
    }
    // Remove duplicates
    final seen = <String>{};
    return grandparentsList.where((p) => seen.add(p['_id'])).toList();
  }

  List<dynamic> getSiblings(String profileId) {
    final List<dynamic> siblingsList = [];

    // 1. Implicit siblings via shared parents
    final parentsList = getParents(profileId);
    for (var parent in parentsList) {
      final childrenList = getChildren(parent['_id']);
      siblingsList.addAll(childrenList);
    }

    // 2. Explicit siblings via direct sibling relationship
    final explicitSiblingIds = _relationships
        .where(
          (r) =>
              r['relationType'] == 'sibling' &&
              (r['sourceId'] == profileId || r['targetId'] == profileId),
        )
        .map((r) => r['sourceId'] == profileId ? r['targetId'] : r['sourceId'])
        .toList();
    final explicitSiblings = _profiles.where(
      (p) => explicitSiblingIds.contains(p['_id']),
    );
    siblingsList.addAll(explicitSiblings);

    // Filter out the focus profile itself and remove duplicates
    final seen = <String>{};
    return siblingsList
        .where((p) => p['_id'] != profileId && seen.add(p['_id']))
        .toList();
  }

  // --- Correction Queue / Edits Methods ---

  Future<void> fetchPendingCorrections() async {
    _isLoading = true;
    notifyListeners();
    try {
      _pendingCorrections = await ApiService.getPendingCorrections();
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> submitCorrection(String profileId, String correctionText) async {
    try {
      await ApiService.submitCorrection(profileId, correctionText);
    } catch (e) {
      _errorMessage = e.toString();
      rethrow;
    }
  }

  Future<void> resolveCorrection(String id) async {
    try {
      await ApiService.resolveCorrection(id);
      _pendingCorrections.removeWhere((e) => e['_id'] == id);
      notifyListeners();
    } catch (e) {
      _errorMessage = e.toString();
      rethrow;
    }
  }
}
