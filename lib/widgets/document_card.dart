import 'package:flutter/material.dart';

import '../models/reference_document.dart';
import '../services/formatters.dart';
import '../theme/app_colors.dart';
import '../theme/app_dimens.dart';
import '../theme/app_text_styles.dart';
import '../theme/motion.dart';
import 'app_pill.dart';
import 'pressable.dart';
import 'type_pill.dart';

/// Kartu dokumen di tab Dokumen.
///
/// Dua bobot, bukan satu: dokumen OPEN yang masih perlu dikerjakan tampil
/// penuh dengan garis aksen kiri berwarna sesuai jenisnya (mint untuk
/// Receiving, peach untuk Intransit). Dokumen SUBMITTED tampil redup tanpa
/// garis dan tanpa panah, karena memang tidak bisa dibuka lagi.
///
/// Dua aksi hapus sengaja terlihat di kartu:
/// * "Hapus draf" (DELETE permanen) hanya untuk dokumen yang punya draf.
/// * "Pulihkan" untuk dokumen yang diarsipkan (soft delete).
class DocumentCard extends StatelessWidget {
  final ReferenceDocument document;
  final bool hasDraft;
  final VoidCallback? onTap;
  final VoidCallback? onDeleteDraft;
  final VoidCallback? onRestore;

  const DocumentCard({
    super.key,
    required this.document,
    required this.hasDraft,
    required this.onTap,
    this.onDeleteDraft,
    this.onRestore,
  });

  @override
  Widget build(BuildContext context) {
    final d = document;
    final archived = d.isArchived;
    final open = d.isOpen && !archived;
    final accent = TypePill.foreground(d.type);
    final showDraftActions = open && hasDraft && onDeleteDraft != null;

    return Pressable(
      onTap: onTap,
      child: Card(
        clipBehavior: Clip.antiAlias,
        color: open ? AppColors.surface : AppColors.surfaceMuted,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: open
              ? const BorderSide(color: AppColors.border)
              : BorderSide.none,
        ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (open) Container(width: AppSize.accentBar, color: accent),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.lg,
                    vertical: AppSpace.pad,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              d.number,
                              style: AppTextStyles.title.copyWith(
                                color: open
                                    ? AppColors.textPrimary
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ),
                          if (open)
                            const Icon(
                              Icons.chevron_right_rounded,
                              size: AppSize.iconInline,
                              color: AppColors.textSecondary,
                            )
                          else
                            Text(
                              archived ? 'Diarsipkan' : 'Selesai',
                              style: AppTextStyles.code,
                            ),
                        ],
                      ),
                      const SizedBox(height: AppSpace.xs),
                      Text(d.counterparty,
                          style: AppTextStyles.bodySecondary),
                      const SizedBox(height: AppSpace.xs),
                      Text(
                        '${d.type.code}  ·  ${Fmt.date(d.documentDate)}  ·  '
                        '${d.itemCount} item',
                        style: AppTextStyles.code.copyWith(color: accent),
                      ),
                      if (d.hasPartialProgress) ...[
                        const SizedBox(height: AppSpace.gap),
                        Text(
                          '${d.fulfilledItemCount} dari ${d.itemCount} '
                          'item terpenuhi',
                          style: AppTextStyles.label,
                        ),
                        const SizedBox(height: AppSpace.tight),
                        _ProgressBar(
                          value: d.itemCount == 0
                              ? 0
                              : d.fulfilledItemCount / d.itemCount,
                          color: accent,
                        ),
                      ],
                      if (archived && onRestore != null) ...[
                        const SizedBox(height: AppSpace.xs),
                        _CardAction(
                          label: 'Pulihkan',
                          icon: Icons.unarchive_outlined,
                          color: AppColors.navy,
                          onPressed: onRestore,
                        ),
                      ] else if (showDraftActions) ...[
                        const SizedBox(height: AppSpace.xs),
                        Row(
                          children: [
                            Expanded(
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: AppPill(
                                  label: 'Ada draf',
                                  background: AppColors.partialBg,
                                  foreground: AppColors.partialFg,
                                ),
                              ),
                            ),
                            _CardAction(
                              label: 'Hapus draf',
                              icon: Icons.delete_outline_rounded,
                              color: AppColors.error,
                              onPressed: onDeleteDraft,
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Aksi teks di dalam kartu. Tingginya tetap 40 dp supaya tetap nyaman
/// disentuh tanpa membuat kartu terlalu tinggi.
class _CardAction extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback? onPressed;

  const _CardAction({
    required this.label,
    required this.icon,
    required this.color,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: AppSize.iconSm, color: color),
      label: Text(label),
      style: TextButton.styleFrom(
        foregroundColor: color,
        // Target sentuh 48 dp (CONTEXT 9) walaupun tombolnya tampil ringkas.
        minimumSize: const Size(0, AppSize.minTouch),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
        visualDensity: VisualDensity.compact,
      ),
    );
  }
}

/// Progress Partial yang tumbuh saat pertama tampil, bukan langsung penuh.
class _ProgressBar extends StatelessWidget {
  final double value;
  final Color color;

  const _ProgressBar({required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.pill),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value.clamp(0, 1)),
        duration: AppMotion.of(context, AppMotion.gentle),
        curve: AppMotion.curveOf(context, AppMotion.enter),
        builder: (context, v, _) => LinearProgressIndicator(
          value: v,
          minHeight: AppSize.progressTrack,
          backgroundColor: AppColors.pendingBg,
          color: color,
        ),
      ),
    );
  }
}
