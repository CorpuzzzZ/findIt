import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../../models/item_model.dart';
import '../../models/match_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/app_navigation_provider.dart';
import '../../repositories/auth_repository.dart';
import '../../services/firestore_service.dart';
import '../../services/storage_service.dart';
import '../../services/matching_engine_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/admin/admin_design_tokens.dart';
import '../../widgets/app_image.dart';
import '../../widgets/async_state_view.dart';

class PostItemScreen extends StatefulWidget {
  final ItemType initialType;
  final ItemModel? editItem;
  final bool adminFoundOnly;
  final FirestoreService? firestoreService;
  final StorageService? storageService;

  const PostItemScreen({
    super.key,
    this.initialType = ItemType.lost,
    this.editItem,
    this.adminFoundOnly = false,
    this.firestoreService,
    this.storageService,
  });

  @override
  State<PostItemScreen> createState() => _PostItemScreenState();
}

class _PostItemScreenState extends State<PostItemScreen> {
  final _formKey = GlobalKey<FormState>();
  final ScrollController _scrollController = ScrollController();
  late final FirestoreService _firestoreService;
  late final StorageService _storageService;
  final ImagePicker _picker = ImagePicker();

  late ItemType _itemType;
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _customCategoryController = TextEditingController();
  final TextEditingController _customLocationController = TextEditingController();
  final TextEditingController _privateDetailsController = TextEditingController();
  final TextEditingController _lockScreenController = TextEditingController();
  final TextEditingController _contactDetailsController = TextEditingController();

  String _selectedCategory = 'Electronics';
  String _selectedLocation = 'Library';
  DateTime _incidentDateTime = DateTime.now();
  bool _isHoldingOffice = false;

  final List<XFile> _selectedImages = [];
  final List<Uint8List> _selectedImageBytes = [];
  List<String> _existingPhotoUrls = [];
  bool _isSubmitting = false;
  bool _autoValidate = false;
  String _uploadProgressText = '';

  static const List<String> categories = [
    'Electronics',
    'Wallets & Bags',
    'Cards & IDs',
    'Keys',
    'Books & Stationery',
    'Clothing',
    'Accessories',
    'Other',
  ];

  static const List<String> commonLocations = [
    'Library',
    'Canteen',
    'Gym',
    'Registrar',
    'Other (specify)',
  ];

  @override
  void initState() {
    super.initState();
    _firestoreService = widget.firestoreService ?? FirestoreService();
    _storageService = widget.storageService ?? StorageService();

    if (widget.editItem != null) {
      final item = widget.editItem!;
      _itemType = item.type;
      _titleController.text = item.title;
      _descriptionController.text = item.description;
      _incidentDateTime = item.incidentDateTime;
      _isHoldingOffice = item.isHoldingOffice;
      _privateDetailsController.text = item.privateDetails ?? '';
      if (item.category == 'Electronics') {
        _lockScreenController.text = item.lockScreenDetails ?? '';
      }
      _contactDetailsController.text = item.contactDetails ?? '';
      _existingPhotoUrls = List<String>.from(item.photoUrls);

      if (categories.contains(item.category)) {
        _selectedCategory = item.category;
      } else {
        _selectedCategory = 'Other';
        _customCategoryController.text = item.category;
      }

      if (commonLocations.contains(item.location)) {
        _selectedLocation = item.location;
      } else {
        _selectedLocation = 'Other (specify)';
        _customLocationController.text = item.location;
      }
    } else {
      _itemType = widget.adminFoundOnly ? ItemType.found : widget.initialType;
      if (widget.adminFoundOnly) {
        _isHoldingOffice = true;
      }
    }
  }

