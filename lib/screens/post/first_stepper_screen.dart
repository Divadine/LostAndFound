import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lost_and_found/api_providers/api_client.dart';
import 'package:lost_and_found/controllers/auth_controllers.dart';
import 'package:lost_and_found/enums/current_state.dart';
import 'package:lost_and_found/models/categories_model/category_model.dart';
import 'package:lost_and_found/models/categories_model/color_model.dart';
import 'package:lost_and_found/models/categories_model/dynamic_fields_model.dart';
import 'package:lost_and_found/models/categories_model/dynamic_value_model.dart';
import 'package:lost_and_found/models/categories_model/sub_category_model.dart';
import 'package:lost_and_found/models/posts_model/selected_location_model.dart';
import 'package:lost_and_found/repository/Auth_repository.dart';
import 'package:lost_and_found/services/app_recorder_service.dart';
import 'package:lost_and_found/shared_widgets/app_bar.dart';
import 'package:lost_and_found/shared_widgets/app_button.dart';
import 'package:lost_and_found/shared_widgets/app_dropdown_field.dart';
import 'package:lost_and_found/shared_widgets/app_icon_widget.dart';
import 'package:lost_and_found/shared_widgets/app_step_indicator.dart';
import 'package:lost_and_found/shared_widgets/app_text.dart';
import 'package:lost_and_found/shared_widgets/app_text_field.dart';
import 'package:lost_and_found/shared_widgets/full_screen_image_viewer.dart';
import 'package:lost_and_found/shared_widgets/no_internet_widget.dart';
import 'package:lost_and_found/utils/app_colors.dart';
import 'package:lost_and_found/utils/app_dialog.dart';
import 'package:lost_and_found/utils/app_images.dart';
import 'package:lost_and_found/utils/app_preferences.dart';
import 'package:lost_and_found/utils/app_routes.dart';
import 'package:lost_and_found/utils/app_ui_helper.dart';
import 'package:lost_and_found/utils/app_utils.dart';

class FirstStepperScreen extends StatefulWidget {
  final CategoryModel category;
  final SubCategoryModel? subCategory; // nullable — null when category = "Others"
  final int postType;

  const FirstStepperScreen({
    super.key,
    required this.category,
    this.subCategory,
    required this.postType,
  });

  @override
  State<FirstStepperScreen> createState() => _FirstStepperScreenState();
}

class _FirstStepperScreenState extends State<FirstStepperScreen> {
  final authController = AuthControllers(
    authRepository: AuthRepository(apiClient: ApiClient()),
  );

  List<DynamicFieldsModel> dynamicFields = [];

  bool isLoading = true;
  bool isSubmitting = false;
  String? errorMessage;
  bool _isPickingImage = false;

  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  bool _isOffline = false;

  final TextEditingController itemNameController = TextEditingController();
  final TextEditingController descriptionController = TextEditingController(); // generic mode only
  final TextEditingController categoryController = TextEditingController();
  final TextEditingController subCategoryController = TextEditingController();

  final Map<int, TextEditingController> textControllers = {};
  final Map<int, String?> selectedDropdownValues = {};
  final Map<int, List<DynamicValueModel>> dropdownItems = {};
  final Map<int, bool> dropdownLoading = {};
  final Map<int, String?> dropdownError = {};
  final Map<int, int?> dropdownParent = {};

  final MenuController _colorMenuController = MenuController();
  final Map<int, MenuController> _dynamicMenuControllers = {};

  void _closeAllDropdowns() {
    if (_colorMenuController.isOpen) {
      _colorMenuController.close();
    }
    for (final controller in _dynamicMenuControllers.values) {
      if (controller.isOpen) {
        controller.close();
      }
    }
  }

  //final Map<int, String> _errorMessages = {};


