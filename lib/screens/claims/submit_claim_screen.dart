import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import '../../models/claim_model.dart';
import '../../models/item_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/firestore_service.dart';
import '../../services/storage_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import 'claim_details_screen.dart';
import '../../widgets/admin/admin_design_tokens.dart';
import '../../widgets/app_image.dart';
import '../../widgets/async_state_view.dart';
import '../../widgets/serial_badge.dart';

class SubmitClaimScreen extends StatefulWidget {
  final ItemModel item;
  final FirestoreService? firestoreService;
  final StorageService? storageService;

  const SubmitClaimScreen({
    super.key,
    required this.item,
    this.firestoreService,
    this.storageService,
  });

  @override
  State<SubmitClaimScreen> createState() => _SubmitClaimScreenState();
}

class _SubmitClaimScreenState extends State<SubmitClaimScreen> {
  final _formKey = GlobalKey<FormState>();
  late final FirestoreService _firestoreService = widget.firestoreService ?? FirestoreService();
  late final StorageService _storageService = widget.storageService ?? StorageService();
  final ImagePicker _picker = ImagePicker();

  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _marksController = TextEditingController();
  final TextEditingController _brandSpecsController = TextEditingController();
  final TextEditingController _contentsController = TextEditingController();
  final TextEditingController _passcodeController = TextEditingController();
  final TextEditingController _contactController = TextEditingController();

  final List<XFile> _selectedProofPhotos = [];
  final List<Uint8List> _selectedProofPhotoBytes = [];
  bool _isSubmitting = false;
  String _uploadStatus = '';

  @override
  void dispose() {
    _descriptionController.dispose();
    _marksController.dispose();
    _brandSpecsController.dispose();
    _contentsController.dispose();
    _passcodeController.dispose();
    _contactController.dispose();
    super.dispose();
  }

