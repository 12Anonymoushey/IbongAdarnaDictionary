import 'package:flutter/material.dart';

import '../app/themes/app_colors.dart';
import '../features/kabanata/kabanata_data.dart';
import 'local_or_asset_image.dart';

class KabanataCardContent extends StatelessWidget {
  const KabanataCardContent({super.key, required this.kabanata});

  final Kabanata kabanata;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(
          aspectRatio: 1,
          child: LocalOrAssetImage(
            path: kabanata.imagePath,
            fit: BoxFit.cover,
            alignment: kabanata.number % 3 == 1
                ? Alignment.topCenter
                : Alignment.center,
            cacheWidth:
                (MediaQuery.sizeOf(context).width *
                        MediaQuery.devicePixelRatioOf(context) /
                        2)
                    .round(),
            errorBuilder: (_) => const ColoredBox(
              color: Color(0xFFE5E7EB),
              child: Icon(Icons.menu_book_outlined, size: 48),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 5, 12, 5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'KABANATA ${kabanata.number}',
                style: const TextStyle(
                  color: Color(0xFF95622C),
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.7,
                ),
              ),
              const SizedBox(height: 2),
              SizedBox(
                height: 40,
                child: Align(
                  alignment: Alignment.topLeft,
                  child: Text(
                    kabanata.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.sapphire,
                      fontSize: 15,
                      height: 1.15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
