import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

/// Callback types for input actions
typedef OnTakePhoto = Future<void> Function();
typedef OnImportPhoto = Future<void> Function();
typedef OnBatchPickImages = Future<void> Function();

/// Reusable widget presenting Take Photo, Import Photo, Batch Processing buttons
/// Displays horizontally with icons and labels
/// Disabled when [isLoading] is true
class InputActionButtons extends StatelessWidget {
  final OnTakePhoto onTakePhoto;
  final OnImportPhoto onImportPhoto;
  final OnBatchPickImages onBatchPickImages;
  final bool isLoading;

  const InputActionButtons({
    Key? key,
    required this.onTakePhoto,
    required this.onImportPhoto,
    required this.onBatchPickImages,
    this.isLoading = false,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    const buttonPadding = EdgeInsets.symmetric(vertical: 14);
    const borderRadius = BorderRadius.all(Radius.circular(12));

    return Padding(
      padding: EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: ElevatedButton.icon(
              icon: Icon(Icons.camera_alt),
              label: Text('Take Photo'),
              style: ElevatedButton.styleFrom(
                padding: buttonPadding,
                shape: RoundedRectangleBorder(borderRadius: borderRadius),
              ),
              onPressed: isLoading ? null : onTakePhoto,
            ),
          ),
          SizedBox(width: 12),
          Expanded(
            child: ElevatedButton.icon(
              icon: Icon(Icons.photo),
              label: Text('Import Photo'),
              style: ElevatedButton.styleFrom(
                padding: buttonPadding,
                shape: RoundedRectangleBorder(borderRadius: borderRadius),
              ),
              onPressed: isLoading ? null : onImportPhoto,
            ),
          ),
          SizedBox(width: 12),
          Expanded(
            child: ElevatedButton.icon(
              icon: Icon(Icons.photo_library),
              label: Text('Batch Processing'),
              style: ElevatedButton.styleFrom(
                padding: buttonPadding,
                shape: RoundedRectangleBorder(borderRadius: borderRadius),
              ),
              onPressed: isLoading ? null : onBatchPickImages,
            ),
          ),
        ],
      ),
    );
  }
}