  void _removeExistingImage(int index) {
    setState(() {
      _existingPhotoUrls.removeAt(index);
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _titleController.dispose();
    _descriptionController.dispose();
    _customCategoryController.dispose();
    _customLocationController.dispose();
    _privateDetailsController.dispose();
    _lockScreenController.dispose();
    _contactDetailsController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 65,
      );
      if (picked != null) {
        final bytes = await picked.readAsBytes();
        if (mounted) {
          setState(() {
            _selectedImages.add(picked);
            _selectedImageBytes.add(bytes);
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

  void _removeImage(int index) {
    setState(() {
      _selectedImages.removeAt(index);
      if (index < _selectedImageBytes.length) {
        _selectedImageBytes.removeAt(index);
      }
    });
  }

  Future<void> _selectDateTime() async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _incidentDateTime,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );

    if (pickedDate != null && mounted) {
      final pickedTime = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(_incidentDateTime),
      );

      if (pickedTime != null && mounted) {
        setState(() {
          _incidentDateTime = DateTime(
            pickedDate.year,
            pickedDate.month,
            pickedDate.day,
            pickedTime.hour,
            pickedTime.minute,
          );
        });
      }
    }
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) {
      setState(() => _autoValidate = true);
      _scrollController.animateTo(
        0.0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please check the required fields marked in red (Title and Description).'),
          backgroundColor: AppColors.danger,
          duration: Duration(seconds: 4),
        ),
      );
      return;
    }

    final authProvider = context.read<AuthProvider>();
    final user = authProvider.currentUser;
    final authRepo = AuthRepository();
    final fbUid = authRepo.currentUserId;
    final fbEmail = authRepo.currentUserEmail;
    final fbDisplayName = authRepo.currentUserDisplayName;

    if (user == null && fbUid == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please log in to report an item.'),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }

    final userId = user?.id ?? fbUid!;
    final userName = user?.fullName ?? fbDisplayName ?? fbEmail?.split('@').first ?? 'Community User';
    final userEmail = user?.email ?? fbEmail ?? '';

    setState(() {
      _isSubmitting = true;
      _uploadProgressText = 'Uploading photos...';
    });

    try {
      final List<String> uploadedUrls = [];

      // Upload selected images to Firebase Storage
      for (int i = 0; i < _selectedImages.length; i++) {
        setState(() {
          _uploadProgressText = 'Uploading photo ${i + 1} of ${_selectedImages.length}...';
        });
        try {
          final url = await _storageService.uploadItemPhoto(
            file: _selectedImages[i],
            userId: userId,
          );
          uploadedUrls.add(url);
        } catch (imgErr) {
          debugPrint('Storage upload error: $imgErr. Generating direct fallback...');
          try {
            final rawBytes = await _selectedImages[i].readAsBytes();
            final mime = _selectedImages[i].mimeType ?? 'image/jpeg';
            final base64Url = 'data:$mime;base64,${base64Encode(rawBytes)}';
            uploadedUrls.add(base64Url);
          } catch (_) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Could not upload photo ${i + 1}. Continuing report submission...'),
                  backgroundColor: AppColors.warning,
                  duration: const Duration(seconds: 2),
                ),
              );
            }
          }
        }
      }

      setState(() {
        _uploadProgressText = 'Saving item report...';
      });

      final locationText = _selectedLocation == 'Other (specify)'
          ? _customLocationController.text.trim()
          : _selectedLocation;

      final categoryText = (_selectedCategory == 'Other' && _customCategoryController.text.trim().isNotEmpty)
          ? _customCategoryController.text.trim()
          : _selectedCategory;

      final allPhotoUrls = [..._existingPhotoUrls, ...uploadedUrls];

      final isElectronics = _selectedCategory == 'Electronics';
      final lockScreenText = (isElectronics && _lockScreenController.text.trim().isNotEmpty)
          ? _lockScreenController.text.trim()
          : null;

