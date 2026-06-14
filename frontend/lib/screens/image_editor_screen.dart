import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:image/image.dart' as img;

class ImageEditorScreen extends StatefulWidget {
  final String imagePath;

  const ImageEditorScreen({super.key, required this.imagePath});

  @override
  State<ImageEditorScreen> createState() => _ImageEditorScreenState();
}

class _ImageEditorScreenState extends State<ImageEditorScreen> {
  final TransformationController _transformationController =
      TransformationController();
  int _quarterTurns = 0;
  bool _isProcessing = false;
  
  double _originalWidth = 0;
  double _originalHeight = 0;
  double _displayWidth = 0;
  double _displayHeight = 0;
  bool _dimensionsLoaded = false;

  final double _cropSize = 250.0;

  @override
  void initState() {
    super.initState();
    _loadImageDimensions();
  }

  @override
  void dispose() {
    _transformationController.dispose();
    super.dispose();
  }

  Future<void> _loadImageDimensions() async {
    try {
      final file = File(widget.imagePath);
      final bytes = await file.readAsBytes();
      final decoded = img.decodeImage(bytes);
      if (decoded != null) {
        setState(() {
          _originalWidth = decoded.width.toDouble();
          _originalHeight = decoded.height.toDouble();

          // Calculate initial display sizes that fit comfortably in the viewport
          final screenWidth = 320.0; // Standard constraint width
          if (_originalWidth >= _originalHeight) {
            _displayWidth = screenWidth;
            _displayHeight = screenWidth * (_originalHeight / _originalWidth);
          } else {
            _displayHeight = 350.0;
            _displayWidth = _displayHeight * (_originalWidth / _originalHeight);
          }
          _dimensionsLoaded = true;
        });
      }
    } catch (e) {
      debugPrint('Error loading image dimensions: $e');
    }
  }

  void _rotateClockwise() {
    setState(() {
      _quarterTurns = (_quarterTurns + 1) % 4;
      // Reset transform controller on rotation to prevent coordinates getting stuck outside bounds
      _transformationController.value = Matrix4.identity();
    });
  }

