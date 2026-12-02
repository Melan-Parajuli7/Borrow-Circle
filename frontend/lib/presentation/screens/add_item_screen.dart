import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/constants/app_static.dart';
import '../utils/validators.dart';
import '../widgets/app_widgets.dart';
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

  String _condition = 'good';
  bool _isGroupItem = false;
  XFile? _image;
  String? _existingImageUrl;

  @override
  void initState() {
    super.initState();
    if (widget.editItem != null) {
      _populateFields(widget.editItem!);
    } else if (widget.presetGroupName != null) {
      _isGroupItem = true;
      _groupName.text = widget.presetGroupName!;
    }
  }

  void _populateFields(ItemModel item) {
    _title.text = item.title;
    _description.text = item.description ?? '';
    _category.text = item.category ?? '';
    _condition = item.condition;
    _isGroupItem = item.isGroupItem;
    _groupName.text = item.groupName ?? '';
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
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
    );
    if (picked != null && mounted) {
      setState(() => _image = picked);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final itemViewModel = context.read<ItemViewModel>();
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
            imagePath: _image?.path,
            depositAmount: _amount(_depositAmount.text),
            perDayCharge: _amount(_perDayCharge.text),
            insuranceAmount: _amount(_insuranceAmount.text),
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
            imagePath: _image?.path,
            depositAmount: _amount(_depositAmount.text),
            perDayCharge: _amount(_perDayCharge.text),
            insuranceAmount: _amount(_insuranceAmount.text),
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
    final loading = itemViewModel.isSaving;
    final isEditing = widget.editItem != null;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ScreenHeader(title: isEditing ? 'Edit item' : 'List an item'),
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
                const SizedBox(height: 24),

                // Image picker
                InkWell(
                  onTap: _pickImage,
                  borderRadius: BorderRadius.circular(16),
                  child: Ink(
                    height: 200,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: scheme.outline),
                      color: scheme.surfaceContainer,
                    ),
                    child: _image != null
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: Image.file(
                              File(_image!.path),
                              fit: BoxFit.cover,
                              width: double.infinity,
                            ),
                          )
                        : _existingImageUrl != null
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: Image.network(
                              AppStatic.imageUrl(_existingImageUrl)!,
                              fit: BoxFit.cover,
                              width: double.infinity,
                              errorBuilder: (_, _, _) => Center(
                                child: Icon(
                                  Icons.add_photo_alternate_outlined,
                                  size: 48,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          )
                        : Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.add_photo_alternate_outlined,
                                  size: 48,
                                  color: scheme.onSurfaceVariant,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Tap to add photo',
                                  style: TextStyle(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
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
                const SizedBox(height: 24),

                // Group item toggle
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Group item',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 16,
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                    Switch(
                      value: _isGroupItem,
                      onChanged: (v) => setState(() => _isGroupItem = v),
                      activeColor: scheme.primary,
                    ),
                  ],
                ),
                if (_isGroupItem) ...[
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _groupName,
                    label: 'Group name',
                    hint: 'e.g., IoT Club',
                    validator: Validators.groupName,
                  ),
                ],

                const SizedBox(height: 32),
                PrimaryButton(
                  text: isEditing ? 'Save Changes' : 'List Item',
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