      if (widget.editItem != null) {
        final existing = widget.editItem!;
        final alreadyAtOffice = existing.isHoldingOffice;
        final requestTurnover =
            _itemType == ItemType.found && !alreadyAtOffice && _isHoldingOffice;
        final updatedItem = existing.copyWith(
          type: _itemType,
          title: _titleController.text.trim(),
          category: categoryText,
          description: _descriptionController.text.trim(),
          location: locationText,
          incidentDateTime: _incidentDateTime,
          photoUrls: allPhotoUrls,
          isHoldingOffice: alreadyAtOffice,
          turnoverStatus: requestTurnover && existing.turnoverStatus == null
              ? TurnoverStatus.requested
              : existing.turnoverStatus,
          turnoverRequestedAt: requestTurnover && existing.turnoverRequestedAt == null
              ? DateTime.now()
              : existing.turnoverRequestedAt,
          privateDetails: _privateDetailsController.text.trim().isNotEmpty
              ? _privateDetailsController.text.trim()
              : null,
          lockScreenDetails: lockScreenText,
          clearLockScreenDetails: lockScreenText == null,
          contactDetails: _contactDetailsController.text.trim().isNotEmpty
              ? _contactDetailsController.text.trim()
              : null,
          updatedAt: DateTime.now(),
        );

        await _firestoreService.updateItem(updatedItem);

        if (requestTurnover && existing.turnoverStatus == null) {
          await _firestoreService.notifyAdminsOfItemTurnoverRequest(
            itemId: existing.id,
            itemTitle: updatedItem.title,
            finderName: userName,
          );
        }

        // Run real rule-based matching engine safely in background
        List<MatchModel> matchesFound = [];
        try {
          setState(() {
            _uploadProgressText = 'Updating possible matches...';
          });
          final matchingService = MatchingEngineService();
          matchesFound = await matchingService.runMatchingForItem(updatedItem);
        } catch (matchingErr) {
          debugPrint('Matching engine evaluation notice: $matchingErr');
        }

        if (mounted) {
          if (matchesFound.isNotEmpty) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  _itemType == ItemType.lost
                      ? 'Lost report updated! Found ${matchesFound.length} possible match(es) (${matchesFound.first.confidenceScore}% match).'
                      : 'Found report updated! Found ${matchesFound.length} possible match(es) (${matchesFound.first.confidenceScore}% match).',
                ),
                backgroundColor: AppColors.primary,
                duration: const Duration(seconds: 6),
                action: SnackBarAction(
                  label: 'View Matches',
                  textColor: AppColors.surfaceWhite,
                  onPressed: () {
                    try {
                      context.read<AppNavigationProvider>().setUserTabIndex(1);
                    } catch (_) {}
                  },
                ),
              ),
            );
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  _itemType == ItemType.lost
                      ? 'Lost item report updated successfully!'
                      : 'Found item report updated successfully!',
                ),
                backgroundColor: AppColors.success,
              ),
            );
          }
          Navigator.of(context).pop(updatedItem.id);
        }
        return;
      }

      final isAdminPost = widget.adminFoundOnly || (user?.isAdmin ?? false);
      final effectiveType = (isAdminPost && widget.editItem == null)
          ? ItemType.found
          : _itemType;
      final requestOfficeTurnover =
          !isAdminPost && effectiveType == ItemType.found && _isHoldingOffice;
      final now = DateTime.now();

      final newItem = ItemModel(
        id: '', // Will be assigned by Firestore
        type: effectiveType,
        title: _titleController.text.trim(),
        category: categoryText,
        description: _descriptionController.text.trim(),
        location: locationText,
        incidentDateTime: _incidentDateTime,
        photoUrls: allPhotoUrls,
        // Admin-posted found items are held by the office from the start (no turnover needed);
        // user-posted found items stay with the finder until office turnover completes.
        isHoldingOffice: isAdminPost && effectiveType == ItemType.found,
        turnoverStatus: requestOfficeTurnover ? TurnoverStatus.requested : null,
        turnoverRequestedAt: requestOfficeTurnover ? now : null,
        privateDetails: _privateDetailsController.text.trim().isNotEmpty
            ? _privateDetailsController.text.trim()
            : null,
        lockScreenDetails: lockScreenText,
        contactDetails: _contactDetailsController.text.trim().isNotEmpty
            ? _contactDetailsController.text.trim()
            : null,
        status: ItemStatus.reported,
        userId: userId,
        userName: isAdminPost ? 'Lost & Found Office' : userName,
        userEmail: userEmail,
        createdAt: now,
      );

      final docId = await _firestoreService.createItem(newItem);

      if (requestOfficeTurnover) {
        await _firestoreService.notifyAdminsOfItemTurnoverRequest(
          itemId: docId,
          itemTitle: newItem.title,
          finderName: userName,
        );
      }

      // Run real rule-based matching engine safely in background
      List<MatchModel> matchesFound = [];
      try {
        setState(() {
          _uploadProgressText = 'Checking for possible matches...';
        });
        final itemWithId =
            await _firestoreService.getItemById(docId) ?? newItem.copyWith(id: docId);
        final matchingService = MatchingEngineService();
        matchesFound = await matchingService.runMatchingForItem(itemWithId);
      } catch (matchingErr) {
        debugPrint('Matching engine evaluation notice: $matchingErr');
      }

      if (mounted) {
        if (matchesFound.isNotEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                _itemType == ItemType.lost
                    ? 'Report published! Found ${matchesFound.length} possible match(es) (${matchesFound.first.confidenceScore}% match).'
                    : 'Report published! Found ${matchesFound.length} possible match(es) (${matchesFound.first.confidenceScore}% match).',
              ),
              backgroundColor: AppColors.primary,
              duration: const Duration(seconds: 6),
              action: isAdminPost
                  ? null
                  : SnackBarAction(
                      label: 'View Matches',
                      textColor: AppColors.surfaceWhite,
                      onPressed: () {
                        try {
                          context.read<AppNavigationProvider>().setUserTabIndex(1);
                        } catch (_) {}
                      },
                    ),
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                _itemType == ItemType.lost
                    ? 'Lost item report published successfully!'
                    : 'Found item report published successfully!',
              ),
              backgroundColor: AppColors.success,
            ),
          );
        }
        Navigator.of(context).pop(docId);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(friendlyErrorMessage(e, fallback: 'Unable to submit report. Please try again.')),
            backgroundColor: AppColors.danger,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('EEE, MMM dd, yyyy • h:mm a');
    bool isAdminUser = false;
    try {
      isAdminUser = context.watch<AuthProvider>().currentUser?.isAdmin ?? false;
    } catch (_) {}
    final isAdminFoundOnly =
        widget.adminFoundOnly || (isAdminUser && widget.editItem == null);
    if (isAdminFoundOnly && _itemType != ItemType.found) {
      _itemType = ItemType.found;
    }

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
        title: Text(
          widget.editItem != null
              ? (_itemType == ItemType.lost ? 'Edit Lost Item Report' : 'Edit Found Item Report')
              : (_itemType == ItemType.lost ? 'Report Lost Item' : 'Report Found Item'),
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.textHeading),
        ),
        centerTitle: true,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: AppColors.borderLight, height: 1),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          controller: _scrollController,
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Form(
            key: _formKey,
            autovalidateMode: _autoValidate ? AutovalidateMode.onUserInteraction : AutovalidateMode.disabled,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!isAdminFoundOnly) ...[
                // Item Type Selector Segmented Control
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceVariant,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _itemType = ItemType.lost),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: _itemType == ItemType.lost ? AppColors.surfaceWhite : Colors.transparent,
                              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                              boxShadow: _itemType == ItemType.lost
                                  ? [
                                      BoxShadow(
                                        color: Colors.black.withValues(alpha: 0.05),
                                        blurRadius: 4,
                                        offset: const Offset(0, 1),
                                      ),
                                    ]
                                  : null,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.search_rounded,
                                  size: 18,
                                  color: _itemType == ItemType.lost ? AppColors.danger : AppColors.textSecondary,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'I Lost an Item',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: _itemType == ItemType.lost ? FontWeight.w700 : FontWeight.w500,
                                    color: _itemType == ItemType.lost ? AppColors.danger : AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _itemType = ItemType.found),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: _itemType == ItemType.found ? AppColors.surfaceWhite : Colors.transparent,
                              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                              boxShadow: _itemType == ItemType.found
                                  ? [
                                      BoxShadow(
                                        color: Colors.black.withValues(alpha: 0.05),
                                        blurRadius: 4,
                                        offset: const Offset(0, 1),
                                      ),
                                    ]
                                  : null,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.volunteer_activism_rounded,
                                  size: 18,
                                  color: _itemType == ItemType.found ? AppColors.success : AppColors.textSecondary,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'I Found an Item',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: _itemType == ItemType.found ? FontWeight.w700 : FontWeight.w500,
                                    color: _itemType == ItemType.found ? AppColors.success : AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                ],

                // Photos Section
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Item Photos',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textHeading),
                    ),
                    Text(
                      (_existingPhotoUrls.isEmpty && _selectedImages.isEmpty)
                          ? 'Optional'
                          : '${_existingPhotoUrls.length + _selectedImages.length} photo${(_existingPhotoUrls.length + _selectedImages.length) > 1 ? 's' : ''}',
                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                const Text(
                  'Upload clear photos showing the item appearance.',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: AppSpacing.sm),

                // Photo preview list or empty picker
                SizedBox(
                  height: 100,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      // Add Photo Buttons
                      GestureDetector(
                        onTap: () => _showPhotoSourceDialog(),
                        child: Container(
                          width: 100,
                          height: 100,
                          decoration: BoxDecoration(
                            color: AppColors.surfaceWhite,
                            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                            border: Border.all(color: AppColors.borderLight, width: 1.5),
                          ),
                          child: const Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.add_a_photo_outlined, color: AppColors.primary, size: 28),
                              SizedBox(height: 4),
                              Text('Add Photo', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.primary)),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),

                      // Existing photo thumbnails (when editing)
                      ...List.generate(_existingPhotoUrls.length, (idx) {
                        return Padding(
                          padding: const EdgeInsets.only(right: AppSpacing.sm),
                          child: Stack(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                                child: Container(
                                  width: 100,
                                  height: 100,
                                  color: AppColors.surfaceVariant,
                                  child: AppImage(
                                    url: _existingPhotoUrls[idx],
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ),
                              Positioned(
                                top: 4,
                                right: 4,
                                child: GestureDetector(
                                  onTap: () => _removeExistingImage(idx),
                                  child: Container(
                                    padding: const EdgeInsets.all(4),
                                    decoration: const BoxDecoration(
                                      color: Colors.black54,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(Icons.close_rounded, size: 14, color: AppColors.surfaceWhite),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),

                      // Selected image thumbnails
                      ...List.generate(_selectedImages.length, (idx) {
                        return Padding(
                          padding: const EdgeInsets.only(right: AppSpacing.sm),
                          child: Stack(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                                child: Container(
                                  width: 100,
                                  height: 100,
                                  color: AppColors.surfaceVariant,
                                  child: idx < _selectedImageBytes.length
                                      ? Image.memory(_selectedImageBytes[idx], fit: BoxFit.cover)
                                      : const SizedBox.shrink(),
                                ),
                              ),
                              Positioned(
                                top: 4,
                                right: 4,
                                child: GestureDetector(
                                  onTap: () => _removeImage(idx),
                                  child: Container(
                                    padding: const EdgeInsets.all(4),
                                    decoration: const BoxDecoration(
                                      color: Colors.black54,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(Icons.close_rounded, size: 14, color: AppColors.surfaceWhite),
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
                const SizedBox(height: AppSpacing.lg),

                // Item Title
                _buildFieldLabel('Item Title *', 'e.g. Silver Hydro Flask 32oz, Blue Backpack'),
                TextFormField(
                  controller: _titleController,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(hintText: 'Enter a concise, descriptive title'),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Title is required';
                    if (v.trim().length < 3) return 'Title must be at least 3 characters';
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.md),

                // Category
                _buildFieldLabel('Category *', 'Select the category of the item'),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.inputBackground,
                    borderRadius: BorderRadius.circular(AppSpacing.inputRadius),
                    border: Border.all(color: AppColors.inputBorder, width: 1.2),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _selectedCategory,
                      isExpanded: true,
                      icon: const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.inactiveGrey),
                      items: categories.map((cat) {
                        return DropdownMenuItem(value: cat, child: Text(cat, style: const TextStyle(fontSize: 14)));
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() {
                            _selectedCategory = val;
                            if (_selectedCategory != 'Electronics') {
                              _lockScreenController.clear();
                            }
                          });
                        }
                      },
                    ),
                  ),
                ),
                if (_selectedCategory == 'Other') ...[
                  const SizedBox(height: AppSpacing.xs),
                  TextFormField(
                    controller: _customCategoryController,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      hintText: 'Specify category (e.g. Tumbler, Water Bottle, Umbrella)',
                    ),
                    validator: (v) {
                      if (_selectedCategory == 'Other' && (v == null || v.trim().isEmpty)) {
                        return 'Please specify the category';
                      }
                      return null;
                    },
                  ),
                ],
                const SizedBox(height: AppSpacing.md),

                // Location
                _buildFieldLabel('Location *', 'Where was it lost or found?'),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.inputBackground,
                    borderRadius: BorderRadius.circular(AppSpacing.inputRadius),
                    border: Border.all(color: AppColors.inputBorder, width: 1.2),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _selectedLocation,
                      isExpanded: true,
                      icon: const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.inactiveGrey),
                      items: commonLocations.map((loc) {
                        return DropdownMenuItem(value: loc, child: Text(loc, style: const TextStyle(fontSize: 14)));
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) setState(() => _selectedLocation = val);
                      },
                    ),
                  ),
                ),
                if (_selectedLocation == 'Other (specify)') ...[
                  const SizedBox(height: AppSpacing.xs),
                  TextFormField(
                    controller: _customLocationController,
                    decoration: const InputDecoration(
                      hintText: 'Specify exact location (e.g. Science Hall 3rd floor)',
                    ),
                    validator: (v) {
                      if (_selectedLocation == 'Other (specify)' && (v == null || v.trim().isEmpty)) {
                        return 'Please specify the location';
                      }
                      return null;
                    },
                  ),
                ],
                const SizedBox(height: AppSpacing.md),

                // Incident Date & Time
                _buildFieldLabel(
                  _itemType == ItemType.lost ? 'Date & Time Lost *' : 'Date & Time Found *',
                  'When did the incident occur?',
                ),
                InkWell(
                  onTap: _selectDateTime,
                  borderRadius: BorderRadius.circular(AppSpacing.inputRadius),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 14),
                    decoration: BoxDecoration(
                      color: AppColors.inputBackground,
                      borderRadius: BorderRadius.circular(AppSpacing.inputRadius),
                      border: Border.all(color: AppColors.inputBorder, width: 1.2),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.calendar_today_outlined, color: AppColors.inactiveGrey, size: 20),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            dateFormat.format(_incidentDateTime),
                            style: const TextStyle(fontSize: 14, color: AppColors.textHeading),
                          ),
                        ),
                        const Icon(Icons.access_time_rounded, color: AppColors.inactiveGrey, size: 20),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Public Description
                _buildFieldLabel(
                  'Public Description *',
                  'Visible to everyone in community search results',
                ),
                TextFormField(
                  controller: _descriptionController,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    hintText: 'Describe general color, brand, condition, and any accessories. DO NOT include private identifying details here.',
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Description is required';
                    if (v.trim().length < 5) return 'Please provide more details (at least 5 chars)';
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.lg),

                // Private Details Card (NEVER APPEARS IN PUBLIC LISTINGS)
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.primarySurface.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.shield_outlined, color: AppColors.primary, size: 20),
                          SizedBox(width: AppSpacing.sm),
                          Text(
                            'Private Identifying Details',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primaryDark,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      const Text(
                        '🔒 Kept strictly confidential. NEVER appears in public listings. Used exclusively to verify rightful ownership when someone claims this item.',
                        style: TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.4),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      TextFormField(
                        controller: _privateDetailsController,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          hintText: 'e.g. Scratches on bottom corner, sticker on back cover, item contents inside small zipper pocket...',
                          fillColor: AppColors.surfaceWhite,
                        ),
                      ),
                      if (_selectedCategory == 'Electronics') ...[
                        const SizedBox(height: AppSpacing.md),
                        const Text(
                          'Lock Screen Wallpaper or Passcode Pattern',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryDark,
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Applicable for phones, tablets, or laptops',
                          style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        TextFormField(
                          controller: _lockScreenController,
                          decoration: const InputDecoration(
                            hintText: 'e.g. Blue mountain wallpaper, 4-digit PIN, L-shape pattern',
                            fillColor: AppColors.surfaceWhite,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Contact Details (kept private)
                _buildFieldLabel(
                  'Private Contact Info (Optional)',
                  'Hidden from public view. Used only by office staff for handover coordination.',
                ),
                TextFormField(
                  controller: _contactDetailsController,
                  validator: validateOptionalContact,
                  decoration: const InputDecoration(
                    hintText: 'e.g. Mobile number or alternate email',
                    prefixIcon: Icon(Icons.phone_outlined, color: AppColors.inactiveGrey),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Found Item: Holding Office Toggle (or Office-held notice for admin)
                if (_itemType == ItemType.found) ...[
                  if (isAdminFoundOnly)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: AppColors.primarySurface,
                        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                        border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.business_center_rounded, color: AppColors.primary, size: 22),
                          SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Held by Lost & Found Office',
                                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.primaryDark),
                                ),
                                Text(
                                  'This found item is recorded as at the office from the start and needs no turnover process.',
                                  style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceWhite,
                        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.business_center_outlined, color: AppColors.primary, size: 22),
                          const SizedBox(width: AppSpacing.sm),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Deposited at Office Desk',
                                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                                ),
                                Text(
                                  'Send a turnover request to the office (requires acceptance & photo proof)',
                                  style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            value: _isHoldingOffice,
                            onChanged: (val) => setState(() => _isHoldingOffice = val),
                            activeTrackColor: AppColors.primary,
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: AppSpacing.lg),
                ],

                // Submit Button
                SizedBox(
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _isSubmitting ? null : _handleSubmit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _itemType == ItemType.lost ? AppColors.danger : AppColors.primary,
                      foregroundColor: AppColors.surfaceWhite,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusMd)),
                    ),
                    child: _isSubmitting
                        ? Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.surfaceWhite),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Text(_uploadProgressText, style: const TextStyle(fontSize: 14)),
                            ],
                          )
                        : Text(
                            widget.editItem != null
                                ? (_itemType == ItemType.lost ? 'Update Lost Item Report' : 'Update Found Item Report')
                                : (_itemType == ItemType.lost ? 'Publish Lost Item Report' : 'Publish Found Item Report'),
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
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
                title: const Text('Take Photo with Camera'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _pickImage(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined, color: AppColors.primary),
                title: const Text('Choose from Photo Gallery'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _pickImage(ImageSource.gallery);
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
          Text(
            title,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textHeading),
          ),
          if (subtitle.isNotEmpty)
            Text(
              subtitle,
              style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
            ),
        ],
      ),
    );
  }
}