  bool _validateFields() {
    if (_isGenericMode) return true;

    final Map<int, String> newErrors = {};

    for (final field in dynamicFields) {
      if (field.fieldType == DynamicFieldType.text ||
          field.fieldType == DynamicFieldType.textarea) {
        final val = textControllers[field.id]?.text.trim() ?? '';
        if (val.isEmpty) {
          if (field.isRequired) {
            newErrors[field.id] = 'This field is required';
          }
        } else {
          final validation = field.fieldValidation;
          if (validation == 'numeric') {
            if (!RegExp(r'^[0-9]+$').hasMatch(val)) {
              newErrors[field.id] = 'Only numbers are allowed';
            }
          } else if (validation == 'alphabetic') {
            if (!RegExp(r'^[a-zA-Z ]+$').hasMatch(val)) {
              newErrors[field.id] = 'Only letters are allowed';
            }
          }  else if (validation == 'alphanumeric') {
            // Letters, numbers, spaces and special characters are all allowed
            if (!RegExp(r'^[a-zA-Z0-9\s\p{P}\p{S}]+$', unicode: true).hasMatch(val)) {
              newErrors[field.id] = 'Only letters, numbers and special characters are allowed';
            }
          }
        }
      } else if (field.fieldType == DynamicFieldType.dropdown) {
        if (!field.isRequired) continue;

        final options = dropdownItems[field.id] ?? [];
        final isLoadingOptions = dropdownLoading[field.id] ?? false;
        if (options.isEmpty && !isLoadingOptions) {
          continue;
        }
        final val = selectedDropdownValues[field.id];
        if (val == null || val.trim().isEmpty) {
          newErrors[field.id] = 'This field is required';
        }
      }
    }
    //
    // setState(() {
    //
    //   _errorMessages.clear();
    //   _errorMessages.addAll(newErrors);
    // });

    return newErrors.isEmpty ;
  }

  // Dedicated color dropdown — always from getColors, never from
  // getDynamicFields/getDynamicNestedValues, in every mode.
  List<ColorModel> colorOptions = [];
  bool isLoadingColors = false;
  String? selectedColor;


  final List<File> selectedImages = [];
  final ImagePicker _picker = ImagePicker();
  static const int maxImages = 4;

  // Persistent data for Step 2
  String? _step2TextLocation;
  List<SelectedLocationModel>? _step2Locations;
  DateTime? _step2Date;
  String? _step2Description;
  XFile? _step2Video;
  bool _hasVisitedStep2 = false;

  // True for: (1) top-level category = "Others" (no subcategory step at all),
  // or (2) a real category was chosen but subcategory = "Not Sure"/"Others".
  bool get _isGenericMode {
    final catName = widget.category.name?.toLowerCase().trim() ?? '';
    if (catName == 'others') return true;
    final subName = widget.subCategory?.name.toLowerCase().trim() ?? '';
    return subName == 'not sure' || subName == 'others';
  }

  bool _isColorField(DynamicFieldsModel field) {
    final name = field.displayName.toLowerCase().trim();
    return name == 'color' || name == 'colour';
  }

  @override
  void initState() {
    super.initState();
    categoryController.text = widget.category.name ?? '';
    subCategoryController.text = widget.subCategory?.name ?? '';
    _initConnectivityListener();
    _fetchColors();

    // Ensure recorder is clean when starting a new post flow
    AppRecorderService.instance.deleteRecording();

    if (_isGenericMode) {
      // No subcategory-driven fields to load in generic mode.
      setState(() => isLoading = false);
    } else {
      _fetchDynamicFields();
    }
  }

  void _initConnectivityListener() async {
    final results = await Connectivity().checkConnectivity();
    _updateOfflineStatus(results);
    _connectivitySub = Connectivity().onConnectivityChanged.listen(_updateOfflineStatus);
  }

  void _updateOfflineStatus(List<ConnectivityResult> results) {
    final offline = results.contains(ConnectivityResult.none) || results.isEmpty;
    if (!mounted) return;

    final wasOffline = _isOffline;
    setState(() {
      _isOffline = offline;
    });

    if (wasOffline && !offline && (dynamicFields.isEmpty && !_isGenericMode)) {
      _fetchDynamicFields();
    }
  }

