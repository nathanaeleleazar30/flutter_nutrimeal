import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../core/constants/app_colors.dart';
import '../data/models/checkout_slot.dart';

class DeliverySlotSelector extends StatelessWidget {
  final CheckoutSlotsResponse slotsResponse;
  final String selectedBatch;
  final bool isLoading;
  final VoidCallback? onRefresh;
  final ValueChanged<CheckoutSlot>? onSelectSlot;
  final ValueChanged<CheckoutSlot>? onTapClosedSlot;

  const DeliverySlotSelector({
    super.key,
    required this.slotsResponse,
    required this.selectedBatch,
    this.isLoading = false,
    this.onRefresh,
    this.onSelectSlot,
    this.onTapClosedSlot,
  });

  @override
  Widget build(BuildContext context) {
    final slots = slotsResponse.slots;
    final hasAnyOpen = slotsResponse.hasOpenSlot;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: hasAnyOpen ? const Color(0xFFE2E8F0) : const Color(0xFFFECACA),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: const Color(0xFFDCFCE7),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.schedule_rounded,
                  color: Color(0xFF16A34A),
                  size: 16,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Sesi Pengiriman',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textDark,
                      ),
                    ),
                    if (slotsResponse.currentTimeWib != null &&
                        slotsResponse.currentTimeWib!.isNotEmpty)
                      Text(
                        'Waktu server/WIB: ${slotsResponse.currentTimeWib}',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          color: const Color(0xFF64748B),
                        ),
                      ),
                  ],
                ),
              ),
              if (onRefresh != null)
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: isLoading ? null : onRefresh,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 4,
                    ),
                    child: isLoading
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Color(0xFF16A34A),
                            ),
                          )
                        : Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.refresh_rounded,
                                size: 15,
                                color: Color(0xFF16A34A),
                              ),
                              const SizedBox(width: 3),
                              Text(
                                'Cek Slot',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF16A34A),
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          ...List.generate(slots.length, (index) {
            final slot = slots[index];
            final isSelected =
                slot.isOpen &&
                CheckoutSlot.normalizeBatch(selectedBatch) == slot.batch;
            return Padding(
              padding: EdgeInsets.only(bottom: index == slots.length - 1 ? 0 : 10),
              child: _buildSlotTile(slot, isSelected),
            );
          }),
          if (!hasAnyOpen) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFECACA)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.lock_clock_rounded,
                    size: 18,
                    color: Color(0xFFDC2626),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      slotsResponse.message ??
                          'Semua sesi checkout sedang tutup. Makan Siang buka 00:00–11:00 WIB & Makan Malam buka 13:00–17:00 WIB.',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF991B1B),
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSlotTile(CheckoutSlot slot, bool isSelected) {
    final isOpen = slot.isOpen;
    final borderColor = !isOpen
        ? const Color(0xFFE2E8F0)
        : isSelected
        ? const Color(0xFF16A34A)
        : const Color(0xFFE2E8F0);
    final bgColor = !isOpen
        ? const Color(0xFFF8FAFC)
        : isSelected
        ? const Color(0xFFF0FDF4)
        : Colors.white;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: isOpen
            ? () => onSelectSlot?.call(slot)
            : () => onTapClosedSlot?.call(slot),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderColor, width: isSelected ? 1.5 : 1),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: !isOpen
                      ? const Color(0xFFE2E8F0)
                      : isSelected
                      ? const Color(0xFF16A34A)
                      : const Color(0xFFDCFCE7),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  slot.isDinner
                      ? Icons.nightlight_round
                      : Icons.wb_sunny_rounded,
                  size: 18,
                  color: !isOpen
                      ? const Color(0xFF94A3B8)
                      : isSelected
                      ? Colors.white
                      : const Color(0xFF16A34A),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            '${slot.title} (${slot.batch})',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: isOpen
                                  ? AppColors.textDark
                                  : const Color(0xFF94A3B8),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: isOpen
                                ? const Color(0xFFDCFCE7)
                                : const Color(0xFFFEE2E2),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            isOpen ? 'Buka' : 'Tutup',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: isOpen
                                  ? const Color(0xFF15803D)
                                  : const Color(0xFFDC2626),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Batas checkout: ${slot.cutoffWindow} • Antar: ${slot.deliverySchedule}',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: isOpen
                            ? const Color(0xFF475569)
                            : const Color(0xFF94A3B8),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                !isOpen
                    ? Icons.block_rounded
                    : isSelected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                size: 20,
                color: !isOpen
                    ? const Color(0xFFCBD5E1)
                    : isSelected
                    ? const Color(0xFF16A34A)
                    : const Color(0xFF94A3B8),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
