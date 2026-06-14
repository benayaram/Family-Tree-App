import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:file_picker/file_picker.dart';
import '../providers/family_provider.dart';
import '../services/api_service.dart';
import 'image_editor_screen.dart';

class AddMemberScreen extends StatefulWidget {
  final String? editProfileId; // If editing an existing profile
  final String? linkProfileId; // If adding and linking to a relative
  final String? presetRelationType;
  final String? presetDirection;
  final String? presetGender;

  const AddMemberScreen({
    super.key,
    this.editProfileId,
    this.linkProfileId,
    this.presetRelationType,
    this.presetDirection,
    this.presetGender,
  });

  @override
  State<AddMemberScreen> createState() => _AddMemberScreenState();
}

class _AddMemberScreenState extends State<AddMemberScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _bioController = TextEditingController();

  String _gender = 'Male';
  DateTime? _birthDate;
  DateTime? _deathDate;
  String? _photoUrl;
  bool _isUploadingPhoto = false;

  // Linking fields
  bool _linkToExisting = false;
  String? _selectedLinkProfileId;
  String _linkRelationType = 'parent-child';
  String _parentChildDirection =
      'parent-to-child'; // 'parent-to-child' (linkProfileId is parent, new profile is child) OR 'child-to-parent' (linkProfileId is child, new profile is parent)

  @override
  void initState() {
    super.initState();
    if (widget.presetGender != null) {
      _gender = widget.presetGender!;
    }
    if (widget.presetRelationType != null) {
      _linkRelationType = widget.presetRelationType!;
    }
    if (widget.presetDirection != null) {
      _parentChildDirection = widget.presetDirection!;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.editProfileId != null) {
        _loadProfileData();
      }
    });
  }

  void _loadProfileData() {
    final provider = Provider.of<FamilyProvider>(context, listen: false);
    final profile = provider.profiles.firstWhere(
      (p) => p['_id'] == widget.editProfileId,
      orElse: () => null,
    );
    if (profile != null) {
      _nameController.text = profile['name'] ?? '';
      _bioController.text = profile['bio'] ?? '';
      _gender = profile['gender'] ?? 'Male';
      _photoUrl = profile['cloudinaryPhotoUrl'] ?? '';
      if (profile['birthDate'] != null) {
        _birthDate = DateTime.parse(profile['birthDate']);
      }
      if (profile['deathDate'] != null) {
        _deathDate = DateTime.parse(profile['deathDate']);
      }
      setState(() {});
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  void _selectBirthDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _birthDate ?? DateTime(1990),
      firstDate: DateTime(1800),
      lastDate: DateTime.now(),
      builder: (context, child) => _datePickerTheme(child),
    );
    if (date != null) {
      setState(() => _birthDate = date);
    }
  }

  void _selectDeathDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _deathDate ?? DateTime.now(),
      firstDate: DateTime(1800),
      lastDate: DateTime.now(),
      builder: (context, child) => _datePickerTheme(child),
    );
    if (date != null) {
      setState(() => _deathDate = date);
    }
  }

  void _pickPhoto() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.image);

    if (result != null && result.files.single.path != null && mounted) {
      final editedPath = await Navigator.push<String>(
        context,
        MaterialPageRoute(
          builder: (context) =>
              ImageEditorScreen(imagePath: result.files.single.path!),
        ),
      );

      if (editedPath == null) return;

      setState(() => _isUploadingPhoto = true);
      try {
        final uploadRes = await ApiService.uploadFile(
          editedPath,
          'edited_avatar_${DateTime.now().millisecondsSinceEpoch}.jpg',
        );
        setState(() {
          _photoUrl = uploadRes['url'];
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Photo uploaded successfully!')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Upload failed: $e'),
              backgroundColor: Colors.redAccent,
            ),
          );
        }
      } finally {
        if (mounted) {
          setState(() => _isUploadingPhoto = false);
        }
      }
    }
  }

  void _save() async {
    if (!_formKey.currentState!.validate()) return;

    if (widget.editProfileId == null &&
        widget.linkProfileId == null &&
        _linkToExisting &&
        _selectedLinkProfileId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a family member to link to'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    final provider = Provider.of<FamilyProvider>(context, listen: false);

    try {
      if (widget.editProfileId != null) {
        // Edit Profile
        await provider.updateProfile(widget.editProfileId!, {
          'name': _nameController.text.trim(),
          'bio': _bioController.text.trim(),
          'gender': _gender,
          'birthDate': _birthDate?.toIso8601String(),
          'deathDate': _deathDate?.toIso8601String(),
          'cloudinaryPhotoUrl': _photoUrl ?? '',
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Profile updated successfully!')),
          );
          Navigator.pop(context);
        }
      } else {
        // Create Profile
        final newProfile = await provider.addProfile(
          name: _nameController.text.trim(),
          bio: _bioController.text.trim(),
          gender: _gender,
          birthDate: _birthDate?.toIso8601String(),
          deathDate: _deathDate?.toIso8601String(),
          photoUrl: _photoUrl,
        );

        // Link if requested
        if (widget.linkProfileId != null) {
          final newProfileId = newProfile['_id'];
          if (_linkRelationType == 'spouse') {
            await provider.addRelationship(
              widget.linkProfileId!,
              newProfileId,
              'spouse',
            );
          } else if (_linkRelationType == 'sibling') {
            await provider.addRelationship(
              widget.linkProfileId!,
              newProfileId,
              'sibling',
            );
          } else {
            // Parent-child
            if (_parentChildDirection == 'parent-to-child') {
              // linkProfileId is parent, newProfileId is child
              await provider.addRelationship(
                widget.linkProfileId!,
                newProfileId,
                'parent-child',
              );
            } else {
              // newProfileId is parent, linkProfileId is child
              await provider.addRelationship(
                newProfileId,
                widget.linkProfileId!,
                'parent-child',
              );
            }
          }
        } else if (_linkToExisting && _selectedLinkProfileId != null) {
          final newProfileId = newProfile['_id'];
          if (_linkRelationType == 'spouse') {
            await provider.addRelationship(
              _selectedLinkProfileId!,
              newProfileId,
              'spouse',
            );
          } else if (_linkRelationType == 'sibling') {
            await provider.addRelationship(
              _selectedLinkProfileId!,
              newProfileId,
              'sibling',
            );
          } else {
            // Parent-child
            if (_parentChildDirection == 'parent-to-child') {
              await provider.addRelationship(
                _selectedLinkProfileId!,
                newProfileId,
                'parent-child',
              );
            } else {
              await provider.addRelationship(
                newProfileId,
                _selectedLinkProfileId!,
                'parent-child',
              );
            }
          }
        }

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Member added to family tree!')),
          );
          Navigator.pop(context);
        }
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

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<FamilyProvider>(context);
    String linkTargetName = '';
    if (widget.linkProfileId != null) {
      final match = provider.profiles.firstWhere(
        (p) => p['_id'] == widget.linkProfileId,
        orElse: () => null,
      );
      if (match != null) {
        linkTargetName = match['name'] ?? 'Relative';
      }
    }

    return Scaffold(
      backgroundColor: const Color(0xFF0A0E1A),
      appBar: AppBar(
        title: Text(
          widget.editProfileId != null ? 'Edit Profile' : 'Add Family Member',
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        backgroundColor: const Color(0xFF151F32),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Photo Upload Selector
              Center(
                child: Stack(
                  children: [
                    CircleAvatar(
                      radius: 60,
                      backgroundColor: const Color(0xFF151F32),
                      backgroundImage:
                          _photoUrl != null && _photoUrl!.isNotEmpty
                          ? NetworkImage(_photoUrl!)
                          : null,
                      child: _photoUrl == null || _photoUrl!.isEmpty
                          ? Icon(
                              Icons.person_outline,
                              size: 50,
                              color: const Color(0xFF10B981).withValues(alpha: 0.8),
                            )
                          : null,
                    ),
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: Container(
                        decoration: const BoxDecoration(
                          color: Color(0xFF10B981),
                          shape: BoxShape.circle,
                        ),
                        child: _isUploadingPhoto
                            ? const Padding(
                                padding: EdgeInsets.all(8.0),
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : IconButton(
                                icon: const Icon(
                                  Icons.camera_alt_outlined,
                                  color: Colors.white,
                                  size: 20,
                                ),
                                onPressed: _pickPhoto,
                              ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),

              // Basic Info Fields
              TextFormField(
                controller: _nameController,
                style: const TextStyle(color: Colors.white),
                decoration: _inputDecoration('Full Name', Icons.person_outline),
                validator: (value) => value == null || value.isEmpty
                    ? 'Please enter a name'
                    : null,
              ),
              const SizedBox(height: 16),

              // Biography Form Field
              TextFormField(
                controller: _bioController,
                style: const TextStyle(color: Colors.white),
                maxLines: 4,
                decoration: _inputDecoration(
                  'Biography',
                  Icons.menu_book_outlined,
                ),
              ),
              const SizedBox(height: 16),

              // Gender Picker Dropdown
              if (widget.presetGender == null) ...[
                DropdownButtonFormField<String>(
                  initialValue: _gender,
                  dropdownColor: const Color(0xFF151F32),
                  style: const TextStyle(color: Colors.white),
                  decoration: _inputDecoration('Gender', Icons.wc_outlined),
                  items: ['Male', 'Female', 'Other'].map((String val) {
                    return DropdownMenuItem<String>(value: val, child: Text(val));
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _gender = val);
                  },
                ),
                const SizedBox(height: 16),
              ],
              const SizedBox(height: 16),

              // Dates Selection
              Row(
                children: [
                  Expanded(
                    child: ListTile(
                      tileColor: const Color(0xFF151F32),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      title: const Text(
                        'Birth Date',
                        style: TextStyle(
                          color: Color(0xFF94A3B8),
                          fontSize: 12,
                        ),
                      ),
                      subtitle: Text(
                        _birthDate != null
                            ? DateFormat('MMM d, yyyy').format(_birthDate!)
                            : 'Select Date',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      trailing: const Icon(
                        Icons.calendar_today,
                        color: Color(0xFF10B981),
                      ),
                      onTap: _selectBirthDate,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ListTile(
                      tileColor: const Color(0xFF151F32),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      title: const Text(
                        'Death Date',
                        style: TextStyle(
                          color: Color(0xFF94A3B8),
                          fontSize: 12,
                        ),
                      ),
                      subtitle: Text(
                        _deathDate != null
                            ? DateFormat('MMM d, yyyy').format(_deathDate!)
                            : 'Alive / Present',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      trailing: const Icon(
                        Icons.calendar_today,
                        color: Color(0xFFEC4899),
                      ),
                      onTap: _selectDeathDate,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // IF LINKING TO RELATIVE, SHOW OPTIONS
              if (widget.linkProfileId != null) ...[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(
                      0xFF1E1B4B,
                    ).withValues(alpha: 0.5), // Deep Indigo tint
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFF10B981).withValues(alpha: 0.4),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'CONNECT TO $linkTargetName',
                        style: const TextStyle(
                          color: Color(0xFF10B981),
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 12),

                      if (widget.presetRelationType != null) ...[
                        Text(
                          'Preset Link: Adding ${widget.presetGender} as ${widget.presetRelationType == 'spouse' ? 'Spouse/Partner' : widget.presetRelationType == 'sibling' ? 'Sibling' : widget.presetDirection == 'child-to-parent' ? 'Parent' : 'Child'}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ] else ...[
                        // Relationship Type Selector
                        DropdownButtonFormField<String>(
                          initialValue: _linkRelationType,
                          dropdownColor: const Color(0xFF151F32),
                          style: const TextStyle(color: Colors.white),
                          decoration: _inputDecoration(
                            'Relationship Type',
                            Icons.link,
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
                              setState(() => _linkRelationType = val);
                            }
                          },
                        ),

                        if (_linkRelationType == 'parent-child') ...[
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            initialValue: _parentChildDirection,
                            dropdownColor: const Color(0xFF151F32),
                            style: const TextStyle(color: Colors.white),
                            decoration: _inputDecoration(
                              'Relationship Direction',
                              Icons.swap_vert,
                            ),
                            items: [
                              DropdownMenuItem(
                                value: 'parent-to-child',
                                child: Text(
                                  'New person is the Child of $linkTargetName',
                                ),
                              ),
                              DropdownMenuItem(
                                value: 'child-to-parent',
                                child: Text(
                                  'New person is the Parent of $linkTargetName',
                                ),
                              ),
                            ],
                            onChanged: (val) {
                              if (val != null) {
                                setState(() => _parentChildDirection = val);
                              }
                            },
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ],

              // IF ADDING STANDALONE, SHOW LINK OPTION (if there are other profiles)
              if (widget.editProfileId == null &&
                  widget.linkProfileId == null &&
                  provider.profiles.isNotEmpty) ...[
                SwitchListTile(
                  value: _linkToExisting,
                  title: const Text(
                    'Link to an existing member',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  subtitle: const Text(
                    'Connect this new person to someone already in the tree',
                    style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12),
                  ),
                  activeThumbColor: const Color(0xFF10B981),
                  contentPadding: EdgeInsets.zero,
                  onChanged: (val) {
                    setState(() {
                      _linkToExisting = val;
                      if (val && _selectedLinkProfileId == null) {
                        _selectedLinkProfileId = provider.profiles.first['_id'];
                      }
                    });
                  },
                ),
                const SizedBox(height: 12),
                if (_linkToExisting) ...[
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFF151F32).withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: const Color(0xFF10B981).withValues(alpha: 0.4),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        DropdownButtonFormField<String>(
                          initialValue: _selectedLinkProfileId,
                          dropdownColor: const Color(0xFF151F32),
                          style: const TextStyle(color: Colors.white),
                          decoration: _inputDecoration(
                            'Select Family Member',
                            Icons.person_outline,
                          ),
                          items: provider.profiles.map((dynamic p) {
                            return DropdownMenuItem<String>(
                              value: p['_id'],
                              child: Text(p['name'] ?? ''),
                            );
                          }).toList(),
                          onChanged: (val) {
                            setState(() => _selectedLinkProfileId = val);
                          },
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          initialValue: _linkRelationType,
                          dropdownColor: const Color(0xFF151F32),
                          style: const TextStyle(color: Colors.white),
                          decoration: _inputDecoration(
                            'Relationship Type',
                            Icons.link,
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
                              setState(() => _linkRelationType = val);
                            }
                          },
                        ),
                        if (_linkRelationType == 'parent-child') ...[
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            initialValue: _parentChildDirection,
                            dropdownColor: const Color(0xFF151F32),
                            style: const TextStyle(color: Colors.white),
                            decoration: _inputDecoration(
                              'Relationship Direction',
                              Icons.swap_vert,
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: 'parent-to-child',
                                child: Text('New person is the Child'),
                              ),
                              DropdownMenuItem(
                                value: 'child-to-parent',
                                child: Text('New person is the Parent'),
                              ),
                            ],
                            onChanged: (val) {
                              if (val != null) {
                                setState(() => _parentChildDirection = val);
                              }
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ],

              // Save Button
              provider.isLoading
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
                        onPressed: _save,
                        child: Text(
                          widget.editProfileId != null
                              ? 'Save Changes'
                              : 'Add to Tree',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: Color(0xFF94A3B8)),
      prefixIcon: Icon(icon, color: const Color(0xFF94A3B8)),
      filled: true,
      fillColor: const Color(0xFF151F32),
      contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF2A364F)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF10B981), width: 2),
      ),
    );
  }

  Widget _datePickerTheme(Widget? child) {
    return Theme(
      data: Theme.of(context).copyWith(
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF10B981),
          onPrimary: Colors.white,
          surface: Color(0xFF151F32),
          onSurface: Colors.white,
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(foregroundColor: const Color(0xFFF59E0B)),
        ),
      ),
      child: child!,
    );
  }
}
