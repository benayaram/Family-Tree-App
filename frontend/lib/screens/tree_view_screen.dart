import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:flutter/services.dart';
import 'dart:ui' as ui;
import 'dart:io';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter/rendering.dart';
import '../providers/auth_provider.dart';
import '../providers/family_provider.dart';
import '../providers/chat_provider.dart';
import '../services/api_service.dart';
import 'profile_detail_screen.dart';
import 'gallery_screen.dart';
import 'add_member_screen.dart';
import 'chat_screen.dart';
import 'settings_screen.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:http/http.dart' as http;

enum TreeViewMode {
  canvas,
  hierarchy,
  timeline,
}

class TreeViewScreen extends StatefulWidget {
  const TreeViewScreen({super.key});

  @override
  State<TreeViewScreen> createState() => _TreeViewScreenState();
}

class _TreeViewScreenState extends State<TreeViewScreen> with SingleTickerProviderStateMixin {
  final TransformationController _transformationController =
      TransformationController();
  late AnimationController _animationController;
  final GlobalKey _boundaryKey = GlobalKey();
  bool _isExporting = false;
  String? _lastFocusedId;
  late Matrix4Tween _matrixTween;
  
  TreeViewMode _currentViewMode = TreeViewMode.canvas;
  final Set<String> _expandedProfileIds = {};

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _matrixTween = Matrix4Tween(
      begin: Matrix4.identity(),
      end: Matrix4.identity(),
    );
    _animationController.addListener(() {
      _transformationController.value = _matrixTween.evaluate(
        CurvedAnimation(
          parent: _animationController,
          curve: Curves.easeInOutCubic,
        ),
      );
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      if (authProvider.user != null) {
        final familyId = authProvider.user!['familyId'];
        final userId = authProvider.user!['id'];
        Provider.of<ChatProvider>(context, listen: false).initChat(familyId, userId);
      }
      Provider.of<FamilyProvider>(context, listen: false).fetchData().then((_) {
        if (!mounted) return;
        final familyProvider = Provider.of<FamilyProvider>(context, listen: false);
        final focusNode = familyProvider.selectedProfile;
        if (focusNode != null) {
          _lastFocusedId = focusNode['_id'];
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _centerOnNode(focusNode['_id'], animate: false);
          });
        }
      });
    });
  }

  @override
  void dispose() {
    _animationController.dispose();
    _transformationController.dispose();
    super.dispose();
  }

  TreeLayout _calculateLayout(FamilyProvider provider) {
    final focusNode = provider.selectedProfile;
    if (focusNode == null) {
      return TreeLayout(shiftedPositions: {}, canvasWidth: 0, canvasHeight: 0);
    }

    final parents = provider.getParents(focusNode['_id']);
    final grandparents = provider.getGrandparents(focusNode['_id']);
    final spouses = provider.getSpouses(focusNode['_id']);
    final children = provider.getChildren(focusNode['_id']);
    final siblings = provider.getSiblings(focusNode['_id']);

    final cardWidth = 170.0;
    final cardHeight = 145.0;
    final horizontalGap = 40.0;
    final verticalGap = 240.0;
    final padding = 150.0; // Padded canvas borders

    final positions = <String, Offset>{};

    final double focusY = 2 * verticalGap;
    final double parentY = focusY - verticalGap;
    final double grandparentY = parentY - verticalGap;
    final double childY = focusY + verticalGap;

    final double focusX = 0.0;
    positions[focusNode['_id']] = Offset(focusX, focusY);

    for (int i = 0; i < spouses.length; i++) {
      final sp = spouses[i];
      final x = focusX + (i + 1) * (cardWidth + horizontalGap);
      positions[sp['_id']] = Offset(x, focusY);
    }

    for (int i = 0; i < siblings.length; i++) {
      final sib = siblings[i];
      final x = focusX - (i + 1) * (cardWidth + horizontalGap);
      positions[sib['_id']] = Offset(x, focusY);
    }

    if (parents.isNotEmpty) {
      final double parentsStartX =
          focusX - (parents.length - 1) * (cardWidth + horizontalGap) / 2;
      for (int i = 0; i < parents.length; i++) {
        final p = parents[i];
        final x = parentsStartX + i * (cardWidth + horizontalGap);
        positions[p['_id']] = Offset(x, parentY);
      }
    }

    if (grandparents.isNotEmpty) {
      final double gpStartX =
          focusX - (grandparents.length - 1) * (cardWidth + horizontalGap) / 2;
      for (int i = 0; i < grandparents.length; i++) {
        final gp = grandparents[i];
        final x = gpStartX + i * (cardWidth + horizontalGap);
        positions[gp['_id']] = Offset(x, grandparentY);
      }
    }

    if (children.isNotEmpty) {
      final double childrenStartX =
          focusX - (children.length - 1) * (cardWidth + horizontalGap) / 2;
      for (int i = 0; i < children.length; i++) {
        final child = children[i];
        final x = childrenStartX + i * (cardWidth + horizontalGap);
        positions[child['_id']] = Offset(x, childY);
      }
    }

    double minX = double.infinity;
    double maxX = -double.infinity;
    double minY = double.infinity;
    double maxY = -double.infinity;

    positions.forEach((id, offset) {
      if (offset.dx < minX) minX = offset.dx;
      if (offset.dx > maxX) maxX = offset.dx;
      if (offset.dy < minY) minY = offset.dy;
      if (offset.dy > maxY) maxY = offset.dy;
    });

    // Enforce a minimum canvas width and height to prevent locks/grey spots in InteractiveViewer
    final minCanvasSize = 3000.0;
    double canvasWidth = (maxX - minX) + cardWidth + 2 * padding;
    double canvasHeight = (maxY - minY) + cardHeight + 2 * padding;

    if (canvasWidth < minCanvasSize) canvasWidth = minCanvasSize;
    if (canvasHeight < minCanvasSize) canvasHeight = minCanvasSize;

    // Shift all positions to center the tree's bounding box exactly within the canvas
    final double shiftX = (canvasWidth - (maxX - minX + cardWidth)) / 2 - minX;
    final double shiftY = (canvasHeight - (maxY - minY + cardHeight)) / 2 - minY;

    final shiftedPositions = <String, Offset>{};
    positions.forEach((id, offset) {
      shiftedPositions[id] = Offset(
        offset.dx + shiftX,
        offset.dy + shiftY,
      );
    });

    return TreeLayout(
      shiftedPositions: shiftedPositions,
      canvasWidth: canvasWidth,
      canvasHeight: canvasHeight,
    );
  }

  void _centerOnNode(String nodeId, {bool animate = true}) {
    if (!mounted) return;
    final familyProvider = Provider.of<FamilyProvider>(context, listen: false);
    final layout = _calculateLayout(familyProvider);
    if (!layout.shiftedPositions.containsKey(nodeId)) return;

    final nodeOffset = layout.shiftedPositions[nodeId]!;
    final renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox == null) return;

    final viewportWidth = renderBox.size.width;
    final viewportHeight = renderBox.size.height;

    final cardWidth = 170.0;
    final cardHeight = 145.0;

    final nodeCenterX = nodeOffset.dx + cardWidth / 2;
    final nodeCenterY = nodeOffset.dy + cardHeight / 2;

    final double tx = (viewportWidth / 2) - nodeCenterX;
    final double ty = (viewportHeight / 2) - nodeCenterY;

    final targetMatrix = Matrix4.translationValues(tx, ty, 0.0);

    if (animate) {
      _matrixTween.begin = _transformationController.value;
      _matrixTween.end = targetMatrix;
      _animationController.forward(from: 0.0);
    } else {
      _transformationController.value = targetMatrix;
    }
  }

  @override
  Widget build(BuildContext context) {
    final familyProvider = Provider.of<FamilyProvider>(context);
    final authProvider = Provider.of<AuthProvider>(context);
    final chatProvider = Provider.of<ChatProvider>(context);
    final user = authProvider.user;
    final isAdmin = user?['role'] == 'admin';

    // Auto-centering when focused node changes
    final focusNode = familyProvider.selectedProfile;
    if (focusNode != null && focusNode['_id'] != _lastFocusedId) {
      _lastFocusedId = focusNode['_id'];
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _centerOnNode(focusNode['_id'], animate: true);
      });
    }

    return Scaffold(
      backgroundColor: const Color(0xFF0A0E1A), // Cosmic Dark Background
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isAdmin ? 'Family Tree (Admin)' : 'Family Tree',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 18,
                color: Colors.white,
              ),
            ),
            if (user != null)
              Row(
                children: [
                  Text(
                    'Code: ${user['familyId']}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF94A3B8),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.copy,
                      size: 12,
                      color: Color(0xFF10B981),
                    ),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: user['familyId']));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Family Code copied to clipboard!'),
                        ),
                      );
                    },
                  ),
                ],
              ),
          ],
        ),
        backgroundColor: const Color(0xFF151F32), // Deep Slate Navy
        elevation: 0,
        actions: [
          // Export Button
          if (familyProvider.profiles.isNotEmpty)
            PopupMenuButton<String>(
              icon: _isExporting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        color: Color(0xFF10B981),
                        strokeWidth: 2,
                      ),
                    )
                  : const Icon(Icons.share, color: Color(0xFF10B981)),
              tooltip: 'Export Options',
              onSelected: (value) {
                if (value == 'image') {
                  _exportTree();
                } else if (value == 'pdf') {
                  _exportTreeAsPdf();
                }
              },
              color: const Color(0xFF151F32),
              itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                const PopupMenuItem<String>(
                  value: 'image',
                  child: Row(
                    children: [
                      Icon(Icons.image_outlined, color: Color(0xFF10B981)),
                      SizedBox(width: 8),
                      Text('Export as Image', style: TextStyle(color: Colors.white)),
                    ],
                  ),
                ),
                const PopupMenuItem<String>(
                  value: 'pdf',
                  child: Row(
                    children: [
                      Icon(Icons.picture_as_pdf_outlined, color: Color(0xFFF59E0B)),
                      SizedBox(width: 8),
                      Text('Export as PDF', style: TextStyle(color: Colors.white)),
                    ],
                  ),
                ),
              ],
            ),
          // Search Button
          IconButton(
            icon: const Icon(Icons.search, color: Color(0xFF10B981)),
            tooltip: 'Search Member',
            onPressed: () {
              showSearch(
                context: context,
                delegate: FamilyMemberSearchDelegate(
                  profiles: familyProvider.profiles,
                  onSelect: (id) {
                    familyProvider.selectProfile(id);
                  },
                ),
              );
            },
          ),
          // Chat Button
          IconButton(
            icon: Badge(
              label: Text('${chatProvider.totalUnreadCount}'),
              isLabelVisible: chatProvider.totalUnreadCount > 0,
              backgroundColor: Colors.redAccent,
              child: const Icon(
                Icons.chat_bubble_outline,
                color: Color(0xFF10B981),
              ),
            ),
            tooltip: 'Family Chat',
            onPressed: () {
              if (user != null) {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) =>
                        ChatScreen(familyId: user['familyId']),
                  ),
                );
              }
            },
          ),
          // Settings Button
          IconButton(
            icon: const Icon(Icons.settings, color: Color(0xFF10B981)),
            tooltip: 'Settings & Profile',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const SettingsScreen()),
              );
            },
          ),
        ],
      ),
      body: familyProvider.isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF10B981)),
            )
          : familyProvider.profiles.isEmpty
          ? _buildEmptyTree(isAdmin)
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 16.0),
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF151F32),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 4.0, vertical: 4.0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildViewTabButton(TreeViewMode.canvas, Icons.schema_outlined, 'Interactive Canvas'),
                        _buildViewTabButton(TreeViewMode.hierarchy, Icons.account_tree_outlined, 'Generational List'),
                        _buildViewTabButton(TreeViewMode.timeline, Icons.timeline_outlined, 'Lifespan Timeline'),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: _buildSelectedView(familyProvider),
                ),
              ],
            ),
      floatingActionButton: (familyProvider.profiles.isEmpty || !isAdmin)
          ? null
          : FloatingActionButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const AddMemberScreen(),
                  ),
                );
              },
              backgroundColor: const Color(0xFF10B981),
              tooltip: 'Add Family Member',
              child: const Icon(Icons.person_add_alt_1, color: Colors.white),
            ),
    );
  }

  // Visual layout of the tree
  Widget _buildTreeView(FamilyProvider provider) {
    final focusNode = provider.selectedProfile;
    if (focusNode == null) {
      return const Center(
        child: Text(
          'Please select or add a family member.',
          style: TextStyle(color: Colors.white),
        ),
      );
    }

    final layout = _calculateLayout(provider);
    final shiftedPositions = layout.shiftedPositions;
    final canvasWidth = layout.canvasWidth;
    final canvasHeight = layout.canvasHeight;

    final spouses = provider.getSpouses(focusNode['_id']);
    final siblings = provider.getSiblings(focusNode['_id']);

    // Raw layout configuration
    final cardWidth = 170.0;
    final cardHeight = 145.0;

    return InteractiveViewer(
      transformationController: _transformationController,
      boundaryMargin: const EdgeInsets.all(1000),
      minScale: 0.2,
      maxScale: 2.0,
      constrained: false, // Key to allow free pan/zoom on custom sized canvas
      child: RepaintBoundary(
        key: _boundaryKey,
        child: Container(
          color: const Color(0xFF0A0E1A), // Cosmic Dark Background
          width: canvasWidth,
          height: canvasHeight,
          child: Stack(
            children: [
              // CustomPaint connector lines
              CustomPaint(
                size: Size(canvasWidth, canvasHeight),
                painter: FamilyTreePainter(
                  relationships: provider.relationships,
                  positions: shiftedPositions,
                  cardWidth: cardWidth,
                  cardHeight: cardHeight,
                ),
              ),
              // Positioned member cards
              ...shiftedPositions.entries.map((entry) {
                final member = provider.profiles.firstWhere(
                  (p) => p['_id'] == entry.key,
                );
                final offset = entry.value;
                final isFocus = member['_id'] == focusNode['_id'];
                final isSpouse = spouses.any((s) => s['_id'] == member['_id']);
                final isSibling = siblings.any(
                  (s) => s['_id'] == member['_id'],
                );

                return Positioned(
                  left: offset.dx,
                  top: offset.dy,
                  child: _buildMemberCard(
                    member,
                    provider,
                    isFocus: isFocus,
                    isSpouse: isSpouse,
                    isSibling: isSibling,
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMemberCard(
    dynamic member,
    FamilyProvider provider, {
    bool isFocus = false,
    bool isSpouse = false,
    bool isSibling = false,
  }) {
    final gender = member['gender'] ?? 'Other';
    final photoUrl = ApiService.transformCloudinaryUrl(
      member['cloudinaryPhotoUrl'] ?? '',
      isAvatar: true,
    );
    final name = member['name'] ?? 'Unknown';

    Color genderColor;
    if (gender == 'Male') {
      genderColor = const Color(0xFF0EA5E9); // Sky Blue
    } else if (gender == 'Female') {
      genderColor = const Color(0xFFEC4899); // Vibrant Pink
    } else {
      genderColor = const Color(0xFF64748B); // Slate
    }

    final birthDateStr = member['birthDate'] != null
        ? DateFormat('yyyy').format(DateTime.parse(member['birthDate']))
        : '?';
    final deathDateStr = member['deathDate'] != null
        ? DateFormat('yyyy').format(DateTime.parse(member['deathDate']))
        : 'Present';

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => GalleryScreen(
              profileId: member['_id'],
              profileName: member['name'] ?? 'Family Member',
            ),
          ),
        );
      },
      onDoubleTap: () {
        provider.selectProfile(member['_id']);
      },
      child: Container(
        width: 170,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isFocus
              ? const Color(0xFF0B3F2E) // Deep Emerald Slate for Focus
              : const Color(0xFF151F32), // Deep Navy Slate
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isFocus
                ? const Color(0xFF10B981) // Emerald Border
                : genderColor.withValues(alpha: 0.5),
            width: isFocus ? 2.5 : 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: isFocus
                  ? const Color(0xFF10B981).withValues(alpha: 0.25)
                  : Colors.black.withValues(alpha: 0.2),
              blurRadius: isFocus ? 12 : 6,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          children: [
            // Circular Avatar or Initials
            CircleAvatar(
              radius: 30,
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
                      size: 28,
                    )
                  : null,
            ),
            const SizedBox(height: 10),
            Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white,
                fontWeight: isFocus ? FontWeight.bold : FontWeight.w600,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '$birthDateStr - $deathDateStr',
              style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11),
            ),
            const SizedBox(height: 8),
            // Actions Row inside Card
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => GalleryScreen(
                          profileId: member['_id'],
                          profileName: member['name'] ?? 'Family Member',
                        ),
                      ),
                    );
                  },
                  child: const Text(
                    'Details',
                    style: TextStyle(
                      color: Color(0xFF10B981),
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (!isFocus) ...[
                  const SizedBox(width: 8),
                  const Text(
                    '|',
                    style: TextStyle(color: Color(0xFF2A364F), fontSize: 11),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () {
                      provider.selectProfile(member['_id']);
                    },
                    child: const Text(
                      'Refocus',
                      style: TextStyle(
                        color: Color(0xFFF59E0B),
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  // Empty tree visual layout
  Widget _buildEmptyTree(bool isAdmin) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.people_outline,
              size: 96,
              color: Color(0xFF2A364F),
            ),
            const SizedBox(height: 24),
            const Text(
              'Your Family Tree is Empty',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              isAdmin
                  ? 'Get started by adding the first member of your family tree (e.g. yourself, a parent, or grandparent).'
                  : 'There are no members in this family tree yet. Please wait for an admin to add them.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, color: Color(0xFF94A3B8)),
            ),
            const SizedBox(height: 32),
            if (isAdmin)
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const AddMemberScreen(),
                    ),
                  );
                },
                icon: const Icon(Icons.add, color: Colors.white),
                label: const Text(
                  'Add First Member',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF10B981),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 16,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _exportTree() async {
    setState(() {
      _isExporting = true;
    });

    try {
      // Small delay to let the UI settle
      await Future.delayed(const Duration(milliseconds: 300));

      final boundary =
          _boundaryKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary == null) {
        throw Exception('Repaint boundary not found');
      }

      final image = await boundary.toImage(pixelRatio: 2.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);

      if (byteData == null) {
        throw Exception('Failed to get byte data from image');
      }

      final pngBytes = byteData.buffer.asUint8List();

      final tempDir = await getTemporaryDirectory();
      final filePath =
          '${tempDir.path}/family_tree_${DateTime.now().millisecondsSinceEpoch}.png';
      final file = File(filePath);
      await file.writeAsBytes(pngBytes);

      await Share.shareXFiles([
        XFile(filePath),
      ], text: 'Check out our Family Tree!');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to export tree: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isExporting = false;
        });
      }
    }
  }

  Future<void> _exportTreeAsPdf() async {
    setState(() {
      _isExporting = true;
    });

    try {
      // Pre-capture providers and context-dependent data before async gap
      final familyProvider = Provider.of<FamilyProvider>(context, listen: false);
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final user = authProvider.user;
      final familyCode = user?['familyId'] ?? 'Unknown';

      // 1. Capture the high-res uncompressed image of the tree boundary
      await Future.delayed(const Duration(milliseconds: 300));

      final boundary =
          _boundaryKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary == null) {
        throw Exception('Repaint boundary not found');
      }

      // pixelRatio 4.0 ensures high-resolution, uncompressed quality vector capture
      final image = await boundary.toImage(pixelRatio: 4.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);

      if (byteData == null) {
        throw Exception('Failed to capture tree image');
      }

      final pngBytes = byteData.buffer.asUint8List();

      // 2. Create the PDF document
      final pdfDoc = pw.Document();

      // Page 1: Landscape tree diagram
      final pdfImage = pw.MemoryImage(pngBytes);
      pdfDoc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4.copyWith(
            width: PdfPageFormat.a4.height,
            height: PdfPageFormat.a4.width,
          ), // Landscape A4
          margin: const pw.EdgeInsets.all(16),
          build: (pw.Context context) {
            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'Family Tree Diagram',
                      style: pw.TextStyle(
                        fontSize: 20,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.Text(
                      'Code: $familyCode  •  Date: ${DateFormat('yyyy-MM-dd').format(DateTime.now())}',
                      style: const pw.TextStyle(
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
                pw.Divider(thickness: 1),
                pw.Expanded(
                  child: pw.Center(
                    child: pw.Image(pdfImage, fit: pw.BoxFit.contain),
                  ),
                ),
              ],
            );
          },
        ),
      );

      // Page 2+: Portrait Family Registry Directory
      final List<dynamic> sortedProfiles = List.from(familyProvider.profiles)
        ..sort((a, b) => (a['name'] ?? '').compareTo(b['name'] ?? ''));

      // Helper to fetch relative names for display in the PDF registry
      String getNamesList(List<dynamic> relatives) {
        if (relatives.isEmpty) return 'None';
        return relatives.map((r) => r['name'] ?? '').join(', ');
      }

      // Download all profile pictures in background with fallback
      final Map<String, Uint8List?> profilePictures = {};
      for (var profile in sortedProfiles) {
        final photoUrl = ApiService.transformCloudinaryUrl(
          profile['cloudinaryPhotoUrl'] ?? '',
          isAvatar: true,
        );
        if (photoUrl.isNotEmpty) {
          try {
            final res = await http.get(Uri.parse(photoUrl)).timeout(const Duration(seconds: 2));
            if (res.statusCode == 200) {
              profilePictures[profile['_id']] = res.bodyBytes;
            }
          } catch (_) {}
        }
      }

      pdfDoc.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(32),
          header: (pw.Context context) {
            return pw.Container(
              alignment: pw.Alignment.centerRight,
              margin: const pw.EdgeInsets.only(bottom: 20),
              child: pw.Text(
                'Family Registry Directory  •  Page ${context.pageNumber} of ${context.pagesCount}',
                style: const pw.TextStyle(fontSize: 9),
              ),
            );
          },
          build: (pw.Context context) {
            return [
              pw.Header(
                level: 0,
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'Family Member Directory',
                      style: pw.TextStyle(
                        fontSize: 24,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.Text(
                      'Total Members: ${sortedProfiles.length}',
                      style: pw.TextStyle(
                        fontSize: 12,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 16),
              ...sortedProfiles.map((profile) {
                final id = profile['_id'];
                final name = profile['name'] ?? 'Unknown';
                final gender = profile['gender'] ?? 'Other';
                final bio = profile['bio'] ?? 'No biography written.';
                
                final birthDateStr = profile['birthDate'] != null
                    ? DateFormat('MMMM d, yyyy').format(DateTime.parse(profile['birthDate']))
                    : 'Unknown';
                final deathDateStr = profile['deathDate'] != null
                    ? DateFormat('MMMM d, yyyy').format(DateTime.parse(profile['deathDate']))
                    : 'Present';

                final parents = familyProvider.getParents(id);
                final spouses = familyProvider.getSpouses(id);
                final siblings = familyProvider.getSiblings(id);
                final children = familyProvider.getChildren(id);

                final picBytes = profilePictures[id];
                final pw.ImageProvider? avatarImage = picBytes != null ? pw.MemoryImage(picBytes) : null;

                return pw.Container(
                  margin: const pw.EdgeInsets.only(bottom: 24),
                  padding: const pw.EdgeInsets.all(12),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: PdfColors.grey300),
                    borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Row(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          // Avatar picture
                          pw.Container(
                            width: 60,
                            height: 60,
                            decoration: pw.BoxDecoration(
                              shape: pw.BoxShape.circle,
                              color: PdfColors.grey200,
                            ),
                            child: avatarImage != null
                                ? pw.ClipOval(
                                    child: pw.Image(avatarImage, fit: pw.BoxFit.cover),
                                  )
                                : pw.Center(
                                    child: pw.Text(
                                      name.substring(0, name.isNotEmpty ? 1 : 0).toUpperCase(),
                                      style: pw.TextStyle(
                                        fontSize: 20,
                                        fontWeight: pw.FontWeight.bold,
                                        color: PdfColors.grey600,
                                      ),
                                    ),
                                  ),
                          ),
                          pw.SizedBox(width: 16),
                          pw.Expanded(
                            child: pw.Column(
                              crossAxisAlignment: pw.CrossAxisAlignment.start,
                              children: [
                                pw.Text(
                                  name,
                                  style: pw.TextStyle(
                                    fontSize: 16,
                                    fontWeight: pw.FontWeight.bold,
                                  ),
                                ),
                                pw.SizedBox(height: 4),
                                pw.Text(
                                  'Gender: $gender  •  Born: $birthDateStr  •  Died: $deathDateStr',
                                  style: const pw.TextStyle(
                                    fontSize: 10,
                                    color: PdfColors.grey700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      pw.SizedBox(height: 12),
                      pw.Text(
                        'Biography:',
                        style: pw.TextStyle(
                          fontSize: 11,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.only(left: 8, top: 4, bottom: 8),
                        child: pw.Text(
                          bio,
                          style: pw.TextStyle(
                            fontSize: 10,
                            fontStyle: pw.FontStyle.italic,
                          ),
                        ),
                      ),
                      pw.Divider(thickness: 0.5, color: PdfColors.grey400),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        'Family Connections:',
                        style: pw.TextStyle(
                          fontSize: 11,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Row(
                        children: [
                          pw.Expanded(
                            child: pw.Text(
                              'Parents: ${getNamesList(parents)}',
                              style: const pw.TextStyle(fontSize: 9),
                            ),
                          ),
                          pw.Expanded(
                            child: pw.Text(
                              'Spouses: ${getNamesList(spouses)}',
                              style: const pw.TextStyle(fontSize: 9),
                            ),
                          ),
                        ],
                      ),
                      pw.SizedBox(height: 2),
                      pw.Row(
                        children: [
                          pw.Expanded(
                            child: pw.Text(
                              'Siblings: ${getNamesList(siblings)}',
                              style: const pw.TextStyle(fontSize: 9),
                            ),
                          ),
                          pw.Expanded(
                            child: pw.Text(
                              'Children: ${getNamesList(children)}',
                              style: const pw.TextStyle(fontSize: 9),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              }),
            ];
          },
        ),
      );

      // Save PDF to temp directory
      final tempDir = await getTemporaryDirectory();
      final filePath =
          '${tempDir.path}/family_history_${DateTime.now().millisecondsSinceEpoch}.pdf';
      final file = File(filePath);
      await file.writeAsBytes(await pdfDoc.save());

      // Share PDF
      await Share.shareXFiles([
        XFile(filePath),
      ], text: 'Check out our Family Tree & Member Registry Directory PDF!');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to export PDF: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isExporting = false;
        });
      }
    }
  }

  Widget _buildViewTabButton(TreeViewMode mode, IconData icon, String label) {
    final isActive = _currentViewMode == mode;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            _currentViewMode = mode;
          });
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isActive ? const Color(0xFF10B981) : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                color: isActive ? Colors.white : const Color(0xFF94A3B8),
                size: 20,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  color: isActive ? Colors.white : const Color(0xFF94A3B8),
                  fontSize: 11,
                  fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSelectedView(FamilyProvider provider) {
    switch (_currentViewMode) {
      case TreeViewMode.canvas:
        return _buildTreeView(provider);
      case TreeViewMode.hierarchy:
        return _buildHierarchyListView(provider);
      case TreeViewMode.timeline:
        return _buildTimelineView(provider);
    }
  }

  Widget _buildHierarchyListView(FamilyProvider provider) {
    // Identify roots: profiles that do not have a parent-child relationship pointing to them
    final childIds = provider.relationships
        .where((r) => r['relationType'] == 'parent-child')
        .map((r) => r['targetId'] as String)
        .toSet();

    final roots = provider.profiles.where((p) => !childIds.contains(p['_id'])).toList();

    if (roots.isEmpty && provider.profiles.isNotEmpty) {
      roots.add(provider.profiles.first);
    }

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      children: roots.map((root) => _buildHierarchyNode(root, provider, 0, <String>{})).toList(),
    );
  }

  Widget _buildHierarchyNode(dynamic profile, FamilyProvider provider, int depth, Set<String> visited) {
    final id = profile['_id'] as String;
    if (visited.contains(id)) {
      return const SizedBox.shrink(); // Avoid loops
    }
    visited.add(id);

    final spouses = provider.getSpouses(id);
    final children = provider.getChildren(id);
    final isExpanded = _expandedProfileIds.contains(id);
    final isSelected = provider.selectedProfileId == id;

    final gender = profile['gender'] ?? 'Other';
    Color genderColor;
    if (gender == 'Male') {
      genderColor = const Color(0xFF0EA5E9);
    } else if (gender == 'Female') {
      genderColor = const Color(0xFFEC4899);
    } else {
      genderColor = const Color(0xFF64748B);
    }

    final photoUrl = ApiService.transformCloudinaryUrl(
      profile['cloudinaryPhotoUrl'] ?? '',
      isAvatar: true,
    );

    final birthDateStr = profile['birthDate'] != null
        ? DateFormat('yyyy').format(DateTime.parse(profile['birthDate']))
        : '?';
    final deathDateStr = profile['deathDate'] != null
        ? DateFormat('yyyy').format(DateTime.parse(profile['deathDate']))
        : 'Present';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(left: depth * 20.0, top: 4, bottom: 4),
          child: Container(
            decoration: BoxDecoration(
              color: isSelected ? const Color(0xFF0B3F2E) : const Color(0xFF151F32).withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isSelected ? const Color(0xFF10B981) : Colors.transparent,
                width: 1,
              ),
            ),
            child: ListTile(
              dense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              leading: GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => GalleryScreen(
                        profileId: id,
                        profileName: profile['name'] ?? 'Family Member',
                      ),
                    ),
                  );
                },
                child: CircleAvatar(
                  radius: 18,
                  backgroundColor: genderColor.withValues(alpha: 0.2),
                  backgroundImage: photoUrl.isNotEmpty ? NetworkImage(photoUrl) : null,
                  child: photoUrl.isEmpty
                      ? Icon(
                          gender == 'Male'
                              ? Icons.male
                              : gender == 'Female'
                                  ? Icons.female
                                  : Icons.person_outline,
                          color: genderColor,
                          size: 18,
                        )
                      : null,
                ),
              ),
              title: Row(
                children: [
                  Expanded(
                    child: RichText(
                      text: TextSpan(
                        text: profile['name'] ?? 'Unknown',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                          fontSize: 14,
                        ),
                        children: [
                          if (spouses.isNotEmpty)
                            TextSpan(
                              text: '   ⚭ ${spouses.map((s) => s['name'] ?? 'Unknown').join(', ')}',
                              style: const TextStyle(
                                color: Color(0xFFF59E0B),
                                fontSize: 12,
                                fontWeight: FontWeight.normal,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  Text(
                    '($birthDateStr - $deathDateStr)',
                    style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11),
                  ),
                ],
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.center_focus_strong_outlined, size: 18, color: Color(0xFF10B981)),
                    tooltip: 'Refocus Canvas',
                    onPressed: () {
                      provider.selectProfile(id);
                      setState(() {
                        _currentViewMode = TreeViewMode.canvas;
                      });
                    },
                  ),
                  if (children.isNotEmpty)
                    IconButton(
                      icon: Icon(
                        isExpanded ? Icons.keyboard_arrow_down : Icons.keyboard_arrow_right,
                        color: Colors.white70,
                        size: 20,
                      ),
                      onPressed: () {
                        setState(() {
                          if (isExpanded) {
                            _expandedProfileIds.remove(id);
                          } else {
                            _expandedProfileIds.add(id);
                          }
                        });
                      },
                    )
                  else
                    const SizedBox(width: 48),
                ],
              ),
            ),
          ),
        ),
        if (children.isNotEmpty && isExpanded)
          ...children.map((child) => _buildHierarchyNode(child, provider, depth + 1, Set.from(visited))),
      ],
    );
  }

  Widget _buildTimelineView(FamilyProvider provider) {
    final datedProfiles = provider.profiles.where((p) => p['birthDate'] != null).toList();
    final undatedProfiles = provider.profiles.where((p) => p['birthDate'] == null).toList();

    datedProfiles.sort((a, b) {
      final dateA = DateTime.parse(a['birthDate']);
      final dateB = DateTime.parse(b['birthDate']);
      return dateA.compareTo(dateB);
    });

    final sortedProfiles = [...datedProfiles, ...undatedProfiles];

    if (sortedProfiles.isEmpty) {
      return const Center(
        child: Text(
          'No profiles available',
          style: TextStyle(color: Colors.white),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      itemCount: sortedProfiles.length,
      itemBuilder: (context, index) {
        final profile = sortedProfiles[index];
        final id = profile['_id'];
        final isSelected = provider.selectedProfileId == id;
        final name = profile['name'] ?? 'Unknown';
        final gender = profile['gender'] ?? 'Other';
        final bio = profile['bio'] ?? '';

        final photoUrl = ApiService.transformCloudinaryUrl(
          profile['cloudinaryPhotoUrl'] ?? '',
          isAvatar: true,
        );

        Color genderColor;
        if (gender == 'Male') {
          genderColor = const Color(0xFF0EA5E9);
        } else if (gender == 'Female') {
          genderColor = const Color(0xFFEC4899);
        } else {
          genderColor = const Color(0xFF64748B);
        }

        final birthDate = profile['birthDate'] != null ? DateTime.parse(profile['birthDate']) : null;
        final deathDate = profile['deathDate'] != null ? DateTime.parse(profile['deathDate']) : null;

        String yearStr = '?';
        String lifespanStr = '';
        String ageStr = '';

        if (birthDate != null) {
          yearStr = DateFormat('yyyy').format(birthDate);
          final birthFormat = DateFormat('MMM d, yyyy').format(birthDate);
          if (deathDate != null) {
            final deathFormat = DateFormat('MMM d, yyyy').format(deathDate);
            lifespanStr = '$birthFormat - $deathFormat';
            final age = deathDate.year - birthDate.year;
            ageStr = 'Lived $age years';
          } else {
            lifespanStr = '$birthFormat - Present';
            final age = DateTime.now().year - birthDate.year;
            ageStr = '$age years old';
          }
        } else {
          lifespanStr = 'Lifespan details unknown';
        }

        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 60,
                child: Padding(
                  padding: const EdgeInsets.only(top: 8.0),
                  child: Text(
                    yearStr,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: birthDate != null ? const Color(0xFF10B981) : const Color(0xFF64748B),
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Column(
                children: [
                  const SizedBox(height: 12),
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: isSelected ? const Color(0xFF10B981) : const Color(0xFF151F32),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color(0xFF10B981),
                        width: 2,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Container(
                      width: 2,
                      color: const Color(0xFF2A364F),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 16.0),
                  child: GestureDetector(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => GalleryScreen(
                            profileId: id,
                            profileName: name,
                          ),
                        ),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isSelected ? const Color(0xFF0B3F2E) : const Color(0xFF151F32),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isSelected ? const Color(0xFF10B981) : Colors.transparent,
                          width: 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 24,
                            backgroundColor: genderColor.withValues(alpha: 0.2),
                            backgroundImage: photoUrl.isNotEmpty ? NetworkImage(photoUrl) : null,
                            child: photoUrl.isEmpty
                                ? Icon(
                                    gender == 'Male'
                                        ? Icons.male
                                        : gender == 'Female'
                                            ? Icons.female
                                            : Icons.person_outline,
                                    color: genderColor,
                                    size: 24,
                                  )
                                : null,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  name,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  lifespanStr,
                                  style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11),
                                ),
                                if (ageStr.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    ageStr,
                                    style: const TextStyle(color: Color(0xFF10B981), fontSize: 11, fontWeight: FontWeight.w600),
                                  ),
                                ],
                                if (bio.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    bio,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(color: Color(0xFF64748B), fontSize: 11, fontStyle: FontStyle.italic),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.center_focus_strong_outlined, size: 20, color: Color(0xFF10B981)),
                            tooltip: 'Refocus Canvas',
                            onPressed: () {
                              provider.selectProfile(id);
                              setState(() {
                                _currentViewMode = TreeViewMode.canvas;
                              });
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class FamilyMemberSearchDelegate extends SearchDelegate<String?> {
  final List<dynamic> profiles;
  final Function(String) onSelect;

  FamilyMemberSearchDelegate({required this.profiles, required this.onSelect});

  @override
  ThemeData appBarTheme(BuildContext context) {
    return Theme.of(context).copyWith(
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF151F32),
        iconTheme: IconThemeData(color: Colors.white),
      ),
      inputDecorationTheme: const InputDecorationTheme(
        hintStyle: TextStyle(color: Color(0xFF94A3B8)),
        border: InputBorder.none,
      ),
      textTheme: const TextTheme(
        titleLarge: TextStyle(color: Colors.white, fontSize: 18),
      ),
    );
  }

  @override
  List<Widget>? buildActions(BuildContext context) {
    return [
      IconButton(
        icon: const Icon(Icons.clear),
        onPressed: () {
          query = '';
        },
      ),
    ];
  }

  @override
  Widget? buildLeading(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.arrow_back),
      onPressed: () {
        close(context, null);
      },
    );
  }

  @override
  Widget buildResults(BuildContext context) {
    return buildSuggestions(context);
  }

  @override
  Widget buildSuggestions(BuildContext context) {
    final suggestions = profiles.where((p) {
      final name = (p['name'] ?? '').toString().toLowerCase();
      return name.contains(query.toLowerCase());
    }).toList();

    if (suggestions.isEmpty) {
      return Container(
        color: const Color(0xFF0A0E1A),
        child: const Center(
          child: Text(
            'No members found',
            style: TextStyle(color: Color(0xFF94A3B8), fontSize: 16),
          ),
        ),
      );
    }

    return Container(
      color: const Color(0xFF0A0E1A),
      child: ListView.builder(
        itemCount: suggestions.length,
        itemBuilder: (context, index) {
          final profile = suggestions[index];
          final photoUrl = ApiService.transformCloudinaryUrl(
            profile['cloudinaryPhotoUrl'] ?? '',
            isAvatar: true,
          );
          return ListTile(
            leading: CircleAvatar(
              backgroundColor: const Color(0xFF151F32),
              backgroundImage: photoUrl.isNotEmpty
                  ? NetworkImage(photoUrl)
                  : null,
              child: photoUrl.isEmpty
                  ? const Icon(Icons.person, color: Colors.white54)
                  : null,
            ),
            title: Text(
              profile['name'] ?? '',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
            subtitle: Text(
              profile['gender'] ?? '',
              style: const TextStyle(color: Color(0xFF94A3B8)),
            ),
            onTap: () {
              onSelect(profile['_id']);
              close(context, profile['_id']);
            },
          );
        },
      ),
    );
  }
}

class FamilyTreePainter extends CustomPainter {
  final List<dynamic> relationships;
  final Map<String, Offset> positions;
  final double cardWidth;
  final double cardHeight;

  FamilyTreePainter({
    required this.relationships,
    required this.positions,
    required this.cardWidth,
    required this.cardHeight,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color =
          const Color(0xFF475569) // Slate grey connector lines
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    for (var rel in relationships) {
      final sourceId = rel['sourceId'];
      final targetId = rel['targetId'];

      if (positions.containsKey(sourceId) && positions.containsKey(targetId)) {
        final parentPos = positions[sourceId]!;
        final childPos = positions[targetId]!;

        if (rel['relationType'] == 'parent-child') {
          // Draw vertical bezier curve from bottom center of parent to top center of child
          final start = Offset(
            parentPos.dx + cardWidth / 2,
            parentPos.dy + cardHeight,
          );
          final end = Offset(childPos.dx + cardWidth / 2, childPos.dy);

          final path = Path()..moveTo(start.dx, start.dy);

          // Control points to make a smooth vertical S-curve
          final double dyControl = (end.dy - start.dy) / 2;
          path.cubicTo(
            start.dx,
            start.dy + dyControl,
            end.dx,
            end.dy - dyControl,
            end.dx,
            end.dy,
          );

          canvas.drawPath(
            path,
            paint..color = const Color(0xFF10B981),
          ); // Emerald Green curves for lineage
        } else if (rel['relationType'] == 'spouse') {
          // Draw horizontal connection between spouses
          final bool isSourceLeft = parentPos.dx < childPos.dx;
          final leftPos = isSourceLeft ? parentPos : childPos;
          final rightPos = isSourceLeft ? childPos : parentPos;

          final start = Offset(
            leftPos.dx + cardWidth,
            leftPos.dy + cardHeight / 2,
          );
          final end = Offset(rightPos.dx, rightPos.dy + cardHeight / 2);

          final path = Path()
            ..moveTo(start.dx, start.dy)
            ..lineTo(end.dx, end.dy);

          canvas.drawPath(
            path,
            paint..color = const Color(0xFFF59E0B),
          ); // Amber Gold line for spouses
        } else if (rel['relationType'] == 'sibling') {
          // Draw connection between siblings
          final bool isSourceLeft = parentPos.dx < childPos.dx;
          final leftPos = isSourceLeft ? parentPos : childPos;
          final rightPos = isSourceLeft ? childPos : parentPos;

          final start = Offset(
            leftPos.dx + cardWidth,
            leftPos.dy + cardHeight / 2,
          );
          final end = Offset(rightPos.dx, rightPos.dy + cardHeight / 2);

          final path = Path()
            ..moveTo(start.dx, start.dy)
            ..lineTo(end.dx, end.dy);

          canvas.drawPath(
            path,
            paint..color = const Color(0xFF06B6D4),
          ); // Cyan line for siblings
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant FamilyTreePainter oldDelegate) {
    return oldDelegate.positions != positions ||
        oldDelegate.relationships != relationships;
  }
}

class TreeLayout {
  final Map<String, Offset> shiftedPositions;
  final double canvasWidth;
  final double canvasHeight;

  TreeLayout({
    required this.shiftedPositions,
    required this.canvasWidth,
    required this.canvasHeight,
  });
}