  Future<void> _cropAndSave() async {
    setState(() => _isProcessing = true);

    try {
      // 1. Get viewport size of the InteractiveViewer rendering context
      final renderBox = context.findRenderObject() as RenderBox?;
      if (renderBox == null) return;

      final viewportWidth = renderBox.size.width;
      final viewportHeight = renderBox.size.height;

      // 2. Extract transform values
      final matrix = _transformationController.value;
      final translation = matrix.getTranslation();
      final tx = translation.x;
      final ty = translation.y;
      final scale = matrix.getMaxScaleOnAxis();

      // 3. Compute crop bounds relative to the viewport
      final cropLeft = (viewportWidth - _cropSize) / 2;
      final cropTop = (viewportHeight - _cropSize) / 2;

      // 4. Calculate coordinates on the displayed child
      final childX1 = (cropLeft - tx) / scale;
      final childY1 = (cropTop - ty) / scale;
      final childX2 = (cropLeft + _cropSize - tx) / scale;
      final childY2 = (cropTop + _cropSize - ty) / scale;

      // Current size of child widget as seen by the InteractiveViewer
      // If turns are odd, the dimensions are swapped
      final isOddTurns = _quarterTurns % 2 != 0;
      final wChild = isOddTurns ? _displayHeight : _displayWidth;
      final hChild = isOddTurns ? _displayWidth : _displayHeight;

      // Read original image
      final file = File(widget.imagePath);
      final bytes = await file.readAsBytes();
      img.Image? processingImage = img.decodeImage(bytes);

      if (processingImage == null) {
        throw Exception('Failed to decode image');
      }

      // Rotate image first using the pure-Dart copyRotate
      if (_quarterTurns > 0) {
        processingImage = img.copyRotate(processingImage, angle: _quarterTurns * 90);
      }

      // Dimensions of the rotated image
      final rotatedWidth = processingImage.width.toDouble();
      final rotatedHeight = processingImage.height.toDouble();

      // Map child display coordinates to actual rotated image pixels
      final ratioX = rotatedWidth / wChild;
      final ratioY = rotatedHeight / hChild;

      final cropX = (childX1 * ratioX).clamp(0.0, rotatedWidth).toInt();
      final cropY = (childY1 * ratioY).clamp(0.0, rotatedHeight).toInt();
      final cropW = ((childX2 - childX1) * ratioX).clamp(1.0, rotatedWidth - cropX).toInt();
      final cropH = ((childY2 - childY1) * ratioY).clamp(1.0, rotatedHeight - cropY).toInt();

      // Crop using the pure-Dart copyCrop
      final croppedImage = img.copyCrop(
        processingImage,
        x: cropX,
        y: cropY,
        width: cropW,
        height: cropH,
      );

      // Save processed file
      final tempDir = await getTemporaryDirectory();
      final outPath = '${tempDir.path}/cropped_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final croppedBytes = img.encodeJpg(croppedImage, quality: 90);
      await File(outPath).writeAsBytes(croppedBytes);

      if (mounted) {
        Navigator.pop(context, outPath);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Processing failed: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0E1A), // Cosmic Dark Navy
      appBar: AppBar(
        title: const Text(
          'Crop & Rotate Photo',
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        backgroundColor: const Color(0xFF151F32), // Deep Slate Navy
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.rotate_right, color: Color(0xFF10B981)),
            onPressed: _rotateClockwise,
            tooltip: 'Rotate 90°',
          ),
        ],
      ),
      body: Stack(
        children: [
          // 1. Interactive crop viewport
          if (_dimensionsLoaded)
            Center(
              child: ClipRect(
                child: InteractiveViewer(
                  transformationController: _transformationController,
                  boundaryMargin: const EdgeInsets.all(200),
                  minScale: 0.5,
                  maxScale: 4.0,
                  child: Center(
                    child: RotatedBox(
                      quarterTurns: _quarterTurns,
                      child: SizedBox(
                        width: _displayWidth,
                        height: _displayHeight,
                        child: Image.file(
                          File(widget.imagePath),
                          fit: BoxFit.fill,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            )
          else
            const Center(
              child: CircularProgressIndicator(color: Color(0xFF10B981)),
            ),

          // 2. Custom crop overlay
          IgnorePointer(
            child: ColorFiltered(
              colorFilter: ColorFilter.mode(
                Colors.black.withValues(alpha: 0.7),
                BlendMode.srcOut,
              ),
              child: Stack(
                children: [
                  Container(
                    decoration: const BoxDecoration(
                      color: Colors.black,
                      backgroundBlendMode: BlendMode.dstOut,
                    ),
                  ),
                  Center(
                    child: Container(
                      width: _cropSize,
                      height: _cropSize,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Border overlay for crop guide
          Center(
            child: Container(
              width: _cropSize,
              height: _cropSize,
              decoration: BoxDecoration(
                border: Border.all(color: const Color(0xFF10B981), width: 2),
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),

          // 3. Processing overlay indicator
          if (_isProcessing)
            Container(
              color: Colors.black54,
              child: const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: Color(0xFF10B981)),
                    SizedBox(height: 16),
                    Text(
                      'Processing image...',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
      bottomNavigationBar: Container(
        color: const Color(0xFF151F32),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.pop(context),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFF2A364F)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: const Text(
                  'Cancel',
                  style: TextStyle(color: Color(0xFF94A3B8)),
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  gradient: const LinearGradient(
                    colors: [Color(0xFF10B981), Color(0xFFF59E0B)],
                  ),
                ),
                child: ElevatedButton(
                  onPressed: _dimensionsLoaded && !_isProcessing ? _cropAndSave : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Crop & Save',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
