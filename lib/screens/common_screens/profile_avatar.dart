import 'dart:convert';

import 'package:cached_network_image/cached_network_image.dart';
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

  Widget _buildImage(String img, int version) {
    if (img.isEmpty) return _fallback();

    if (img.startsWith('http')) {
      final sep = img.contains('?') ? '&' : '?';
      return CachedNetworkImage(
        key: ValueKey(version),
        imageUrl: '$img${sep}v=$version',
        cacheKey: img,
        height: size,
        width: size,
        fit: BoxFit.cover,
        fadeInDuration: Duration.zero,
        placeholder: (_, __) => _fallback(),
        errorWidget: (_, url, error) {
          debugPrint('Profile image error: $error | $url');
          return _fallback();
        },
      );
    }

    try {
      final b64 = img.contains(',') ? img.split(',').last : img;
      return Image.memory(
        base64Decode(b64),
        height: size,
        width: size,
        fit: BoxFit.cover,
        gaplessPlayback: true,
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
        final service = ProfileService.instance;
        return ClipOval(
          child: SizedBox(
            height: size,
            width: size,
            child: _buildImage(
              service.profile?.image ?? '',
              service.imageVersion,
            ),
          ),
        );
      },
    );
  }
}