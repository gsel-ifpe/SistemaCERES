import 'package:teagfafdf/models/my_files.dart';
import 'package:flutter/material.dart';
import 'package:teagfafdf/theme/app_theme.dart';
import 'package:teagfafdf/widgets/ui.dart';

class FileInfoCard extends StatelessWidget {
  const FileInfoCard({Key? key, required this.info}) : super(key: key);

  final EstatusInfo info;

  @override
  Widget build(BuildContext context) {
    final online = info.online;
    final accent = online ? AppColors.verdeAgua : AppColors.verdeClaro;

    return HoverCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              gradient: online ? AppColors.gradAgua : null,
              color: online ? null : AppColors.verdeClaro.withOpacity(0.18),
              borderRadius: BorderRadius.circular(AppRadii.md),
            ),
            child: Icon(
              online ? Icons.water_drop : Icons.water_drop_outlined,
              color: online ? Colors.white : AppColors.verdeClaro,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  info.title ?? 'Módulo',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.marrom,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  info.location?.isNotEmpty == true
                      ? info.location!
                      : (info.info ?? ''),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 12, color: AppColors.textoFraco),
                ),
                const SizedBox(height: 8),
                StatusPill(
                  label: online ? 'Online' : 'Offline',
                  color: online ? AppColors.sucesso : AppColors.textoFraco,
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right, color: accent),
        ],
      ),
    );
  }
}
