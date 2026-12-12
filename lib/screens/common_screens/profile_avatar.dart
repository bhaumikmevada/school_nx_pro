import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:school_nx_pro/screens/common_screens/profile_service.dart';
import 'package:school_nx_pro/theme/app_assets.dart';

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({super.key, this.size = 70});

  final double size;

  Widget _fallback() => Image.asset(
        AppImages.example,
        height: size,
        width: size,
        fit: BoxFit.cover,
      );

  Widget _buildImage(String img) {
    if (img.isEmpty) return _fallback();

    if (img.startsWith('http')) {
      return Image.network(
        img,
        height: size,
        width: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _fallback(),
        loadingBuilder: (c, child, progress) =>
            progress == null ? child : _fallback(),
      );
    }

    try {
      final b64 = img.contains(',') ? img.split(',').last : img;
      return Image.memory(
        base64Decode(b64),
        height: size,
        width: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _fallback(),
      );
    } catch (_) {
      return _fallback();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ProfileService.instance,
      builder: (context, _) {
        final img = ProfileService.instance.profile?.image ?? '';
        return ClipRRect(
          borderRadius: BorderRadius.circular(100),
          child: SizedBox(
            height: size,
            width: size,
            child: _buildImage(img),
          ),
        );
      },
    );
  }
}
