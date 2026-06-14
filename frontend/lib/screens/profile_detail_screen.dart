import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:file_picker/file_picker.dart';
import '../providers/family_provider.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import 'add_member_screen.dart';
import 'document_viewer_screen.dart';
import 'gallery_screen.dart';


class ProfileDetailScreen extends StatefulWidget {
  final String profileId;
  const ProfileDetailScreen({super.key, required this.profileId});

  @override
  State<ProfileDetailScreen> createState() => _ProfileDetailScreenState();
}

class _ProfileDetailScreenState extends State<ProfileDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _noteController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<FamilyProvider>(
        context,
        listen: false,
      ).fetchNotesAndDocsForProfile(widget.profileId);
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _handleAddNote(FamilyProvider provider) async {
    if (_noteController.text.trim().isEmpty) return;
    try {
      await provider.addNote(widget.profileId, _noteController.text.trim());
      _noteController.clear();
      if (mounted) {
        final profile = provider.profiles.firstWhere((p) => p['_id'] == widget.profileId, orElse: () => null);
        final profileName = profile != null ? profile['name'] ?? '' : '';
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Memory added to the user $profileName')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  void _handleUploadDocument(FamilyProvider provider) async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['jpg', 'jpeg', 'png', 'pdf', 'doc', 'docx'],
    );

    if (result != null && result.files.single.path != null) {
      final path = result.files.single.path!;
      final name = result.files.single.name;

      try {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Row(
              children: [
                CircularProgressIndicator(color: Colors.white),
                SizedBox(width: 16),
                Text('Uploading document...'),
              ],
            ),
          ),
        );

        await provider.addDocument(widget.profileId, path, name);

        if (mounted) {
          final profile = provider.profiles.firstWhere((p) => p['_id'] == widget.profileId, orElse: () => null);
          final profileName = profile != null ? profile['name'] ?? '' : '';
          ScaffoldMessenger.of(context).clearSnackBars();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Document is uploaded for the user $profileName')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).clearSnackBars();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Upload failed: $e'),
              backgroundColor: Colors.redAccent,
            ),
          );
        }
      }
    }
  }

  void _showLinkExistingModal(BuildContext context, FamilyProvider provider) {
    final availableProfiles = provider.profiles
        .where((p) => p['_id'] != widget.profileId)
        .toList();

    if (availableProfiles.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No other family members to link to'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    String? selectedTargetId = availableProfiles.first['_id'];
    String relationType = 'spouse';
    String parentChildDirection = 'parent-to-child';
    bool isSaving = false;

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF0A0E1A),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 24,
                right: 24,
                top: 24,
                bottom: MediaQuery.of(context).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Link Existing Member',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.white),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  DropdownButtonFormField<String>(
                    initialValue: selectedTargetId,
                    dropdownColor: const Color(0xFF151F32),
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      labelText: 'Select Member',
                      labelStyle: const TextStyle(color: Color(0xFF94A3B8)),
                      prefixIcon: const Icon(
                        Icons.person_outline,
                        color: Color(0xFF94A3B8),
                      ),
                      filled: true,
                      fillColor: const Color(0xFF151F32),
                      contentPadding: const EdgeInsets.symmetric(
                        vertical: 16,
                        horizontal: 20,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFF2A364F)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(
                          color: Color(0xFF10B981),
                          width: 2,
                        ),
                      ),
                    ),
                    items: availableProfiles.map((dynamic p) {
                      return DropdownMenuItem<String>(
                        value: p['_id'],
                        child: Text(p['name'] ?? ''),
                      );
                    }).toList(),
                    onChanged: (val) {
                      setModalState(() => selectedTargetId = val);
                    },
                  ),
                  const SizedBox(height: 16),

                  DropdownButtonFormField<String>(
                    initialValue: relationType,
                    dropdownColor: const Color(0xFF151F32),
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      labelText: 'Relationship Type',
                      labelStyle: const TextStyle(color: Color(0xFF94A3B8)),
                      prefixIcon: const Icon(
                        Icons.link,
                        color: Color(0xFF94A3B8),
                      ),
                      filled: true,
                      fillColor: const Color(0xFF151F32),
                      contentPadding: const EdgeInsets.symmetric(
                        vertical: 16,
                        horizontal: 20,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFF2A364F)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(
                          color: Color(0xFF10B981),
                          width: 2,
                        ),
                      ),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'spouse',
                        child: Text('Spouse / Partner'),
                      ),
                      DropdownMenuItem(
                        value: 'sibling',
                        child: Text('Sibling'),
                      ),
                      DropdownMenuItem(
                        value: 'parent-child',
                        child: Text('Parent or Child'),
                      ),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        setModalState(() => relationType = val);
                      }
                    },
                  ),

                  if (relationType == 'parent-child') ...[
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: parentChildDirection,
                      dropdownColor: const Color(0xFF151F32),
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        labelText: 'Relationship Direction',
                        labelStyle: const TextStyle(color: Color(0xFF94A3B8)),
                        prefixIcon: const Icon(
                          Icons.swap_vert,
                          color: Color(0xFF94A3B8),
                        ),
                        filled: true,
                        fillColor: const Color(0xFF151F32),
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 16,
                          horizontal: 20,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: Color(0xFF2A364F),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: Color(0xFF10B981),
                            width: 2,
                          ),
                        ),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'parent-to-child',
                          child: Text(
                            'Current member is Parent of selected member',
                          ),
                        ),
                        DropdownMenuItem(
                          value: 'child-to-parent',
                          child: Text(
                            'Current member is Child of selected member',
                          ),
                        ),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setModalState(() => parentChildDirection = val);
                        }
                      },
                    ),
                  ],
                  const SizedBox(height: 24),

                  isSaving
                      ? const Center(
                          child: CircularProgressIndicator(
                            color: Color(0xFF10B981),
                          ),
                        )
                      : Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            gradient: const LinearGradient(
                              colors: [Color(0xFF10B981), Color(0xFFEC4899)],
                            ),
                          ),
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              shadowColor: Colors.transparent,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: () async {
                              if (selectedTargetId == null) return;
                              setModalState(() => isSaving = true);
                              final navigator = Navigator.of(context);
                              final scaffoldMessenger = ScaffoldMessenger.of(context);
                              try {
                                if (relationType == 'spouse') {
                                  await provider.addRelationship(
                                    widget.profileId,
                                    selectedTargetId!,
                                    'spouse',
                                  );
                                } else if (relationType == 'sibling') {
                                  await provider.addRelationship(
                                    widget.profileId,
                                    selectedTargetId!,
                                    'sibling',
                                  );
                                } else {
                                  if (parentChildDirection ==
                                      'parent-to-child') {
                                    await provider.addRelationship(
                                      widget.profileId,
                                      selectedTargetId!,
                                      'parent-child',
                                    );
                                  } else {
                                    await provider.addRelationship(
                                      selectedTargetId!,
                                      widget.profileId,
                                      'parent-child',
                                    );
                                  }
                                }
                                navigator.pop();
                                scaffoldMessenger.showSnackBar(
                                  const SnackBar(
                                    content: Text('Relationship established!'),
                                  ),
                                );
                              } catch (e) {
                                scaffoldMessenger.showSnackBar(
                                  SnackBar(
                                    content: Text('Failed to link: $e'),
                                    backgroundColor: Colors.redAccent,
                                  ),
                                );
                              } finally {
                                setModalState(() => isSaving = false);
                              }
                            },
                            child: const Text(
                              'Establish Link',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _confirmDisconnect(
    BuildContext context,
    FamilyProvider provider,
    String relativeName,
    String relativeId,
  ) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF151F32),
          title: const Text(
            'Disconnect Relationship',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          content: Text(
            'Are you sure you want to remove the relationship between this profile and $relativeName? Both profiles will remain, but the link between them will be deleted.',
            style: const TextStyle(color: Color(0xFF94A3B8)),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text(
                'Cancel',
                style: TextStyle(color: Color(0xFF94A3B8)),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent,
              ),
              onPressed: () async {
                Navigator.pop(context);
                final scaffoldMessenger = ScaffoldMessenger.of(context);

                final rel = provider.relationships.firstWhere(
                  (r) =>
                      (r['sourceId'] == widget.profileId &&
                          r['targetId'] == relativeId) ||
                      (r['sourceId'] == relativeId &&
                          r['targetId'] == widget.profileId),
                  orElse: () => null,
                );

                if (rel != null) {
                  try {
                    await provider.removeRelationship(rel['_id']);
                    scaffoldMessenger.showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Relationship disconnected successfully!',
                        ),
                      ),
                    );
                  } catch (e) {
                    scaffoldMessenger.showSnackBar(
                      SnackBar(
                        content: Text('Failed to disconnect: $e'),
                        backgroundColor: Colors.redAccent,
                      ),
                    );
                  }
                } else {
                  scaffoldMessenger.showSnackBar(
                    const SnackBar(
                      content: Text('Relationship not found'),
                      backgroundColor: Colors.redAccent,
                    ),
                  );
                }
              },
              child: const Text(
                'Disconnect',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showSuggestEditDialog(BuildContext context, FamilyProvider provider) {
    final TextEditingController suggestController = TextEditingController();
    bool isSubmitting = false;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: const Color(0xFF151F32),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: const Text(
                'Suggest an Edit',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'As a viewer, you cannot modify the tree directly. Submit a suggestion to the Tree Admin:',
                    style: TextStyle(
                      color: Color(0xFF94A3B8),
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: suggestController,
                    maxLines: 4,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      hintText:
                          'Describe what needs correction (e.g., birth year, spelling, new spouse)...',
                      hintStyle: const TextStyle(
                        color: Color(0xFF64748B),
                        fontSize: 13,
                      ),
                      filled: true,
                      fillColor: const Color(0xFF0A0E1A),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFF2A364F)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFFF59E0B)),
                      ),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text(
                    'Cancel',
                    style: TextStyle(color: Color(0xFF64748B)),
                  ),
                ),
                isSubmitting
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          color: Color(0xFFF59E0B),
                          strokeWidth: 2,
                        ),
                      )
                    : ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFF59E0B),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () async {
                          final text = suggestController.text.trim();
                          if (text.isEmpty) return;

                          setDialogState(() => isSubmitting = true);
                          try {
                            await provider.submitCorrection(
                              widget.profileId,
                              text,
                            );
                            if (context.mounted) {
                              Navigator.pop(context);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Thank you! Correction suggestion submitted to admin.',
                                  ),
                                ),
                              );
                            }
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Failed to submit suggestion: $e',
                                  ),
                                  backgroundColor: Colors.redAccent,
                                ),
                              );
                            }
                          } finally {
                            setDialogState(() => isSubmitting = false);
                          }
                        },
                        child: const Text(
                          'Submit',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final familyProvider = Provider.of<FamilyProvider>(context);
    final authProvider = Provider.of<AuthProvider>(context);
    final isAdmin = authProvider.user?['role'] == 'admin';

    // Find profile
    final profile = familyProvider.profiles.firstWhere(
      (p) => p['_id'] == widget.profileId,
      orElse: () => null,
    );
    if (profile == null) {
      return Scaffold(
        backgroundColor: const Color(0xFF0A0E1A),
        appBar: AppBar(backgroundColor: const Color(0xFF151F32)),
        body: const Center(
          child: Text(
            'Profile not found',
            style: TextStyle(color: Colors.white),
          ),
        ),
      );
    }

    final gender = profile['gender'] ?? 'Other';
    final photoUrl = ApiService.transformCloudinaryUrl(
      profile['cloudinaryPhotoUrl'] ?? '',
      isAvatar: true,
    );
    final name = profile['name'] ?? '';
    final bio = profile['bio'] ?? 'No biography written yet.';

    final birthDateStr = profile['birthDate'] != null
        ? DateFormat(
            'MMMM d, yyyy',
          ).format(DateTime.parse(profile['birthDate']))
        : 'Unknown';
    final deathDateStr = profile['deathDate'] != null
        ? DateFormat(
            'MMMM d, yyyy',
          ).format(DateTime.parse(profile['deathDate']))
        : 'Present';

    Color genderColor = gender == 'Male'
        ? const Color(0xFF0EA5E9)
        : gender == 'Female'
        ? const Color(0xFFEC4899)
        : const Color(0xFF64748B);

    return Scaffold(
      backgroundColor: const Color(0xFF0A0E1A),
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) {
          return [
            SliverAppBar(
              expandedHeight: 250.0,
              floating: false,
              pinned: true,
              backgroundColor: const Color(0xFF151F32),
              actions: [
                IconButton(
                  icon: const Icon(
                    Icons.photo_library_outlined,
                    color: Color(0xFF10B981),
                  ),
                  tooltip: 'View Photo Gallery',
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => GalleryScreen(
                          profileId: widget.profileId,
                          profileName: name,
                        ),
                      ),
                    );
                  },
                ),
                IconButton(
                  icon: const Icon(
                    Icons.center_focus_strong_outlined,
                    color: Color(0xFF10B981),
                  ),
                  tooltip: 'Focus in Tree',
                  onPressed: () {
                    familyProvider.selectProfile(widget.profileId);
                    Navigator.popUntil(context, (route) => route.isFirst);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Tree focused on $name'),
                        backgroundColor: const Color(0xFF10B981),
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  },
                ),
                if (isAdmin) ...[
                  IconButton(
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () {
                      // Navigate to editing
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) =>
                              AddMemberScreen(editProfileId: widget.profileId),
                        ),
                      );
                    },
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.delete_outline,
                      color: Colors.redAccent,
                    ),
                    onPressed: () =>
                        _confirmDelete(context, familyProvider, name),
                  ),
                ],
              ],
              flexibleSpace: FlexibleSpaceBar(
                background: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Top banner gradient glow
                    Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xFF1E1B4B), Color(0xFF0A0E1A)],
                        ),
                      ),
                    ),
                    // Profile Info Box
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(height: 40),
                        CircleAvatar(
                          radius: 50,
                          backgroundColor: genderColor.withValues(alpha: 0.2),
                          backgroundImage: photoUrl.isNotEmpty
                              ? NetworkImage(photoUrl)
                              : null,
                          child: photoUrl.isEmpty
                              ? Icon(
                                  gender == 'Male'
                                      ? Icons.male
                                      : gender == 'Female'
                                      ? Icons.female
                                      : Icons.person_outline,
                                  color: genderColor,
                                  size: 44,
                                )
                              : null,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          name,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '$birthDateStr - $deathDateStr',
                          style: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFF94A3B8),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            SliverPersistentHeader(
              pinned: true,
              delegate: _SliverAppBarDelegate(
                TabBar(
                  controller: _tabController,
                  labelColor: const Color(0xFF10B981),
                  unselectedLabelColor: const Color(0xFF94A3B8),
                  indicatorColor: const Color(0xFF10B981),
                  tabs: const [
                    Tab(icon: Icon(Icons.person), text: 'Bio & Family'),
                    Tab(icon: Icon(Icons.history_edu), text: 'Memories'),
                    Tab(icon: Icon(Icons.folder_open), text: 'Documents'),
                  ],
                ),
              ),
            ),
          ];
        },
        body: TabBarView(
          controller: _tabController,
          children: [
            // TAB 1: BIO AND FAMILY RELATIONSHIPS
            _buildBioTab(profile, bio, familyProvider, isAdmin),

            // TAB 2: MEMORIES
            _buildMemoriesTab(familyProvider, authProvider, isAdmin),

            // TAB 3: DOCUMENTS
            _buildDocumentsTab(familyProvider, authProvider, isAdmin),
          ],
        ),
      ),
    );
  }

  Widget _buildBioTab(dynamic profile, String bio, FamilyProvider provider, bool isAdmin) {
    final parents = provider.getParents(widget.profileId);
    final spouses = provider.getSpouses(widget.profileId);
    final children = provider.getChildren(widget.profileId);
    final siblings = provider.getSiblings(widget.profileId);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Bio Section
          const Text(
            'BIOGRAPHY',
            style: TextStyle(
              color: Color(0xFF64748B),
              fontWeight: FontWeight.bold,
              letterSpacing: 1.5,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF151F32),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: const Color(0xFF2A364F).withValues(alpha: 0.5),
              ),
            ),
            child: Text(
              bio,
              style: const TextStyle(color: Color(0xFFE2E8F0), height: 1.5),
            ),
          ),

          if (isAdmin && profile['linkedUserId'] == null) ...[
            const SizedBox(height: 24),
            const Text(
              'SECURITY INVITE CODE (ADMIN ONLY)',
              style: TextStyle(
                color: Color(0xFF64748B),
                fontWeight: FontWeight.bold,
                letterSpacing: 1.5,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFF151F32),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFFF59E0B).withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      initialValue: profile['inviteCode'] ?? '',
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        hintText: 'Enter Invite Code (e.g. 123456)',
                        hintStyle: TextStyle(color: Color(0xFF475569)),
                        contentPadding: EdgeInsets.symmetric(horizontal: 8),
                      ),
                      onChanged: (val) {
                        profile['inviteCode'] = val;
                      },
                      onFieldSubmitted: (val) async {
                        try {
                          await ApiService.updateInviteCode(widget.profileId, val);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Security code updated successfully!')),
                            );
                          }
                        } catch (e) {
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Failed to update: $e'), backgroundColor: Colors.redAccent),
                            );
                          }
                        }
                      },
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.save, color: Color(0xFFF59E0B)),
                    onPressed: () async {
                      final val = profile['inviteCode'] ?? '';
                      try {
                        await ApiService.updateInviteCode(widget.profileId, val);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Security code updated successfully!')),
                          );
                        }
                      } catch (e) {
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Failed to update: $e'), backgroundColor: Colors.redAccent),
                          );
                        }
                      }
                    },
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 24),

          // Relationships Section
          const Text(
            'FAMILY RELATIONSHIPS',
            style: TextStyle(
              color: Color(0xFF64748B),
              fontWeight: FontWeight.bold,
              letterSpacing: 1.5,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 12),

          _buildRelationGroup(
            'Spouse(s)',
            spouses,
            provider,
            Icons.favorite_border,
            const Color(0xFFEC4899),
            isAdmin,
          ),
          _buildRelationGroup(
            'Parents',
            parents,
            provider,
            Icons.supervisor_account_outlined,
            const Color(0xFF0EA5E9),
            isAdmin,
          ),
          _buildRelationGroup(
            'Siblings',
            siblings,
            provider,
            Icons.people_outline,
            const Color(0xFF10B981),
            isAdmin,
          ),
          _buildRelationGroup(
            'Children',
            children,
            provider,
            Icons.child_care,
            const Color(0xFFF59E0B),
            isAdmin,
          ),

          if (isAdmin) ...[
            const SizedBox(height: 24),
            const Text(
              'QUICK ADD RELATIVE PRESETS',
              style: TextStyle(
                color: Color(0xFF64748B),
                fontWeight: FontWeight.bold,
                letterSpacing: 1.5,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _buildPresetChip(
                  context,
                  label: 'Add Father',
                  icon: Icons.man_outlined,
                  presetRelationType: 'parent-child',
                  presetDirection: 'child-to-parent',
                  presetGender: 'Male',
                ),
                _buildPresetChip(
                  context,
                  label: 'Add Mother',
                  icon: Icons.woman_outlined,
                  presetRelationType: 'parent-child',
                  presetDirection: 'child-to-parent',
                  presetGender: 'Female',
                ),
                _buildPresetChip(
                  context,
                  label: 'Add Husband',
                  icon: Icons.male_outlined,
                  presetRelationType: 'spouse',
                  presetDirection: '',
                  presetGender: 'Male',
                ),
                _buildPresetChip(
                  context,
                  label: 'Add Wife',
                  icon: Icons.female_outlined,
                  presetRelationType: 'spouse',
                  presetDirection: '',
                  presetGender: 'Female',
                ),
                _buildPresetChip(
                  context,
                  label: 'Add Brother',
                  icon: Icons.people_outline,
                  presetRelationType: 'sibling',
                  presetDirection: '',
                  presetGender: 'Male',
                ),
                _buildPresetChip(
                  context,
                  label: 'Add Sister',
                  icon: Icons.people_outline,
                  presetRelationType: 'sibling',
                  presetDirection: '',
                  presetGender: 'Female',
                ),
                _buildPresetChip(
                  context,
                  label: 'Add Son',
                  icon: Icons.child_care_outlined,
                  presetRelationType: 'parent-child',
                  presetDirection: 'parent-to-child',
                  presetGender: 'Male',
                ),
                _buildPresetChip(
                  context,
                  label: 'Add Daughter',
                  icon: Icons.child_care_outlined,
                  presetRelationType: 'parent-child',
                  presetDirection: 'parent-to-child',
                  presetGender: 'Female',
                ),
              ],
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _showLinkExistingModal(context, provider),
                  icon: const Icon(Icons.link, color: Color(0xFF10B981)),
                  label: const Text(
                    'Link Existing Member',
                    style: TextStyle(
                      color: Color(0xFF10B981),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFF10B981)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(
                      vertical: 14,
                      horizontal: 16,
                    ),
                  ),
                ),
              ],
            ),
          ] else ...[
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () => _showSuggestEditDialog(context, provider),
              icon: const Icon(Icons.edit_note, color: Color(0xFFF59E0B)),
              label: const Text(
                'Suggest an Edit',
                style: TextStyle(
                  color: Color(0xFFF59E0B),
                  fontWeight: FontWeight.bold,
                ),
              ),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Color(0xFFF59E0B)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(
                  vertical: 14,
                  horizontal: 16,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPresetChip(
    BuildContext context, {
    required String label,
    required IconData icon,
    required String presetRelationType,
    required String presetDirection,
    required String presetGender,
  }) {
    return ActionChip(
      avatar: Icon(icon, size: 16, color: const Color(0xFF10B981)),
      label: Text(label, style: const TextStyle(color: Colors.white, fontSize: 12)),
      backgroundColor: const Color(0xFF151F32),
      side: const BorderSide(color: Color(0xFF2A364F)),
      onPressed: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => AddMemberScreen(
              linkProfileId: widget.profileId,
              presetRelationType: presetRelationType,
              presetDirection: presetDirection,
              presetGender: presetGender,
            ),
          ),
        );
      },
    );
  }

  Widget _buildRelationGroup(
    String title,
    List<dynamic> relatives,
    FamilyProvider provider,
    IconData icon,
    Color color,
    bool isAdmin,
  ) {
    if (relatives.isEmpty) return const SizedBox.shrink();

    return Card(
      color: const Color(0xFF151F32),
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: const Color(0xFF2A364F).withValues(alpha: 0.5)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 18),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
            const Divider(color: Color(0xFF2A364F), height: 16),
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: relatives.length,
              itemBuilder: (context, index) {
                final rel = relatives[index];
                final photo = ApiService.transformCloudinaryUrl(
                  rel['cloudinaryPhotoUrl'] ?? '',
                  isAvatar: true,
                );
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    radius: 18,
                    backgroundImage: photo.isNotEmpty
                        ? NetworkImage(photo)
                        : null,
                    backgroundColor: const Color(0xFF0A0E1A),
                    child: photo.isEmpty
                        ? const Icon(
                            Icons.person,
                            size: 18,
                            color: Colors.white54,
                          )
                        : null,
                  ),
                  title: Text(
                    rel['name'] ?? '',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isAdmin)
                        IconButton(
                          icon: const Icon(
                            Icons.link_off,
                            color: Colors.redAccent,
                            size: 20,
                          ),
                          tooltip: 'Disconnect Relationship',
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          onPressed: () => _confirmDisconnect(
                            context,
                            provider,
                            rel['name'] ?? 'Relative',
                            rel['_id'],
                          ),
                        ),
                      const SizedBox(width: 8),
                      const Icon(
                        Icons.chevron_right,
                        color: Color(0xFF64748B),
                        size: 18,
                      ),
                    ],
                  ),
                  onTap: () {
                    // Navigate to this relative's profile
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) =>
                            ProfileDetailScreen(profileId: rel['_id']),
                      ),
                    );
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMemoriesTab(
    FamilyProvider provider,
    AuthProvider authProvider,
    bool isAdmin,
  ) {
    final notes = provider.getNotesForProfile(widget.profileId);

    return Column(
      children: [
        // Write note editor (all users can add memories)
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _noteController,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'Share a story, milestone, or achievement...',
                    hintStyle: const TextStyle(color: Color(0xFF64748B)),
                    filled: true,
                    fillColor: const Color(0xFF151F32),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFF2A364F)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFF10B981)),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  gradient: const LinearGradient(
                    colors: [Color(0xFF10B981), Color(0xFFEC4899)],
                  ),
                ),
                child: IconButton(
                  icon: const Icon(Icons.send, color: Colors.white),
                  onPressed: () => _handleAddNote(provider),
                ),
              ),
            ],
          ),
        ),

        // Memories Timeline Feed
        Expanded(
          child: notes.isEmpty
              ? const Center(
                  child: Text(
                    'No memories shared yet. Be the first!',
                    style: TextStyle(color: Color(0xFF64748B)),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: notes.length,
                  itemBuilder: (context, index) {
                    final note = notes[index];
                    final date = DateTime.parse(note['createdAt']);
                    final formattedDate = DateFormat(
                      'MMM d, yyyy • h:mm a',
                    ).format(date);
                    final isAuthor =
                        note['authorId'] == authProvider.user?['id'];

                    return Card(
                      color: const Color(0xFF151F32),
                      margin: const EdgeInsets.only(bottom: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(
                          color: const Color(0xFF2A364F).withValues(alpha: 0.5),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  note['authorName'] ?? 'Family Member',
                                  style: const TextStyle(
                                    color: Color(0xFF10B981),
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                  ),
                                ),
                                if (isAuthor || isAdmin)
                                  IconButton(
                                    icon: const Icon(
                                      Icons.delete_outline,
                                      color: Colors.redAccent,
                                      size: 16,
                                    ),
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(),
                                    onPressed: () => provider.deleteNote(
                                      widget.profileId,
                                      note['_id'],
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              note['content'] ?? '',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              formattedDate,
                              style: const TextStyle(
                                color: Color(0xFF64748B),
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildDocumentsTab(
    FamilyProvider provider,
    AuthProvider authProvider,
    bool isAdmin,
  ) {
    final docs = provider.getDocumentsForProfile(widget.profileId);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: ElevatedButton.icon(
            onPressed: () => _handleUploadDocument(provider),
            icon: const Icon(Icons.cloud_upload_outlined, color: Colors.white),
            label: const Text(
              'Upload Photo / Document',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF10B981),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
        Expanded(
          child: docs.isEmpty
              ? const Center(
                  child: Text(
                    'No documents or photos uploaded yet.',
                    style: TextStyle(color: Color(0xFF64748B)),
                  ),
                )
              : GridView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 0.85,
                  ),
                  itemCount: docs.length,
                  itemBuilder: (context, index) {
                    final doc = docs[index];
                    final title = doc['title'] ?? 'Document';
                    final url = ApiService.transformCloudinaryUrl(
                      doc['cloudinaryUrl'] ?? '',
                      isAvatar: false,
                      width: 400,
                    );
                    final type = doc['type'] ?? '';
                    final isImage = type.startsWith('image/');
                    final isUploader =
                        doc['uploadedBy'] == authProvider.user?['id'];

                    return GestureDetector(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => DocumentViewerScreen(document: doc),
                          ),
                        );
                      },
                      child: Card(
                        color: const Color(0xFF151F32),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(
                            color: const Color(0xFF2A364F).withValues(alpha: 0.5),
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: isImage
                                  ? Image.network(url, fit: BoxFit.cover)
                                  : Container(
                                      color: const Color(0xFF0A0E1A),
                                      child: const Center(
                                        child: Icon(
                                          Icons.picture_as_pdf,
                                          color: Colors.redAccent,
                                          size: 48,
                                        ),
                                      ),
                                    ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(8.0),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                  if (isUploader || isAdmin)
                                    IconButton(
                                      icon: const Icon(
                                        Icons.delete_outline,
                                        color: Colors.redAccent,
                                        size: 16,
                                      ),
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(),
                                      onPressed: () => provider.deleteDocument(
                                        widget.profileId,
                                        doc['_id'],
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  void _confirmDelete(
    BuildContext context,
    FamilyProvider provider,
    String name,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF151F32),
        title: const Text(
          'Delete Profile',
          style: TextStyle(color: Colors.white),
        ),
        content: Text(
          'Are you sure you want to delete the profile of $name? This will remove all their relationships, memories, and documents.',
          style: const TextStyle(color: Color(0xFF94A3B8)),
        ),
        actions: [
          TextButton(
            child: const Text(
              'Cancel',
              style: TextStyle(color: Color(0xFF64748B)),
            ),
            onPressed: () => Navigator.pop(ctx),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
            onPressed: () async {
              Navigator.pop(ctx); // Close dialog
              await provider.deleteProfile(widget.profileId);
              if (context.mounted) {
                Navigator.pop(context); // Go back to tree screen
              }
            },
          ),
        ],
      ),
    );
  }
}

// Delegate helper for pinning TabBar in NestScrollView
class _SliverAppBarDelegate extends SliverPersistentHeaderDelegate {
  final TabBar tabBar;
  _SliverAppBarDelegate(this.tabBar);

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(color: const Color(0xFF151F32), child: tabBar);
  }

  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  double get minExtent => tabBar.preferredSize.height;

  @override
  bool shouldRebuild(covariant SliverPersistentHeaderDelegate oldDelegate) {
    return false;
  }
}
