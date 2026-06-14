import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../providers/family_provider.dart';
import '../providers/chat_provider.dart';
import '../services/api_service.dart';
import 'document_viewer_screen.dart';
import 'profile_detail_screen.dart';

class GalleryScreen extends StatefulWidget {
  final String profileId;
  final String profileName;
  const GalleryScreen({super.key, required this.profileId, required this.profileName});

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<FamilyProvider>(context, listen: false)
          .fetchNotesAndDocsForProfile(widget.profileId);
    });
  }

  void _openSlideshow(List<dynamic> imageDocs, int initialIndex) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ImageSlideshowScreen(
          imageDocs: imageDocs,
          initialIndex: initialIndex,
          profileName: widget.profileName,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final familyProvider = Provider.of<FamilyProvider>(context);
    final docs = familyProvider.getDocumentsForProfile(widget.profileId);

    // Separate images and other documents
    final imageDocs = docs.where((doc) {
      final type = doc['type'] ?? '';
      return type.startsWith('image/');
    }).toList();

    return Scaffold(
      backgroundColor: const Color(0xFF0A0E1A), // Cosmic Dark
      appBar: AppBar(
        title: Text(
          '${widget.profileName}\'s Gallery',
          style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        backgroundColor: const Color(0xFF151F32),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.info_outline, color: Color(0xFF10B981)),
            tooltip: 'View Profile Details',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => ProfileDetailScreen(profileId: widget.profileId),
                ),
              );
            },
          ),
        ],
      ),
      body: docs.isEmpty
          ? const Center(
              child: Text(
                'No photos or documents uploaded yet.',
                style: TextStyle(color: Color(0xFF64748B)),
              ),
            )
          : GridView.builder(
              padding: const EdgeInsets.all(16),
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
                final rawUrl = doc['cloudinaryUrl'] ?? '';
                final url = ApiService.transformCloudinaryUrl(rawUrl, isAvatar: false, width: 400);
                final type = doc['type'] ?? '';
                final isImage = type.startsWith('image/');

                return GestureDetector(
                  onTap: () {
                    if (isImage) {
                      final imgIndex = imageDocs.indexOf(doc);
                      if (imgIndex != -1) {
                        _openSlideshow(imageDocs, imgIndex);
                      }
                    } else {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => DocumentViewerScreen(document: doc),
                        ),
                      );
                    }
                  },
                  child: Card(
                    color: const Color(0xFF151F32),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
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
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class ImageSlideshowScreen extends StatefulWidget {
  final List<dynamic> imageDocs;
  final int initialIndex;
  final String profileName;
  const ImageSlideshowScreen({
    super.key,
    required this.imageDocs,
    required this.initialIndex,
    required this.profileName,
  });

  @override
  State<ImageSlideshowScreen> createState() => _ImageSlideshowScreenState();
}

class _ImageSlideshowScreenState extends State<ImageSlideshowScreen> {
  late PageController _pageController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _downloadImage(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Cannot trigger download for this link.')),
        );
      }
    }
  }

  void _forwardImage(String url) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF0A0E1A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return DefaultTabController(
          length: 2,
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              children: [
                const TabBar(
                  labelColor: Color(0xFF10B981),
                  unselectedLabelColor: Color(0xFF94A3B8),
                  indicatorColor: Color(0xFF10B981),
                  tabs: [
                    Tab(text: 'Group Chat'),
                    Tab(text: 'Direct Messages'),
                  ],
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: TabBarView(
                    children: [
                      // Tab 1: Group Chat Forward
                      Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.group_outlined, color: Color(0xFF10B981), size: 48),
                            const SizedBox(height: 12),
                            const Text('Share this photo in the family group chat.', style: TextStyle(color: Colors.white70, fontSize: 13)),
                            const SizedBox(height: 20),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF10B981),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              onPressed: () async {
                                final chatProvider = Provider.of<ChatProvider>(context, listen: false);
                                await chatProvider.sendImageMessage(url);
                                if (context.mounted) {
                                  Navigator.pop(context);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Photo forwarded to family group!'),
                                      backgroundColor: Color(0xFF10B981),
                                    ),
                                  );
                                }
                              },
                              child: const Text('Send to Group'),
                            ),
                          ],
                        ),
                      ),
                      // Tab 2: Direct Chat Forward
                      Consumer<ChatProvider>(
                        builder: (context, chatProvider, _) {
                          final users = chatProvider.familyUsers;
                          if (users.isEmpty) {
                            return const Center(child: Text('No other members found.', style: TextStyle(color: Color(0xFF64748B))));
                          }
                          return ListView.builder(
                            itemCount: users.length,
                            itemBuilder: (context, index) {
                              final u = users[index];
                              return ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: const Color(0xFF151F32),
                                  child: Text(u['name']?.substring(0, 1) ?? 'F', style: const TextStyle(color: Colors.white)),
                                ),
                                title: Text(u['name'] ?? '', style: const TextStyle(color: Colors.white)),
                                trailing: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF151F32),
                                    side: const BorderSide(color: Color(0xFF2A364F)),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                  ),
                                  onPressed: () async {
                                    await chatProvider.sendDirectImageMessage(u['_id'], url);
                                    if (context.mounted) {
                                      Navigator.pop(context);
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text('Photo sent to ${u['name']}!'),
                                          backgroundColor: const Color(0xFF10B981),
                                        ),
                                      );
                                    }
                                  },
                                  child: const Text('Send', style: TextStyle(color: Color(0xFF10B981))),
                                ),
                              );
                            },
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text(
          '${_currentIndex + 1} of ${widget.imageDocs.length}',
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Stack(
        children: [
          PageView.builder(
            controller: _pageController,
            itemCount: widget.imageDocs.length,
            onPageChanged: (idx) {
              setState(() {
                _currentIndex = idx;
              });
            },
            itemBuilder: (context, idx) {
              final doc = widget.imageDocs[idx];
              final rawUrl = doc['cloudinaryUrl'] ?? '';
              final url = ApiService.transformCloudinaryUrl(rawUrl, isAvatar: false);

              return Center(
                child: InteractiveViewer(
                  minScale: 0.5,
                  maxScale: 4.0,
                  child: Image.network(url),
                ),
              );
            },
          ),

          // Slideshow bottom controller
          Positioned(
            bottom: 30,
            left: 20,
            right: 20,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                // Download image
                IconButton(
                  icon: const Icon(Icons.download, color: Colors.white, size: 28),
                  tooltip: 'Download Photo',
                  onPressed: () {
                    final doc = widget.imageDocs[_currentIndex];
                    _downloadImage(doc['cloudinaryUrl'] ?? '');
                  },
                ),
                // Forward image
                IconButton(
                  icon: const Icon(Icons.send_outlined, color: Colors.white, size: 28),
                  tooltip: 'Forward Photo to Chat',
                  onPressed: () {
                    final doc = widget.imageDocs[_currentIndex];
                    _forwardImage(doc['cloudinaryUrl'] ?? '');
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
