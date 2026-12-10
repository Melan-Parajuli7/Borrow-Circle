import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/constants/app_static.dart';
import '../utils/validators.dart';
import '../widgets/app_widgets.dart';
import '../viewmodels/group_viewmodel.dart';
import '../viewmodels/item_viewmodel.dart';
import '../../data/models/item_model.dart';

/// Screen for creating or editing an item listing.
class AddItemScreen extends StatefulWidget {
  /// The item being edited, if any.
  final ItemModel? editItem;

  /// When set, the item is created as a group item under this group name.
  final String? presetGroupName;
  const AddItemScreen({super.key, this.editItem, this.presetGroupName});

  @override
  State<AddItemScreen> createState() => _AddItemScreenState();
}

class _AddItemScreenState extends State<AddItemScreen> {
  final _formKey = GlobalKey<FormState>();

  final _title = TextEditingController();
  final _description = TextEditingController();
  final _category = TextEditingController();
  final _groupName = TextEditingController();

  // Pricing fields the lister sets (see the Pricing section below).
  final _depositAmount = TextEditingController();
  final _perDayCharge = TextEditingController();
  final _insuranceAmount = TextEditingController();

  static const _createNewGroupKey = '__create_new_group__';

  String _condition = 'good';
  bool _isGroupItem = false;
  String? _selectedGroupDropdown;
  String? _pickupZone;
  bool _isExamEssential = false;
  double _minBorrowerRating = 0;
  final List<XFile> _photos = [];
  String? _existingImageUrl;

  @override
  void initState() {
    super.initState();
    if (widget.editItem != null) {
      _populateFields(widget.editItem!);
    } else if (widget.presetGroupName != null) {
      _isGroupItem = true;
      _groupName.text = widget.presetGroupName!;
      _selectedGroupDropdown = widget.presetGroupName!;
    }
  }

  void _populateFields(ItemModel item) {
    _title.text = item.title;
    _description.text = item.description ?? '';
    _category.text = item.category ?? '';
    _condition = item.condition;
    _isGroupItem = item.isGroupItem;
    _groupName.text = item.groupName ?? '';
    _selectedGroupDropdown = item.groupName;
    _pickupZone = item.pickupZone;
    _isExamEssential = item.isExamEssential;
    _minBorrowerRating = item.minBorrowerRating;
    _existingImageUrl = item.imageUrl;
    // Prices come back as numbers; an empty field means 0 / not set.
    _depositAmount.text = _amountText(item.depositAmount);
    _perDayCharge.text = _amountText(item.perDayCharge);
    _insuranceAmount.text = _amountText(item.insuranceAmount);
  }

  /// Formats an amount for a text field: "1000" / "12.50", empty when 0.
  static String _amountText(double amount) {
    if (amount <= 0) return '';
    final rounded = (amount * 100).round() / 100;
    return rounded == rounded.truncate()
        ? rounded.toInt().toString()
        : rounded.toStringAsFixed(2);
  }