  @override
  void dispose() {
    _closeAllDropdowns();
    _connectivitySub?.cancel();
    itemNameController.dispose();
    descriptionController.dispose();
    categoryController.dispose();
    subCategoryController.dispose();
    for (final controller in textControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _fetchColors() async {
    if (_isOffline) {
      return;
    }
    setState(() => isLoadingColors = true);

    final response = await authController.getColors();

    if (!mounted) return;

    setState(() {
      isLoadingColors = false;
      if (response.isSuccess && response.data != null) {
        colorOptions = response.data!;
      }
    });
  }

  Future<void> _fetchDynamicFields() async {
    if (_isOffline) {
      setState(() {
        isLoading = false;
      });
      return;
    }
    setState(() {
      isLoading = true;
      errorMessage = null;
    });

    final response = await authController.getDynamicFields(subCatId: widget.subCategory!.id);

    if (!mounted) return;

    if (!response.isSuccess || response.data == null) {
      setState(() {
        errorMessage = response.currentState == CurrentState.noInternet
            ? 'No internet connection. Please check your network.'
            : (response.message.isNotEmpty ? response.message : 'Failed to load fields');
        isLoading = false;
      });
      return;
    }

    final fields = response.data!.where((f) => !_isColorField(f)).toList();

    for (final field in fields) {
      if (field.fieldType == DynamicFieldType.text || field.fieldType == DynamicFieldType.textarea) {
        textControllers[field.id] = TextEditingController();
      }
    }

    int? lastDropdownFieldId;
    for (final field in fields) {
      if (field.fieldType == DynamicFieldType.dropdown) {
        dropdownParent[field.id] = lastDropdownFieldId;
        dropdownItems[field.id] = [];
        dropdownLoading[field.id] = false;
        dropdownError[field.id] = null;
        lastDropdownFieldId = field.id;
      }
    }

    setState(() {
      dynamicFields = fields;
      isLoading = false;
    });

    for (final field in fields) {
      if (field.fieldType == DynamicFieldType.dropdown && dropdownParent[field.id] == null) {
        _loadDropdownValues(field);
      }
    }
  }

  Future<void> _loadDropdownValues(DynamicFieldsModel field) async {
    setState(() {
      dropdownLoading[field.id] = true;
      dropdownError[field.id] = null;
    });

    final response = await authController.getDynamicValues(brandMasterName: field.dropdownMaster);

    if (!mounted) return;

    setState(() {
      dropdownLoading[field.id] = false;
      if (response.isSuccess && response.data != null) {
        dropdownItems[field.id] = response.data!;
      } else {
        dropdownItems[field.id] = [];
        dropdownError[field.id] = response.currentState == CurrentState.noInternet
            ? 'No internet connection.'
            : (response.message.isNotEmpty ? response.message : 'Failed to load options');
      }
    });
  }

  Future<void> _loadNestedDropdownValues(DynamicFieldsModel field, String parentValue) async {
    setState(() {
      dropdownLoading[field.id] = true;
      dropdownError[field.id] = null;
    });

    final response = await authController.getDynamicNestedValues(
      parentValue: parentValue,
      brandMasterName: field.dropdownMaster,
    );

    if (!mounted) return;

    setState(() {
      dropdownLoading[field.id] = false;
      if (response.isSuccess && response.data != null) {
        dropdownItems[field.id] = response.data!;
      } else {
        dropdownItems[field.id] = [];
        dropdownError[field.id] = response.currentState == CurrentState.noInternet
            ? 'No internet connection.'
            : (response.message.isNotEmpty ? response.message : 'Failed to load options');
      }
    });
  }

  void _resetDescendantsOf(int changedFieldId) {
    for (final field in dynamicFields) {
      if (field.fieldType == DynamicFieldType.dropdown && dropdownParent[field.id] == changedFieldId) {
        if (_dynamicMenuControllers[field.id]?.isOpen ?? false) {
          _dynamicMenuControllers[field.id]?.close();
        }
        selectedDropdownValues[field.id] = null;
        dropdownItems[field.id] = [];
        dropdownError[field.id] = null;
        _resetDescendantsOf(field.id);
      }
    }
  }

  void _onDropdownChanged(DynamicFieldsModel field, String? value) {
    setState(() {
     // _errorMessages.remove(field.id);
      selectedDropdownValues[field.id] = value;
      _resetDescendantsOf(field.id);
    });

    if (value == null) return;

    for (final childField in dynamicFields) {
      if (childField.fieldType == DynamicFieldType.dropdown && dropdownParent[childField.id] == field.id) {
        _loadNestedDropdownValues(childField, value);
      }
    }
  }


  Future<void> _pickImage() async {
    // Prevent multiple simultaneous picker requests
    if (_isPickingImage || selectedImages.length >= maxImages) {
      return;
    }

    _isPickingImage = true;

    try {
      final XFile? picked = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
      );

      if (!mounted || picked == null) return;

      setState(() {
        selectedImages.add(File(picked.path));
      });
    } on PlatformException catch (e) {
      debugPrint(
        'Image Picker PlatformException: ${e.code} - ${e.message}',
      );

      if (e.code == 'already_active') {
        debugPrint('Another image picker request is already active.');
      }
    } catch (e, stackTrace) {
      debugPrint('Image Picker Error: $e');
      debugPrintStack(stackTrace: stackTrace);
    } finally {
      _isPickingImage = false;
    }
  }


  void _removeImage(int index) {
    setState(() => selectedImages.removeAt(index));
  }

  Future<void> _onSubmit() async {
    _closeAllDropdowns();
    if (_isOffline) {
      AppSnackBar.show(context: context, message: 'No internet connection', icon: Icons.wifi_off);
      return;
    }
    if (!_validateFields()) {
      AppSnackBar.show(context: context, message: 'Please fill all mandatory fields');
      return;
    }

    if (selectedColor == null || selectedColor!.trim().isEmpty) { // <-- added
      AppSnackBar.show(context: context, message: 'Please select a color');
      return;
    }
    if (selectedImages.isEmpty) {
      AppSnackBar.show(context: context, message: 'Please upload at least one image');
      return;
    }

    // gather dynamic field values — only relevant in normal mode.
    // Color is deliberately excluded here; it's sent as its own top-level field.
    final postValues = <Map<String, String>>[];
    String? brandValue;

    if (!_isGenericMode) {
      postValues.add({
        'field': 'Subcategory',
        'value': widget.subCategory?.name ?? widget.category.name ?? ''
      });
      for (final field in dynamicFields) {
        String? value;

        if (field.fieldType == DynamicFieldType.text || field.fieldType == DynamicFieldType.textarea) {
          value = textControllers[field.id]?.text.trim();
        } else if (field.fieldType == DynamicFieldType.dropdown) {
          value = selectedDropdownValues[field.id];
        }
        if (value != null && value.isNotEmpty) {
          postValues.add({
            'field': field.displayName,
            'value': value,
            'required': field.isRequired ? '1' : '0',
          });
          if (field.displayName.toLowerCase() == 'brand') {
            brandValue = value;
          }
        }
      }
    } else {
      // Generic mode: add Item Description to postValues so it's preserved
      // and sent as a field, while allowing the main Description in Step 2 to be separate.
      final desc = descriptionController.text.trim();
      if (desc.isNotEmpty) {
        postValues.add({'field': 'Item Description', 'value': desc});
      }
    }

    // Label + value for the "Item Type" row shown later on the Preview
    // screen: in normal mode it's the chosen subcategory/category name,
    // in generic mode it's whatever the user typed as the item name.
    final itemTypeLabel = _isGenericMode ? 'Item Name' : 'Item Type';
    final itemTypeValue = _isGenericMode
        ? itemNameController.text.trim()
        : (widget.subCategory?.name ?? widget.category.name ?? '');

    final result = await AppRoutes.pushNamed(
      AppRoutes.secondStepperScreen,
      arguments: {
        'postType': widget.postType,
        'categoryId': widget.category.id,
        'subcategoryId': widget.subCategory?.id ?? 0,
        'itemName': _isGenericMode ? itemNameController.text.trim() : (brandValue ?? itemTypeValue),
        'selectedImages': selectedImages,
        'fieldValues': postValues,
        'prefillDescription': _step2Description,
        'itemTypeLabel': itemTypeLabel,
        'itemTypeValue': itemTypeValue,
        'color': selectedColor ?? '',
        'mainImage': selectedImages.isNotEmpty ? selectedImages.first : null,
        'initialTextLocation': _step2TextLocation,
        'initialLocations': _step2Locations,
        'initialDate': _step2Date,
        'initialVideo': _step2Video,
        'isResuming': _hasVisitedStep2,
      },
    );

    if (result != null && result is Map) {
      setState(() {
        _hasVisitedStep2 = true;
        _step2TextLocation = result['textLocation'];
        _step2Locations = result['locations'];
        _step2Date = result['selectedDate'];
        _step2Description = result['description'];
        _step2Video = result['selectedVideo'];
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _closeAllDropdowns();
        Navigator.of(context).pop();
      },
      child: Scaffold(
        backgroundColor: AppColors.white,
        appBar: CustomAppBar(
          title: widget.postType == 0 ? 'Post Lost Item' : 'Post Found Item',
          centerTitle: true,
          leadingSvg: AssetImages.backArrow,
          leadingIconColor: AppColors.primaryColor,
          onLeadingTap: () {
            _closeAllDropdowns();
            AppRoutes.pop();
          },
        ),
        body: Column(
          children: [
            const AppStepIndicator(currentStep: 1, totalSteps: 2),
            Expanded(
              child: _isOffline
                  ? const NoInternetWidget()
                  : isLoading
                  ? const Center(
                child: CircularProgressIndicator(),
              )
                  : errorMessage != null
                  ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(errorMessage!, textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      ElevatedButton(onPressed: _fetchDynamicFields, child: const Text('Retry')),
                    ],
                  ),
                ),
              )
                  : ListView(
                padding: const EdgeInsets.all(8),
                children: [
                  // Category — always shown, auto-filled, read-only
                  buildTextFieldWithHeading(
                    title: 'Category',
                    fieldWidget: AppTextField(
                      suffixIcon: AppIconWidget(assetPath: AssetImages.blueTick, size: 20).pad(),
                      readOnly: true,
                      borderColor: AppColors.fieldGrey.withAlpha(60),
                      borderRadius: BorderRadius.circular(5),
                      hintText: '',
                      textController: categoryController,
                      onChange: (v) {},
                      onSubmit: (v) {},
                    ).pad(),
                  ),
      
                  // Sub-Category — only shown when one was actually chosen
                  // (skipped when Category = "Others" was picked at the top level).
                  if (widget.subCategory != null)
                    buildTextFieldWithHeading(
                      title: 'Sub-Category',
                      fieldWidget: AppTextField(
                        suffixIcon: AppIconWidget(assetPath: AssetImages.blueTick, size: 20).pad(),
                        readOnly: true,
                        borderColor: AppColors.fieldGrey.withAlpha(60),
                        borderRadius: BorderRadius.circular(5),
                        hintText: '',
                        textController: subCategoryController,
                        onChange: (v) {},
                        onSubmit: (v) {},
                      ).pad(),
                    ),
      
                  // Item Name — ONLY in generic mode ("Others" / "Not Sure").
                  // Hidden entirely for a normal category+subcategory selection.
                  if (_isGenericMode)
                    buildTextFieldWithHeading(
                      title: 'Item Name',
      
                      fieldWidget: AppTextField(
                        borderColor: AppColors.fieldGrey.withAlpha(60),
                        borderRadius: BorderRadius.circular(5),
                        hintText: 'Enter item name',
                        textController: itemNameController,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9 ]')), // letters, numbers, spaces
                          LengthLimitingTextInputFormatter(30),                       // max 30 chars
                        ],
                        onChange: (v) {},
                        onSubmit: (v) {},
                      ).pad(),
                    ),
      
                  // Color — ALWAYS shown, ALWAYS from the dedicated getColors API,
                  // in every mode.
                  _buildColorDropdown(),
      
                  // Normal mode: subcategory-driven dynamic fields (Brand, Model, etc,
                  // with Color already filtered out).
                  // Generic mode: no dynamic fields — description instead.
                  if (_isGenericMode)
                    buildTextFieldWithHeading(
                      title: 'Item Description',
                      fieldWidget: AppTextField(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        maxLines: 4,
                        borderColor: AppColors.fieldGrey.withAlpha(60),
                        borderRadius: BorderRadius.circular(5),
                        hintText: 'Write a item description',
                        textController: descriptionController,
                        onChange: (v) {},
                        onSubmit: (v) {},
                      ).pad(),
                    )
                  else
                    ...dynamicFields.map((field) => _buildField(field)),
      
                  // Image upload — ALWAYS shown, at the end, in every mode.
                  _buildImageUploadSection(),
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: (isLoading || errorMessage != null || _isOffline)
            ? null
            : AppButton(
          radius: BorderRadius.circular(5),
          title: isSubmitting ? 'Please wait...' : 'Next',
          onTap: isSubmitting ? () {} : _onSubmit,
        ).pad(16),
      ),
    );
  }

  Widget _buildColorDropdown() {
    return buildTextFieldWithHeading(
      title: 'Color',
      isRequired: true,
      fieldWidget: AppDropdownField<String>(
        menuController: _colorMenuController,
        borderColor: AppColors.fieldGrey.withAlpha(60),
        //contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
        menuHeight: 200,
        value: selectedColor,
        hintText: isLoadingColors ? 'Loading...' : 'Select color',
        items: colorOptions.map((c) => c.colorName).toList(),
        itemLabel: (value) => value,
        selectedItemColor: AppColors.primaryColor.withAlpha(30),
        selectedItemTextColor: AppColors.primaryColor,
        onChanged: isLoadingColors ? null : (value) => setState(() => selectedColor = value),
      ).pad(),
    );
  }

  Widget _buildImageUploadSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            AppText(
              text: 'Upload Image ${selectedImages.length}/$maxImages',
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
            AppText(text: ' *', color: AppColors.red, fontSize: 16),

          ],
        ),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: selectedImages.length < maxImages ? selectedImages.length + 1 : maxImages,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 14,
            mainAxisSpacing: 14,
            childAspectRatio: 1.25,//1.50,
          ),
          itemBuilder: (context, index) {
            if (index < selectedImages.length) {
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  GestureDetector(
                    onTap: () => FullScreenImageViewer.open(
                      context,
                      file: selectedImages[index],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Image.file(
                        selectedImages[index],
                        width: double.infinity,
                        height: double.infinity,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  Positioned(
                    top: 2,
                    right: 5,
                    child: GestureDetector(
                      onTap: () => _removeImage(index),
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: const BoxDecoration(
                          color: AppColors.white,
                          shape: BoxShape.circle,
                        ),
                        child: AppIconWidget(
                          assetPath: AssetImages.delete,
                          size: AppUtils.isTab ? 20 : 10,
                          color: AppColors.red,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            }

            return GestureDetector(
              onTap: _isPickingImage ? null : _pickImage,
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.fieldGrey),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Center(
                  child: Icon(Icons.add, color: AppColors.primaryColor, size: 28),
                ),
              ),
            );
          },
        ),
      ],
    ).pad();
  }

