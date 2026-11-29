import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;

import '../../core/services/api_service.dart';
import '../../core/theme/app_theme.dart';

class _DraftPhotoItem {
  final XFile file;
  final TextEditingController captionController;

  _DraftPhotoItem(this.file) : captionController = TextEditingController();

  void dispose() {
    captionController.dispose();
  }
}

class PhotoDumpScreen extends StatefulWidget {
  const PhotoDumpScreen({super.key});

  @override
  State<PhotoDumpScreen> createState() => _PhotoDumpScreenState();
}

class _PhotoDumpScreenState extends State<PhotoDumpScreen> {
  List<dynamic> _dumps = [];
  bool _loading = true;
  bool _uploading = false;
  String _token = '';
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _fetchPhotoDumps();
  }

  @override
  void dispose() {
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
    super.dispose();
  }

  Future<void> _fetchPhotoDumps() async {
    try {
      setState(() => _loading = true);
      _token = await ApiService.getToken() ?? '';
      
      final response = await ApiService.request('GET', 'photo-dumps');
      if (response.statusCode == 200) {
        final data = ApiService.decode(response);
        setState(() {
          _dumps = data['photo_dumps'] ?? [];
        });
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // 1A. PILIH MULTI FOTO DARI GALERI -> BUKA COMPOSER CAPTION PER FOTO
  Future<void> _pickMultipleImages() async {
    try {
      final List<XFile> images = await _picker.pickMultiImage(
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 90,
      );

      if (images.isEmpty) return;

      final List<XFile> validImages = [];
      for (final image in images) {
        final int fileSizeBytes = await image.length();
        if (fileSizeBytes > 2 * 1024 * 1024) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Foto ${image.name} melebihi batas 2MB, dilewati.')),
            );
          }
          continue;
        }
        validImages.add(image);
      }

      if (validImages.isNotEmpty && mounted) {
        await _openCaptionComposer(validImages);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  // 1B. PILIH SATU FOTO DARI KAMERA -> BUKA COMPOSER CAPTION
  Future<void> _pickSingleImage(ImageSource source) async {
    try {
      final XFile? image = await _picker.pickImage(
        source: source,
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 90,
      );

      if (image == null) return;

      final int fileSizeBytes = await image.length();
      if (fileSizeBytes > 2 * 1024 * 1024) {
        throw Exception('Ukuran foto hasil kompresi masih di atas 2MB.');
      }

      if (mounted) {
        await _openCaptionComposer([image]);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  // COMPOSER BOTTOM SHEET: ISI CAPTION BERBEDA DI TIAP FOTO
  Future<void> _openCaptionComposer(List<XFile> files) async {
    final drafts = files.map((f) => _DraftPhotoItem(f)).toList();
    final PageController pageController = PageController();
    int currentIndex = 0;

    final List<({XFile file, String caption})>? confirmedItems =
        await showModalBottomSheet<List<({XFile file, String caption})>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.current.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final primaryColor = AppTheme.current.primary;
            final activeDraft = drafts[currentIndex];

            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 16,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Handle bar
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Header & Index Counter
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          drafts.length > 1
                              ? 'Add Captions (${currentIndex + 1}/${drafts.length})'
                              : 'Add Caption',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        if (drafts.length > 1)
                          TextButton.icon(
                            onPressed: () {
                              setSheetState(() {
                                final removed = drafts.removeAt(currentIndex);
                                removed.dispose();
                                if (currentIndex >= drafts.length) {
                                  currentIndex = drafts.length - 1;
                                }
                                pageController.jumpToPage(currentIndex);
                              });
                            },
                            icon: const Icon(Icons.delete_outline,
                                size: 18, color: Colors.redAccent),
                            label: const Text(
                              'Remove',
                              style: TextStyle(color: Colors.redAccent, fontSize: 12),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // Thumbnail Strip jika lebih dari 1 foto
                    if (drafts.length > 1) ...[
                      SizedBox(
                        height: 54,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: drafts.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 8),
                          itemBuilder: (_, idx) {
                            final isSelected = idx == currentIndex;
                            final hasCaption = drafts[idx]
                                .captionController
                                .text
                                .trim()
                                .isNotEmpty;

                            return GestureDetector(
                              onTap: () {
                                setSheetState(() => currentIndex = idx);
                                pageController.animateToPage(
                                  idx,
                                  duration: const Duration(milliseconds: 220),
                                  curve: Curves.easeOut,
                                );
                              },
                              child: Container(
                                width: 54,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: isSelected
                                        ? primaryColor
                                        : Colors.transparent,
                                    width: 2.5,
                                  ),
                                ),
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(9),
                                      child: Image.file(
                                        File(drafts[idx].file.path),
                                        cacheWidth: 200,
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                    if (hasCaption)
                                      Positioned(
                                        right: 3,
                                        bottom: 3,
                                        child: Container(
                                          padding: const EdgeInsets.all(2),
                                          decoration: BoxDecoration(
                                            color: primaryColor,
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(
                                            Icons.edit,
                                            size: 10,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],

                    // Carousel Preview Foto
                    SizedBox(
                      height: 240,
                      child: PageView.builder(
                        controller: pageController,
                        itemCount: drafts.length,
                        onPageChanged: (idx) {
                          setSheetState(() => currentIndex = idx);
                        },
                        itemBuilder: (_, idx) {
                          return ClipRRect(
                            borderRadius: BorderRadius.circular(20),
                            child: Image.file(
                              File(drafts[idx].file.path),
                              cacheWidth: 900,
                              fit: BoxFit.cover,
                              width: double.infinity,
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Input Caption Khusus Foto yang Sedang Aktif
                    TextField(
                      key: ValueKey(activeDraft.file.path),
                      controller: activeDraft.captionController,
                      maxLength: 255,
                      maxLines: 2,
                      minLines: 1,
                      onChanged: (_) => setSheetState(() {}),
                      decoration: InputDecoration(
                        hintText: drafts.length > 1
                            ? 'Write a caption for photo #${currentIndex + 1}... (optional)'
                            : 'Write a caption... (optional)',
                        hintStyle: const TextStyle(
                          color: AppTheme.textMuted,
                          fontSize: 13,
                        ),
                        filled: true,
                        fillColor: Colors.white,
                        counterText: '',
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Tombol Upload
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryColor,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        onPressed: () {
                          final payload = drafts
                              .map((d) => (
                                    file: d.file,
                                    caption: d.captionController.text.trim(),
                                  ))
                              .toList();
                          Navigator.pop(sheetContext, payload);
                        },
                        icon: const Icon(Icons.cloud_upload_outlined,
                            color: Colors.white),
                        label: Text(
                          drafts.length > 1
                              ? 'Upload ${drafts.length} Photos'
                              : 'Upload Photo',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    // Bersihkan controller draft
    for (final d in drafts) {
      d.dispose();
    }
    pageController.dispose();

    if (confirmedItems != null && confirmedItems.isNotEmpty) {
      await _uploadPhotoBatch(confirmedItems);
    }
  }

  // PROSES UPLOAD TIAP FOTO BESERTA CAPTION MASING-MASING
  Future<void> _uploadPhotoBatch(
    List<({XFile file, String caption})> items,
  ) async {
    setState(() => _uploading = true);
    try {
      final token = await ApiService.getToken();
      int successCount = 0;

      for (final item in items) {
        final request = http.MultipartRequest(
          'POST',
          Uri.parse('${ApiService.baseUrl}/photo-dumps/upload'),
        );

        request.headers.addAll({
          'Accept': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        });

        if (item.caption.isNotEmpty) {
          request.fields['caption'] = item.caption;
        }

        request.files.add(
          await http.MultipartFile.fromPath('photo', item.file.path),
        );

        final streamedResponse = await request.send();
        final response = await http.Response.fromStream(streamedResponse);

        if (response.statusCode == 201) {
          successCount++;
          try {
            File(item.file.path).deleteSync();
          } catch (_) {}
        } else {
          debugPrint('Upload Fail Body: ${response.body}');
          throw Exception('Gagal (${response.statusCode}): ${response.body}');
        }
      }

      if (mounted && successCount > 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$successCount photo dump(s) uploaded successfully!'),
          ),
        );
      }
      _fetchPhotoDumps();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  // 2. DIALOG FULLSCREEN PREVIEW, CAPTION & HAPUS FOTO
  void _showImageDetailDialog(Map<String, dynamic> dump) {
    final String caption = (dump['caption'] ?? '').toString().trim();

    showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                panEnabled: true,
                minScale: 0.5,
                maxScale: 4.0,
                child: Image.network(
                  dump['image_url'],
                  headers: _token.isNotEmpty ? {'Authorization': 'Bearer $_token'} : null,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.broken_image, color: Colors.white54, size: 64),
                      SizedBox(height: 8),
                      Text('Failed to load image', style: TextStyle(color: Colors.white54)),
                    ],
                  ),
                ),
              ),
            ),

            Positioned(
              top: 40,
              left: 16,
              child: CircleAvatar(
                backgroundColor: Colors.black54,
                child: IconButton(
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.pop(dialogContext),
                ),
              ),
            ),

            Positioned(
              top: 40,
              right: 16,
              child: CircleAvatar(
                backgroundColor: Colors.black54,
                child: IconButton(
                  icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                  onPressed: () {
                    Navigator.pop(dialogContext);
                    _confirmDelete(dump['id']);
                  },
                ),
              ),
            ),

            Positioned(
              bottom: 24,
              left: 20,
              right: 20,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.65),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (caption.isNotEmpty) ...[
                      Text(
                        caption,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 6),
                    ],
                    Text(
                      'Uploaded on ${dump['date'] ?? ''}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // 3. PROSES HAPUS FOTO
  Future<void> _confirmDelete(int dumpId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Photo Dump'),
        content: const Text('Are you sure you want to delete this photo?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        final response = await ApiService.request('DELETE', 'photo-dumps/$dumpId');
        if (response.statusCode == 200) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Photo dump deleted.')),
            );
          }
          _fetchPhotoDumps();
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to delete: $e')),
          );
        }
      }
    }
  }

  void _showImageSourceDialog() {
    final primaryColor = AppTheme.current.primary;
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.current.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Create Photo Dump 📸',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: Icon(Icons.photo_library_outlined, color: primaryColor),
                title: const Text('Import from Gallery (Multi-select)'),
                onTap: () {
                  Navigator.pop(context);
                  _pickMultipleImages();
                },
              ),
              ListTile(
                leading: Icon(Icons.camera_alt_outlined, color: primaryColor),
                title: const Text('Take a New Photo'),
                onTap: () {
                  Navigator.pop(context);
                  _pickSingleImage(ImageSource.camera);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = AppTheme.current.primary;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Photo Dump Gallery'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _uploading
              ? const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 12),
                      Text('Uploading your photos...'),
                    ],
                  ),
                )
              : _dumps.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('📷', style: TextStyle(fontSize: 48)),
                          const SizedBox(height: 12),
                          const Text(
                            'No photo dumps yet.',
                            style: TextStyle(color: AppTheme.textMuted, fontSize: 16),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Tap the + button below to share your moments.',
                            style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
                          ),
                        ],
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _fetchPhotoDumps,
                      child: GridView.builder(
                        padding: const EdgeInsets.all(16),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          childAspectRatio: 1,
                        ),
                        itemCount: _dumps.length,
                        itemBuilder: (context, index) {
                          final item = _dumps[index];
                          final String caption =
                              (item['caption'] ?? '').toString().trim();

                          return GestureDetector(
                            onTap: () => _showImageDetailDialog(item),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  Image.network(
                                    item['image_url'],
                                    headers: _token.isNotEmpty
                                        ? {'Authorization': 'Bearer $_token'}
                                        : null,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => Container(
                                      color: AppTheme.sageSoft,
                                      child: const Center(
                                        child: Icon(Icons.image_not_supported,
                                            color: Colors.grey),
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    bottom: 0,
                                    left: 0,
                                    right: 0,
                                    child: Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.bottomCenter,
                                          end: Alignment.topCenter,
                                          colors: [
                                            Colors.black.withOpacity(0.75),
                                            Colors.transparent,
                                          ],
                                        ),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          if (caption.isNotEmpty)
                                            Text(
                                              caption,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          Text(
                                            item['date'] ?? '',
                                            style: const TextStyle(
                                              color: Colors.white70,
                                              fontSize: 10,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showImageSourceDialog,
        backgroundColor: primaryColor,
        icon: const Icon(Icons.add_a_photo, color: Colors.white),
        label: const Text('Add Photo', style: TextStyle(color: Colors.white)),
      ),
    );
  }
}