  /// Reads a pricing field; anything that does not parse counts as 0.
  static double _amount(String text) =>
      double.tryParse(text.trim()) ?? 0;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _category.dispose();
    _groupName.dispose();
    _depositAmount.dispose();
    _perDayCharge.dispose();
    _insuranceAmount.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    if (_photos.length >= 5) return;
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1200,
      maxHeight: 1200,
      imageQuality: 78,
    );
    if (picked != null && mounted) {
      setState(() => _photos.add(picked));
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final itemViewModel = context.read<ItemViewModel>();
    final primaryPath = _photos.isNotEmpty ? _photos.first.path : null;
    final bool ok;
    if (widget.editItem != null) {
      ok =
          await itemViewModel.updateItem(
            widget.editItem!.id,
            title: _title.text,
            description: _description.text.isEmpty ? null : _description.text,
            category: _category.text.isEmpty ? null : _category.text,
            condition: _condition,
            isGroupItem: _isGroupItem,
            groupName: _isGroupItem ? _groupName.text.trim() : null,
            imagePath: primaryPath,
            depositAmount: _amount(_depositAmount.text),
            perDayCharge: _amount(_perDayCharge.text),
            insuranceAmount: _amount(_insuranceAmount.text),
            minBorrowerRating: _minBorrowerRating,
            pickupZone: _pickupZone,
            isExamEssential: _isExamEssential,
          ) !=
          null;
    } else {
      ok =
          await itemViewModel.createItem(
            title: _title.text,
            description: _description.text.isEmpty ? null : _description.text,
            category: _category.text.isEmpty ? null : _category.text,
            condition: _condition,
            isGroupItem: _isGroupItem,
            groupName: _isGroupItem ? _groupName.text.trim() : null,
            imagePath: primaryPath,
            depositAmount: _amount(_depositAmount.text),
            perDayCharge: _amount(_perDayCharge.text),
            insuranceAmount: _amount(_insuranceAmount.text),
            minBorrowerRating: _minBorrowerRating,
            pickupZone: _pickupZone,
            isExamEssential: _isExamEssential,
          ) !=
          null;
    }
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context);
    } else {
      showSnack(
        context,
        itemViewModel.error ?? 'Failed to save item',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final itemViewModel = context.watch<ItemViewModel>();
    final groupViewModel = context.watch<GroupViewModel>();
    final loading = itemViewModel.isSaving;
    final isEditing = widget.editItem != null;
    final scheme = Theme.of(context).colorScheme;

    final existingNames = <String>{
      for (final g in groupViewModel.groups) g.name,
      if (widget.presetGroupName != null &&
          widget.presetGroupName!.trim().isNotEmpty)
        widget.presetGroupName!.trim(),
      if (widget.editItem?.groupName != null &&
          widget.editItem!.groupName!.trim().isNotEmpty)
        widget.editItem!.groupName!.trim(),
    }.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

    final activeDropdown =
        _selectedGroupDropdown == _createNewGroupKey ||
            (existingNames.isEmpty && _isGroupItem)
        ? _createNewGroupKey
        : (existingNames.contains(_selectedGroupDropdown)
              ? _selectedGroupDropdown
              : (existingNames.isNotEmpty ? existingNames.first : _createNewGroupKey));

    if (_isGroupItem &&
        activeDropdown != _createNewGroupKey &&
        _groupName.text.trim().isEmpty) {
      _groupName.text = activeDropdown ?? '';
    }

    final photoCount =
        _photos.length + (_photos.isEmpty && _existingImageUrl != null ? 1 : 0);

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ScreenHeader(title: isEditing ? 'Edit item' : 'List a New Item'),
                const SizedBox(height: 8),
                Text(
                  isEditing
                      ? 'Update the details below.'
                      : 'Fill in the details below to list your item.',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 20),

                // Who are you listing for? (PDF p. 11)
                Text(
                  'Who are you listing for?',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _OwnerTypeCard(
                        icon: Icons.person_outline,
                        title: 'Individual',
                        subtitle: 'Your own item',
                        selected: !_isGroupItem,
                        onTap: () => setState(() => _isGroupItem = false),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _OwnerTypeCard(
                        icon: Icons.groups_outlined,
                        title: 'Group',
                        subtitle: 'Shared inventory',
                        selected: _isGroupItem,
                        onTap: () => setState(() {
                          _isGroupItem = true;
                          if (_selectedGroupDropdown == null &&
                              existingNames.isNotEmpty) {
                            _selectedGroupDropdown = existingNames.first;
                            _groupName.text = existingNames.first;
                          }
                        }),
                      ),
                    ),
                  ],
                ),
                if (_isGroupItem) ...[
                  const SizedBox(height: 16),
                  Text(
                    'List under group',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                      color: scheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (existingNames.isNotEmpty)
                    DropdownButtonFormField<String>(
                      initialValue: activeDropdown,
                      decoration: const InputDecoration(),
                      items: [
                        for (final name in existingNames)
                          DropdownMenuItem(value: name, child: Text(name)),
                        const DropdownMenuItem(
                          value: _createNewGroupKey,
                          child: Text('+ Create new group...'),
                        ),
                      ],
                      onChanged: (v) {
                        setState(() {
                          _selectedGroupDropdown = v;
                          if (v != null && v != _createNewGroupKey) {
                            _groupName.text = v;
                          } else {
                            _groupName.clear();
                          }
                        });
                      },
                    ),
                  if (activeDropdown == _createNewGroupKey ||
                      existingNames.isEmpty) ...[
                    if (existingNames.isNotEmpty) const SizedBox(height: 12),
                    AppTextField(
                      controller: _groupName,
                      label: existingNames.isEmpty ? 'Group name' : 'New group name',
                      hint: 'e.g., IoT Group',
                      validator: Validators.groupName,
                    ),
                  ],
                ],
                const SizedBox(height: 20),

                // Multi-photo picker (up to 5 photos, PDF p. 11)
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      if (_existingImageUrl != null && _photos.isEmpty) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Image.network(
                            AppStatic.imageUrl(_existingImageUrl)!,
                            width: 92,
                            height: 92,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Container(
                              width: 92,
                              height: 92,
                              color: scheme.surfaceContainer,
                              child: Icon(
                                Icons.image_outlined,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      for (var i = 0; i < _photos.length; i++) ...[
                        Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                              child: Image.file(
                                File(_photos[i].path),
                                width: 92,
                                height: 92,
                                fit: BoxFit.cover,
                              ),
                            ),
                            Positioned(
                              top: 4,
                              right: 4,
                              child: InkWell(
                                onTap: () =>
                                    setState(() => _photos.removeAt(i)),
                                child: CircleAvatar(
                                  radius: 11,
                                  backgroundColor: scheme.surface.withValues(
                                    alpha: 0.9,
                                  ),
                                  child: Icon(
                                    Icons.close,
                                    size: 14,
                                    color: scheme.onSurface,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 10),
                      ],
                      if (photoCount < 5)
                        InkWell(
                          onTap: _pickImage,
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            width: 92,
                            height: 92,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: scheme.outline),
                              color: scheme.surfaceContainer,
                            ),
                            child: Icon(
                              Icons.photo_camera_outlined,
                              size: 30,
                              color: scheme.primary,
                            ),
                          ),
                        ),
                      const SizedBox(width: 14),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Add photos',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                              color: scheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '$photoCount of 5 added\nShow the item\'s condition.',
                            style: TextStyle(
                              fontSize: 12,
                              height: 1.35,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Title
                AppTextField(
                  controller: _title,
                  label: 'Title',
                  hint: 'e.g., MacBook Pro 13"',
                  validator: Validators.itemTitle,
                ),
                const SizedBox(height: 16),

                // Description
                AppTextField(
                  controller: _description,
                  label: 'Description (optional)',
                  hint: 'Condition, accessories, etc.',
                  maxLines: 3,
                ),
                const SizedBox(height: 16),

                // Category
                AppTextField(
                  controller: _category,
                  label: 'Category (optional)',
                  hint: 'Electronics, Textbooks, etc.',
                ),
                const SizedBox(height: 16),

                // Condition
                Text(
                  'Condition',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: AppStatic.conditions.map((c) {
                    final selected = c == _condition;
                    return ChoiceChip(
                      label: Text(AppStatic.pretty(c)),
                      selected: selected,
                      onSelected: (_) => setState(() => _condition = c),
                      selectedColor: scheme.primaryContainer,
                      labelStyle: TextStyle(
                        color: selected
                            ? scheme.primary
                            : scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 24),

                // Pricing section (lister's prices for this item)
                Text(
                  'Pricing',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 18,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'What the borrower pays. Leave a field empty to skip that '
                  'charge.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                PricingField(
                  controller: _depositAmount,
                  label: 'Deposit Amount',
                  hint: '200',
                  validator: (v) => Validators.priceField(
                    v,
                    'Deposit amount',
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Refundable hold, paid up front and returned when the item '
                  'comes back.',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                PricingField(
                  controller: _perDayCharge,
                  label: 'Per-Day Charge',
                  hint: '50',
                  validator: (v) => Validators.priceField(
                    v,
                    'Per-day charge',
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Rent charged for every day the item is out.',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                PricingField(
                  controller: _insuranceAmount,
                  label: 'Insurance Amount',
                  hint: '100',
                  validator: (v) => Validators.priceField(
                    v,
                    'Insurance amount',
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'A one-time fee that covers the item if it is damaged '
                  'while on loan.',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Campus pickup zone (optional)',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final zone in AppStatic.pickupZones)
                      ChoiceChip(
                        label: Text(zone),
                        selected: _pickupZone == zone,
                        onSelected: (v) =>
                            setState(() => _pickupZone = v ? zone : null),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  'Minimum borrower rating required',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final r in const [0.0, 3.5, 4.0, 4.5])
                      ChoiceChip(
                        label: Text(r == 0 ? 'Anyone' : '${r.toStringAsFixed(1)} \u2605+'),
                        selected: _minBorrowerRating == r,
                        onSelected: (_) =>
                            setState(() => _minBorrowerRating = r),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Tag as Exam-Week Essential',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text('Helps students find exam tools faster'),
                  value: _isExamEssential,
                  onChanged: (v) => setState(() => _isExamEssential = v),
                ),
                const SizedBox(height: 24),

                if (_isGroupItem) ...[
                  InfoBanner(
                    icon: Icons.groups_outlined,
                    text:
                        'Listing under ${_groupName.text.trim().isEmpty ? 'your group' : _groupName.text.trim()}. Group coordinators can manage requests for this item.',
                  ),
                  const SizedBox(height: 16),
                ] else
                  const SizedBox(height: 8),

                PrimaryButton(
                  text: isEditing
                      ? 'Save Changes'
                      : (_isGroupItem ? 'Publish Group Listing' : 'List Item'),
                  icon: Icons.arrow_forward,
                  isLoading: loading,
                  onPressed: _submit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OwnerTypeCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  const _OwnerTypeCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected
              ? scheme.primaryContainer.withValues(alpha: 0.45)
              : scheme.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? scheme.primary : scheme.outline,
            width: selected ? 1.8 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  icon,
                  color: selected ? scheme.primary : scheme.onSurfaceVariant,
                ),
                const Spacer(),
                Icon(
                  selected
                      ? Icons.check_circle
                      : Icons.radio_button_unchecked,
                  size: 20,
                  color: selected ? scheme.primary : scheme.outline,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              title,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 15,
                color: scheme.onSurface,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
