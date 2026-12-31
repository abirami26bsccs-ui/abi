import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as path;
import 'package:provider/provider.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/application/selfcare_controller.dart';
import '../../../core/presentation/widgets/permission_guidance.dart';
import '../../../core/presentation/widgets/selfcare_ui.dart';
import '../../../platform/permissions/app_permission.dart';

class ProofUploadPage extends StatefulWidget {
  const ProofUploadPage({
    this.permissionService = const MethodChannelPermissionService(),
    super.key,
  });

  final PermissionService permissionService;

  @override
  State<ProofUploadPage> createState() => _ProofUploadPageState();
}

class _ProofUploadPageState extends State<ProofUploadPage> {
  final _titleController = TextEditingController();
  final _picker = ImagePicker();
  Uint8List? _selectedBytes;
  String _selectedExtension = 'jpg';
  bool _isSaving = false;

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final proofs = context.watch<SelfcareController>().proofs;

    return Scaffold(
      appBar: AppBar(title: const Text('Proof of care')),
      body: ResponsiveContent(
        applyTopSafeArea: false,
        maxWidth: 900,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const PageHeading(
              eyebrow: 'Celebrate the little things',
              title: 'Capture a moment',
              subtitle:
                  'Save a photo of a moment you showed up for yourself.',
            ),
            const SizedBox(height: 20),
            SelfcareCard(
              color: AppTheme.lavenderSoft,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_selectedBytes == null)
                    InkWell(
                      onTap: _chooseImage,
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        height: 190,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: AppTheme.lavender.withValues(alpha: 0.25),
                            width: 1.5,
                          ),
                        ),
                        child: const Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SoftIcon(
                              icon: Icons.add_a_photo_outlined,
                              size: 56,
                            ),
                            SizedBox(height: 12),
                            Text(
                              'Choose a photo',
                              style: TextStyle(
                                color: AppTheme.ink,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Camera or photo library',
                              style: TextStyle(color: AppTheme.muted),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(20),
                          child: Image.memory(
                            _selectedBytes!,
                            width: double.infinity,
                            height: 220,
                            fit: BoxFit.cover,
                          ),
                        ),
                        Positioned(
                          top: 10,
                          right: 10,
                          child: IconButton.filled(
                            onPressed: () =>
                                setState(() => _selectedBytes = null),
                            icon: const Icon(Icons.close_rounded),
                            style: IconButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: AppTheme.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _titleController,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Name this moment',
                      hintText: 'A walk outside, a quiet cup of tea…',
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _selectedBytes == null || _isSaving
                          ? null
                          : _saveProof,
                      icon: const Icon(Icons.favorite_rounded),
                      label: Text(_isSaving ? 'Saving…' : 'Save this moment'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Center(
                    child: Text(
                      'Your photos are stored on this device.',
                      style: TextStyle(color: AppTheme.muted, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 26),
            SectionTitle(title: 'Moments you have saved'),
            const SizedBox(height: 12),
            if (proofs.isEmpty)
              const EmptyStateCard(
                icon: Icons.photo_library_outlined,
                title: 'Your gallery starts here',
                message:
                    'Each saved moment is a reminder of the care you gave yourself.',
              )
            else
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth > 760
                      ? 3
                      : constraints.maxWidth > 540
                      ? 2
                      : 1;
                  final tileWidth =
                      (constraints.maxWidth - (columns - 1) * 12) / columns;
                  return Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: proofs
                        .map(
                          (proof) => SizedBox(
                            width: tileWidth,
                            child: _ProofTile(
                              title: proof.title,
                              date: proof.createdAt,
                              imagePath: proof.filePath,
                              onDelete: () => _deleteProof(proof.id),
                            ),
                          ),
                        )
                        .toList(),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _chooseImage() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined),
                title: const Text('Take a photo'),
                onTap: () => Navigator.pop(context, ImageSource.camera),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Choose from library'),
                onTap: () => Navigator.pop(context, ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || source == null) return;

    final permission = source == ImageSource.camera
        ? AppPermission.camera
        : AppPermission.photos;
    final granted = await ensurePermissionWithGuidance(
      context,
      permissionService: widget.permissionService,
      permission: permission,
      featureReason: source == ImageSource.camera
          ? 'Camera access lets you capture a photo of your self-care moment.'
          : 'Photo library access lets you pick an existing photo for this moment.',
    );
    if (!granted || !mounted) return;

    try {
      final image = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 82,
      );
      if (image == null) return;
      final bytes = await image.readAsBytes();
      if (bytes.length > 12 * 1024 * 1024) {
        throw StateError('Please choose an image smaller than 12 MB.');
      }
      final rawExtension = path.extension(image.name).isNotEmpty
          ? path.extension(image.name)
          : path.extension(image.path);
      final extension = rawExtension.replaceFirst('.', '').toLowerCase();
      const supportedExtensions = {'jpg', 'jpeg', 'png', 'webp'};
      if (!supportedExtensions.contains(extension)) {
        throw StateError('Please choose a JPEG, PNG, or WebP image.');
      }
      if (!mounted) return;
      setState(() {
        _selectedBytes = bytes;
        _selectedExtension = extension;
      });
    } catch (error) {
      if (mounted) _showError('Could not open that image: $error');
    }
  }

  Future<void> _saveProof() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      _showError('Add a name for this moment first.');
      return;
    }
    setState(() => _isSaving = true);
    try {
      await context.read<SelfcareController>().addProof(
        title: title,
        bytes: _selectedBytes!,
        extension: _selectedExtension,
      );
      if (!mounted) return;
      _titleController.clear();
      setState(() {
        _selectedBytes = null;
        _isSaving = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Your moment is saved.')),
      );
    } catch (error) {
      if (mounted) {
        setState(() => _isSaving = false);
        _showError('Could not save proof: $error');
      }
    }
  }

  Future<void> _deleteProof(String id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this moment?'),
        content: const Text('The saved photo will be removed from this device.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await context.read<SelfcareController>().removeProof(id);
    } catch (error) {
      if (mounted) _showError('Could not delete proof: $error');
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}

class _ProofTile extends StatelessWidget {
  const _ProofTile({
    required this.title,
    required this.date,
    required this.imagePath,
    required this.onDelete,
  });

  final String title;
  final DateTime date;
  final String imagePath;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return SelfcareCard(
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(17),
            child: Image.file(
              File(imagePath),
              height: 170,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => Container(
                height: 170,
                color: AppTheme.lavenderSoft,
                alignment: Alignment.center,
                child: const Icon(
                  Icons.broken_image_outlined,
                  color: AppTheme.lavender,
                  size: 36,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 10, 2, 2),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 3),
                      Text(
                        formatShortDate(date),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Delete saved photo',
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete_outline_rounded),
                  color: AppTheme.muted,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
