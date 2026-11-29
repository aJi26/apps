import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/services/api_service.dart';
import '../../core/theme/app_theme.dart';
import '../home/home_screen.dart';

class DailyCheckinScreen extends StatefulWidget {
  const DailyCheckinScreen({super.key});
  @override
  State<DailyCheckinScreen> createState() => _DailyCheckinScreenState();
}

class _DailyCheckinScreenState extends State<DailyCheckinScreen> {
  static const _moods = [
    ('😄', 'Amazing'),
    ('🙂', 'Good'),
    ('😌', 'Calm'),
    ('😴', 'Tired'),
    ('🙁', 'Not great'),
  ];
  String? _mood;
  bool _saving = false;

  Future<void> _continue() async {
    if (_mood == null) return;
    setState(() => _saving = true);
    try {
      final response = await ApiService.request(
        'POST',
        'dashboard/mood',
        body: {'mood': _mood},
      );
      if (response.statusCode >= 300) {
        throw StateError(
          ApiService.decode(response)['message']?.toString() ??
              'Could not save your mood.',
        );
      }
      if (mounted) {
        await Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(builder: (_) => const SnapshotScreen()),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.toString())));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        child: Scaffold(
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 24),
                  Text(
                    'How are you\nfeeling today?',
                    style: Theme.of(context).textTheme.displaySmall
                        ?.copyWith(fontWeight: FontWeight.w700, height: 1.12),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Take a gentle moment to check in with yourself.',
                    style: TextStyle(color: AppTheme.textMuted),
                  ),
                  const SizedBox(height: 24),
                  for (final mood in _moods)
                    Card(
                      color: _mood == mood.$2 ? AppTheme.sageSoft : Colors.white,
                      child: ListTile(
                        minVerticalPadding: 9,
                        onTap: () => setState(() => _mood = mood.$2),
                        leading: Text(mood.$1, style: const TextStyle(fontSize: 28)),
                        title: Text(mood.$2),
                        trailing: _mood == mood.$2
                            ? const Icon(Icons.check_circle, color: AppTheme.primary)
                            : null,
                      ),
                    ),
                  const Spacer(),
                  ElevatedButton(
                    onPressed: _mood == null || _saving ? null : _continue,
                    child: _saving
                        ? const CircularProgressIndicator(color: Colors.white)
                        : const Text('Continue'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

class SnapshotScreen extends StatefulWidget {
  const SnapshotScreen({super.key});
  @override
  State<SnapshotScreen> createState() => _SnapshotScreenState();
}

class _SnapshotScreenState extends State<SnapshotScreen> {
  final ImagePicker _picker = ImagePicker();
  final TextEditingController _captionController = TextEditingController();
  XFile? _photo;
  bool _sending = false;

  @override
  void dispose() {
    _captionController.dispose();
    super.dispose();
  }

  Future<void> _takePhoto() async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.camera,
        preferredCameraDevice: CameraDevice.front,
        imageQuality: 85,
        maxWidth: 1500,
        maxHeight: 1500,
      );
      if (image != null && mounted) {
        setState(() => _photo = image);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to open camera. Try again.')),
        );
      }
    }
  }

  Future<void> _send() async {
    final photo = _photo;
    if (photo == null) return;
    setState(() => _sending = true);
    try {
      final caption = _captionController.text.trim();
      final response = await ApiService.uploadPortrait(
        File(photo.path),
        caption: caption.isEmpty ? null : caption,
      );
      if (response.statusCode < 300 && mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute<void>(builder: (_) => const HomeScreen()),
          (_) => false,
        );
      } else {
        throw StateError(
          ApiService.decode(response)['message']?.toString() ?? 'Upload failed.',
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.toString())));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        child: Scaffold(
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final previewHeight =
                    (constraints.maxHeight * (_photo != null ? 0.52 : 0.65))
                        .clamp(240.0, 460.0);

                return SingleChildScrollView(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    children: [
                      Text(
                        'Today’s Snapshot',
                        style: Theme.of(context).textTheme.headlineMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const Text(
                        'A little moment, just as you are.',
                        style: TextStyle(color: AppTheme.textMuted),
                      ),
                      const SizedBox(height: 20),

                      // AREA GAMBAR
                      ClipRRect(
                        borderRadius: BorderRadius.circular(30),
                        child: Container(
                          height: previewHeight,
                          color: AppTheme.sageSoft,
                          width: double.infinity,
                          child: _photo != null
                              ? Image.file(
                                  File(_photo!.path),
                                  fit: BoxFit.cover,
                                )
                              : Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.camera_front,
                                      size: 64,
                                      color: AppTheme.primary.withOpacity(0.5),
                                    ),
                                    const SizedBox(height: 16),
                                    const Text(
                                      'Tap the button below to\nopen your camera.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(color: AppTheme.textMuted),
                                    ),
                                  ],
                                ),
                        ),
                      ),

                      // INPUT CAPTION SETELAH FOTO DIAMBIL
                      if (_photo != null) ...[
                        const SizedBox(height: 14),
                        TextField(
                          controller: _captionController,
                          maxLength: 255,
                          maxLines: 2,
                          minLines: 1,
                          textInputAction: TextInputAction.done,
                          decoration: InputDecoration(
                            hintText: 'Write a caption for today... (optional)',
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
                              borderRadius: BorderRadius.circular(18),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ],

                      const SizedBox(height: 18),

                      // TOMBOL AKSI
                      if (_photo == null)
                        ElevatedButton.icon(
                          onPressed: _takePhoto,
                          icon: const Icon(Icons.camera_alt_outlined),
                          label: const Text('Open Camera'),
                        )
                      else
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: _sending
                                    ? null
                                    : () => setState(() => _photo = null),
                                child: const Text('Retake'),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: ElevatedButton(
                                onPressed: _sending ? null : _send,
                                child: _sending
                                    ? const CircularProgressIndicator(
                                        color: Colors.white)
                                    : const Text('Send'),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      );
}