  Widget _buildField(DynamicFieldsModel field) {
    // final errorText = _errorMessages[field.id];
    // final hasError = errorText != null;
    // hasError ? AppColors.red :
    final borderColor =AppColors.fieldGrey.withAlpha(60);

    List<TextInputFormatter>? formatters;
    TextInputType? keyboardType;

    if (field.fieldType == DynamicFieldType.text || field.fieldType == DynamicFieldType.textarea) {
      final list = <TextInputFormatter>[];
      final validation = field.fieldValidation;
      if (validation == 'numeric') {
        list.add(FilteringTextInputFormatter.digitsOnly);
        keyboardType = TextInputType.number;
      } else if (validation == 'alphabetic') {
        list.add(FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z ]')));
      } else if (validation == 'alphanumeric') {
        list.add(FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9\s\p{P}\p{S}]', unicode: true)));
      }

      if (field.fieldLength != null && field.fieldLength! > 0) {
        list.add(LengthLimitingTextInputFormatter(field.fieldLength!));
      }

      if (list.isNotEmpty) {
        formatters = list;
      }
    }

    switch (field.fieldType) {
      case DynamicFieldType.text:
        return buildTextFieldWithHeading(
          title: field.displayName,
          isRequired: field.isRequired,
         // errorText: errorText,
          fieldWidget: AppTextField(
            borderColor: borderColor,
            borderRadius: BorderRadius.circular(5),
            hintText: 'Enter ${field.displayName.toLowerCase()}',
            textController: textControllers[field.id]!,
            inputFormatters: formatters,
            keyboardType: keyboardType,
            onChange: (value) {},
            //   if (_errorMessages.containsKey(field.id)) {
            //     setState(() {
            //       _errorMessages.remove(field.id);
            //     });
            //   }
            // },
            onSubmit: (value) {},
          ).pad(),
        );

      case DynamicFieldType.textarea:
        return buildTextFieldWithHeading(
          title: field.displayName,
          isRequired: field.isRequired,
          //errorText: errorText,
          fieldWidget: AppTextField(
            maxLines: 4,
            borderColor: borderColor,
            borderRadius: BorderRadius.circular(5),
            hintText: '',
            textController: textControllers[field.id]!,
            inputFormatters: formatters,
            keyboardType: keyboardType,
            onChange: (value) {},
            //   if (_errorMessages.containsKey(field.id)) {
            //     setState(() {
            //       _errorMessages.remove(field.id);
            //     });
            //   }
            // },
            onSubmit: (value) {},
          ).pad(),
        );

      case DynamicFieldType.dropdown:
        final parentFieldId = dropdownParent[field.id];
        final isLockedByParent = parentFieldId != null && selectedDropdownValues[parentFieldId] == null;
        final options = dropdownItems[field.id] ?? [];
        final isLoadingOptions = dropdownLoading[field.id] ?? false;
        final loadError = dropdownError[field.id];

        String hint;
        if (isLockedByParent) {
          final parentField = dynamicFields.firstWhere((f) => f.id == parentFieldId);
          hint = 'Select ${parentField.displayName} first';
        } else if (isLoadingOptions) {
          hint = 'Loading...';
        } else if (loadError != null) {
          hint = loadError;
        } else {
          hint = 'Select ${field.displayName}';
        }

        final dropdownController = _dynamicMenuControllers.putIfAbsent(
          field.id,
          () => MenuController(),
        );

        return buildTextFieldWithHeading(
          title: field.displayName,
          isRequired: field.isRequired,
          //errorText: errorText,
          fieldWidget: AppDropdownField<String>(
            menuController: dropdownController,
            borderColor: borderColor,

            //contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            value: selectedDropdownValues[field.id],
            menuHeight: 250,
            hintText: hint,
            items: options.map((e) => e.value).toList(),
            itemLabel: (value) => value,
            selectedItemColor: AppColors.primaryColor.withAlpha(30),
            selectedItemTextColor: AppColors.primaryColor,
            onChanged: (isLockedByParent || isLoadingOptions) ? null : (value) => _onDropdownChanged(field, value),
          ).pad(),
        );

      case DynamicFieldType.unknown:
        return const SizedBox();
    }
  }
}

Widget buildTextFieldWithHeading({
  required String title,
  required Widget fieldWidget,
  bool isRequired = false,
  String? errorText,
}) {
  return Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          AppText(text: title, fontSize: 14, fontWeight: AppUtils.isTab ? FontWeight.w400 : FontWeight.w600),
          if (isRequired)
            AppText(text: ' *', color: AppColors.red, fontSize: 15),
        ],
      ),
      const SizedBox(height: 10),
      fieldWidget,
      if (errorText != null && errorText.isNotEmpty) ...[
        const SizedBox(height: 4),
        AppText(
          text: errorText,
          color: AppColors.red,
          fontSize: 12,
        ),
      ],
    ],
  );
}