  Future<void> _pickProofPhoto(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
      );
      if (picked != null) {
        final bytes = await picked.readAsBytes();
        if (mounted) {
          setState(() {
            _selectedProofPhotos.add(picked);
            _selectedProofPhotoBytes.add(bytes);
          });
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(friendlyErrorMessage(e, fallback: 'Unable to pick photo. Please try again.'))),
        );
      }
    }
  }

  void _removePhoto(int index) {
    setState(() {
      _selectedProofPhotos.removeAt(index);
      if (index < _selectedProofPhotoBytes.length) {
        _selectedProofPhotoBytes.removeAt(index);
      }
    });
  }

  Future<void> _handleSubmitClaim() async {
    if (!_formKey.currentState!.validate()) return;

    final user = context.read<AuthProvider>().currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please log in to submit a claim.')),
      );
      return;
    }

    if (user.id == widget.item.userId) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('You cannot submit a claim on your own report.')),
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
      _uploadStatus = 'Uploading proof photos...';
    });

    try {
      final List<String> uploadedProofUrls = [];

      for (int i = 0; i < _selectedProofPhotos.length; i++) {
        setState(() {
          _uploadStatus = 'Uploading proof photo ${i + 1} of ${_selectedProofPhotos.length}...';
        });
        final url = await _storageService.uploadClaimProofPhoto(
          file: _selectedProofPhotos[i],
          claimantId: user.id,
        );
        uploadedProofUrls.add(url);
      }

      setState(() {
        _uploadStatus = 'Submitting claim...';
      });

      final newClaim = ClaimModel(
        id: '',
        itemId: widget.item.id,
        itemTitle: widget.item.title,
        itemSerialNumber: widget.item.serialNumber,
        itemPhoto: widget.item.photoUrls.isNotEmpty ? widget.item.photoUrls.first : null,
        itemCategory: widget.item.category,
        itemLocation: widget.item.location,
        finderUserId: widget.item.userId,
        isHoldingOffice: widget.item.isHoldingOffice,
        claimantId: user.id,
        claimantName: user.fullName,
        claimantEmail: user.email,
        claimantContact: _contactController.text.trim().isNotEmpty ? _contactController.text.trim() : null,
        claimDescription: _descriptionController.text.trim(),
        marksOrScratches: _marksController.text.trim().isNotEmpty ? _marksController.text.trim() : null,
        brandOrColorDetails: _brandSpecsController.text.trim().isNotEmpty ? _brandSpecsController.text.trim() : null,
        contentsInside: _contentsController.text.trim().isNotEmpty ? _contentsController.text.trim() : null,
        lockCodeOrPasscode: (widget.item.category.trim().toLowerCase() == 'electronics' &&
                _passcodeController.text.trim().isNotEmpty)
            ? _passcodeController.text.trim()
            : null,
        proofPhotoUrls: uploadedProofUrls,
        status: ClaimStatus.pending,
        createdAt: DateTime.now(),
      );

      final claimId = await _firestoreService.submitClaim(newClaim);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Claim submitted successfully! Pending verification.'),
            backgroundColor: AppColors.success,
          ),
        );

        final submittedClaim = newClaim.copyWith(id: claimId);
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => ClaimDetailsScreen(
              claimId: claimId,
              initialClaim: submittedClaim,
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(friendlyErrorMessage(e, fallback: 'Unable to submit claim. Please try again.')),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isSubmitting,
      child: Scaffold(
        backgroundColor: AdminTokens.canvas,
        appBar: AppBar(
          backgroundColor: AppColors.surfaceWhite,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20, color: AppColors.textHeading),
            onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
          ),
        title: const Text(
          'Submit Ownership Claim',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.textHeading),
        ),
        centerTitle: true,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: AppColors.borderLight, height: 1),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Found Item Summary Card
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceWhite,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                        child: Container(
                          width: 56,
                          height: 56,
                          color: AppColors.primarySurface,
                          child: widget.item.photoUrls.isNotEmpty
                              ? AppImage(
                                  url: widget.item.photoUrls.first,
                                  fit: BoxFit.cover,
                                  errorWidget: const Icon(Icons.inventory_2_rounded, color: AppColors.primary),
                                )
                              : const Icon(Icons.inventory_2_rounded, color: AppColors.primary),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'CLAIMING FOUND ITEM',
                              style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: AppColors.primary),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              widget.item.title,
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textHeading),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              '${widget.item.category} • ${widget.item.location}',
                              style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                            ),
                            if (widget.item.serialNumber != null && widget.item.serialNumber!.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              SerialBadge(serialNumber: widget.item.serialNumber, compact: true),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Privacy Rule Notice
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.primarySurface,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.shield_outlined, color: AppColors.primary, size: 22),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Strict Privacy Protection',
                              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.primaryDark),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              widget.item.isHoldingOffice
                                  ? 'This item is at the office desk. Your private verification evidence is visible only to you and the office administrator handling the claim.'
                                  : 'Your private verification evidence is confidential. It is visible only to you and the community finder holding this item.',
                              style: const TextStyle(fontSize: 11, color: AppColors.textSecondary, height: 1.4),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),

                // Claim Description (Required)
                _buildFieldLabel(
                  'Claim Description *',
                  'Explain where and when you lost it, and why you believe this is your item',
                ),
                TextFormField(
                  controller: _descriptionController,
                  maxLines: 3,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    hintText: 'e.g. I left my silver water bottle on the 2nd floor library desk yesterday afternoon around 3 PM...',
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Claim description is required';
                    if (v.trim().length < 10) return 'Please provide more details (at least 10 chars)';
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.lg),

                // Private Evidence Section Header
                const Text(
                  'Private Ownership Evidence',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textHeading),
                ),
                const SizedBox(height: 2),
                const Text(
                  'Provide details that only the true owner would know. These will be verified against the item.',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: AppSpacing.md),

                // Distinguishing Marks & Scratches
                _buildFieldLabel(
                  'Distinguishing Marks or Scratches',
                  'Specific dents, stickers, engraving, or signs of wear',
                ),
                TextFormField(
                  controller: _marksController,
                  maxLines: 2,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    hintText: 'e.g. Small dent on bottom rim, peeling green mountain sticker on side',
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Brand, Color & Specifications
                _buildFieldLabel(
                  'Brand, Color & Exact Specifications',
                  'Serial number, model, color shades, or capacity',
                ),
                TextFormField(
                  controller: _brandSpecsController,
                  decoration: const InputDecoration(
                    hintText: 'e.g. 32oz Wide Mouth in Pacific Blue, Model #HF-32',
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Contents Inside
                _buildFieldLabel(
                  'Contents Inside (If applicable)',
                  'Describe items inside pockets, bag compartments, or wallet slots',
                ),
                TextFormField(
                  controller: _contentsController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    hintText: 'e.g. In front zipper: black USB drive, student transit card, and 2 pens',
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Passcode / Wallpaper (for Electronics devices only)
                if (widget.item.category.trim().toLowerCase() == 'electronics') ...[
                  _buildFieldLabel(
                    'Lock Screen Wallpaper or Passcode Pattern',
                    'Applicable for phones, tablets, or laptops',
                  ),
                  TextFormField(
                    controller: _passcodeController,
                    decoration: const InputDecoration(
                      hintText: 'e.g. Lock screen is a photo of a golden retriever dog',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],

                // Contact for Handover
                _buildFieldLabel(
                  'Your Contact Number / Notes',
                  'Used to coordinate the physical handover once verified',
                ),
                TextFormField(
                  controller: _contactController,
                  keyboardType: TextInputType.phone,
                  validator: validateOptionalContact,
                  decoration: const InputDecoration(
                    hintText: 'e.g. +1 (555) 019-2834',
                    prefixIcon: Icon(Icons.phone_outlined, color: AppColors.inactiveGrey),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),

                // Proof Photos & Receipts
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Proof Photos & Documentation',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textHeading),
                    ),
                    Text(
                      _selectedProofPhotos.isEmpty
                          ? 'Optional'
                          : '${_selectedProofPhotos.length} photo${_selectedProofPhotos.length > 1 ? 's' : ''}',
                      style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                const Text(
                  'Upload receipts, warranty cards, serial photos, or past photos with the item.',
                  style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                ),
                const SizedBox(height: AppSpacing.sm),

                SizedBox(
                  height: 90,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      GestureDetector(
                        onTap: _showPhotoSourceDialog,
                        child: Container(
                          width: 90,
                          height: 90,
                          decoration: BoxDecoration(
                            color: AppColors.surfaceWhite,
                            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                            border: Border.all(color: AppColors.borderLight, width: 1.5),
                          ),
                          child: const Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.add_a_photo_outlined, color: AppColors.primary, size: 24),
                              SizedBox(height: 4),
                              Text('Add Proof', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.primary)),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),

                      ...List.generate(_selectedProofPhotos.length, (idx) {
                        return Padding(
                          padding: const EdgeInsets.only(right: AppSpacing.sm),
                          child: Stack(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                                child: Container(
                                  width: 90,
                                  height: 90,
                                  color: AppColors.surfaceVariant,
                                  child: idx < _selectedProofPhotoBytes.length
                                      ? Image.memory(_selectedProofPhotoBytes[idx], fit: BoxFit.cover)
                                      : const SizedBox.shrink(),
                                ),
                              ),
                              Positioned(
                                top: 4,
                                right: 4,
                                child: GestureDetector(
                                  onTap: () => _removePhoto(idx),
                                  child: Container(
                                    padding: const EdgeInsets.all(4),
                                    decoration: const BoxDecoration(
                                      color: Colors.black54,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(Icons.close_rounded, size: 12, color: AppColors.surfaceWhite),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),

                // Submit Button
                SizedBox(
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _isSubmitting ? null : _handleSubmitClaim,
                    child: _isSubmitting
                        ? Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.surfaceWhite)),
                              const SizedBox(width: AppSpacing.sm),
                              Text(_uploadStatus, style: const TextStyle(fontSize: 14)),
                            ],
                          )
                        : const Text(
                            'Submit Claim for Verification',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                          ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
              ],
            ),
          ),
        ),
      ),
    ),
    );
  }

  void _showPhotoSourceDialog() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppSpacing.radiusLg)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined, color: AppColors.primary),
                title: const Text('Take Photo of Proof'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _pickProofPhoto(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined, color: AppColors.primary),
                title: const Text('Choose from Photo Gallery'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _pickProofPhoto(ImageSource.gallery);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFieldLabel(String title, String subtitle) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textHeading)),
          if (subtitle.isNotEmpty)
            Text(subtitle, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
        ],
      ),
    );
  }
}
