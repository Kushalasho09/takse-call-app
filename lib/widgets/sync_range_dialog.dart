import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../services/cloud_sync_service.dart';
import '../utils/app_theme.dart';

class SyncRangeOption {
  final String title;
  final String subtitle;
  final Duration? duration;
  final IconData icon;

  const SyncRangeOption({
    required this.title,
    required this.subtitle,
    required this.duration,
    required this.icon,
  });
}

class SyncRangeDialog extends StatefulWidget {
  final VoidCallback? onSyncStarted;

  const SyncRangeDialog({
    super.key,
    this.onSyncStarted,
  });

  static Future<void> show(BuildContext context, {VoidCallback? onSyncStarted}) {
    return showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => SyncRangeDialog(onSyncStarted: onSyncStarted),
    );
  }

  @override
  State<SyncRangeDialog> createState() => _SyncRangeDialogState();
}

class _SyncRangeDialogState extends State<SyncRangeDialog> {
  static const List<SyncRangeOption> _options = [
    SyncRangeOption(
      title: 'Last 2 Days (2 Din)',
      subtitle: 'Sync recent call records from past 48 hours',
      duration: Duration(days: 2),
      icon: Icons.history_toggle_off_rounded,
    ),
    SyncRangeOption(
      title: 'Last 1 Week (Ek Week)',
      subtitle: 'Sync call records from the past 7 days',
      duration: Duration(days: 7),
      icon: Icons.date_range_rounded,
    ),
    SyncRangeOption(
      title: 'Last 1 Month (Ek Month)',
      subtitle: 'Sync call records from the past 30 days',
      duration: Duration(days: 30),
      icon: Icons.calendar_month_rounded,
    ),
    SyncRangeOption(
      title: 'Last 3 Months (3 Months)',
      subtitle: 'Sync call records from the past 90 days',
      duration: Duration(days: 90),
      icon: Icons.calendar_today_rounded,
    ),
    SyncRangeOption(
      title: 'All Records (All Time)',
      subtitle: 'Sync all available call records for official Work SIM',
      duration: null,
      icon: Icons.all_inclusive_rounded,
    ),
  ];

  int _selectedIndex = 1; // Default to Last 1 Week
  bool _isStarting = false;

  @override
  Widget build(BuildContext context) {
    final selectedOption = _options[_selectedIndex];

    return Dialog(
      backgroundColor: const Color(0xFF1B1D26),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: Color(0xFF2B2E3D), width: 1.2),
      ),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withAlpha(35),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.primary.withAlpha(80)),
                  ),
                  child: const Icon(
                    Icons.cloud_sync_rounded,
                    color: AppColors.primary,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 14),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Sync Call History',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: -0.3,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Select time range to upload to cloud',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF94A3B8),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded, color: Colors.white60, size: 20),
                  splashRadius: 18,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
            const SizedBox(height: 18),

            // Time Range Options List
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  children: List.generate(_options.length, (index) {
                    final opt = _options[index];
                    final isSelected = _selectedIndex == index;

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: InkWell(
                        onTap: () {
                          setState(() => _selectedIndex = index);
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? AppColors.primary.withAlpha(30)
                                : const Color(0xFF222532),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isSelected
                                  ? AppColors.primary
                                  : const Color(0xFF2E3244),
                              width: isSelected ? 1.5 : 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? AppColors.primary
                                      : const Color(0xFF2B2E3D),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  opt.icon,
                                  size: 18,
                                  color: isSelected ? Colors.white : const Color(0xFF94A3B8),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      opt.title,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.bold,
                                        color: isSelected ? Colors.white : const Color(0xFFE2E8F0),
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      opt.subtitle,
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: isSelected
                                            ? const Color(0xFF93C5FD)
                                            : const Color(0xFF818CF8).withAlpha(160),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                isSelected
                                    ? Icons.radio_button_checked_rounded
                                    : Icons.radio_button_off_rounded,
                                color: isSelected ? AppColors.primary : const Color(0xFF64748B),
                                size: 22,
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Note Banner
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF38BDF8).withAlpha(20),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFF38BDF8).withAlpha(50)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.shield_outlined, size: 15, color: Color(0xFF38BDF8)),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Official Work SIM calls only. Personal calls remain strictly private.',
                      style: TextStyle(fontSize: 11, color: Color(0xFF38BDF8), fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Actions
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _isStarting ? null : () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF94A3B8),
                      side: const BorderSide(color: Color(0xFF334155)),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: const Text('Cancel', style: TextStyle(fontWeight: FontWeight.w600)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: _isStarting
                        ? null
                        : () async {
                            setState(() => _isStarting = true);
                            Navigator.of(context).pop();

                            widget.onSyncStarted?.call();

                            Get.snackbar(
                              'Syncing Calls...',
                              'Syncing records for ${selectedOption.title}',
                              backgroundColor: const Color(0xFF1E202B),
                              colorText: Colors.white,
                              icon: const Icon(Icons.sync_rounded, color: AppColors.primary),
                              duration: const Duration(seconds: 3),
                            );

                            final count = await CloudSyncService.syncCallLogsToCloud(
                              rangeLimit: selectedOption.duration,
                            );

                            Get.snackbar(
                              'Call Sync Complete! 🎉',
                              '$count call records successfully updated in cloud dashboard.',
                              backgroundColor: const Color(0xFF10B981),
                              colorText: Colors.white,
                              icon: const Icon(Icons.check_circle_rounded, color: Colors.white),
                              duration: const Duration(seconds: 4),
                            );
                          },
                    icon: const Icon(Icons.cloud_upload_rounded, size: 18),
                    label: Text(
                      _isStarting ? 'Syncing...' : 'Sync ${selectedOption.title}',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                      overflow: TextOverflow.ellipsis,
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2563EB),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
