import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/call_log_service.dart';
import '../services/mobile_lead_service.dart';
import '../services/prefs_service.dart';

class PostCallLeadStatusDialog extends StatefulWidget {
  final String phoneNumber;
  final String contactName;
  final String callType; // incoming, outgoing, missed
  final int durationSeconds;
  final int ringingSeconds;
  final VoidCallback? onSaved;
  final String? leadId;

  const PostCallLeadStatusDialog({
    super.key,
    required this.phoneNumber,
    this.contactName = '',
    this.callType = 'outgoing',
    this.durationSeconds = 0,
    this.ringingSeconds = 2,
    this.onSaved,
    this.leadId,
  });

  /// Static helper to show dialog anywhere in the app
  static Future<void> show({
    required String phoneNumber,
    String contactName = '',
    String callType = 'outgoing',
    int durationSeconds = 0,
    int ringingSeconds = 2,
    VoidCallback? onSaved,
    String? leadId,
  }) async {
    if (Get.isDialogOpen == true) return;

    await Get.dialog(
      Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        child: PostCallLeadStatusDialog(
          phoneNumber: phoneNumber,
          contactName: contactName,
          callType: callType,
          durationSeconds: durationSeconds,
          ringingSeconds: ringingSeconds,
          onSaved: onSaved,
          leadId: leadId,
        ),
      ),
      barrierDismissible: true,
    );
  }

  @override
  State<PostCallLeadStatusDialog> createState() => _PostCallLeadStatusDialogState();
}

class _PostCallLeadStatusDialogState extends State<PostCallLeadStatusDialog> {
  final TextEditingController _notesController = TextEditingController();
  bool _isLoading = false;

  // Complete list of Lead Statuses supported across Takse Call platform
  final List<Map<String, dynamic>> _callyzerStatuses = [
    {
      'title': 'Positive',
      'color': const Color(0xFF10B981),
      'requiresReminder': false,
      'icon': Icons.check_circle_rounded,
    },
    {
      'title': 'Call Back',
      'color': const Color(0xFFF59E0B),
      'requiresReminder': true,
      'icon': Icons.alarm_rounded,
    },
    {
      'title': 'Follow Up',
      'color': const Color(0xFF6366F1),
      'requiresReminder': true,
      'icon': Icons.replay_rounded,
    },
    {
      'title': 'Contacted',
      'color': const Color(0xFF3B82F6),
      'requiresReminder': false,
      'icon': Icons.contact_phone_rounded,
    },
    {
      'title': 'Negative',
      'color': const Color(0xFFEF4444),
      'requiresReminder': false,
      'icon': Icons.cancel_rounded,
    },
    {
      'title': 'Not Pickup Call',
      'color': const Color(0xFF64748B),
      'requiresReminder': false,
      'icon': Icons.phone_missed_rounded,
    },
    {
      'title': 'New Inflow',
      'color': const Color(0xFF0EA5E9),
      'requiresReminder': false,
      'icon': Icons.fiber_new_rounded,
    },
    {
      'title': 'Demo Scheduled',
      'color': const Color(0xFF14B8A6),
      'requiresReminder': true,
      'icon': Icons.calendar_month_rounded,
    },
    {
      'title': 'Quotation Sent',
      'color': const Color(0xFF8B5CF6),
      'requiresReminder': false,
      'icon': Icons.receipt_long_rounded,
    },
    {
      'title': 'Closed - Won',
      'color': const Color(0xFF059669),
      'requiresReminder': false,
      'icon': Icons.military_tech_rounded,
    },
    {
      'title': 'Closed - Lost',
      'color': const Color(0xFFE11D48),
      'requiresReminder': false,
      'icon': Icons.thumb_down_rounded,
    },
    {
      'title': 'Not Interested',
      'color': const Color(0xFF6B7280),
      'requiresReminder': false,
      'icon': Icons.block_rounded,
    },
  ];

  // Lead Tags
  final List<String> _availableTags = [
    'Hot Lead',
    'High Budget',
    'Instagram',
    'Urgent',
    'Google Sheet',
    'Enterprise Bundle',
    'New',
  ];
  final Set<String> _selectedTags = {};

  List<MobileLeadStatusModel> _dynamicStatuses = [];
  List<MobileLeadTagModel> _dynamicTags = [];
  StreamSubscription? _statusSub;
  StreamSubscription? _tagSub;

  late String _selectedStatus;
  DateTime? _reminderDate;
  late String _currentTelecallerPhone;
  String _displayName = '';

  Color _parseHex(String hex, [Color fallback = const Color(0xFF3B82F6)]) {
    try {
      final buffer = StringBuffer();
      if (hex.length == 6 || hex.length == 7) buffer.write('ff');
      buffer.write(hex.replaceFirst('#', ''));
      return Color(int.parse(buffer.toString(), radix: 16));
    } catch (_) {
      return fallback;
    }
  }

  @override
  void initState() {
    super.initState();
    _selectedStatus = 'Positive';
    String telecaller = '+919664579043';
    try {
      if (PrefsService.userPhone.isNotEmpty) {
        telecaller = PrefsService.userPhone;
      }
    } catch (_) {}
    _currentTelecallerPhone = telecaller;

    // Resolve initial display name (avoid showing raw phone number as name)
    final rawName = widget.contactName.trim();
    final cleanPhone = widget.phoneNumber.replaceAll(RegExp(r'[^0-9]'), '');
    final cleanRaw = rawName.replaceAll(RegExp(r'[^0-9]'), '');
    final isRawPhone = rawName.isEmpty ||
        cleanRaw == cleanPhone ||
        rawName == widget.phoneNumber.trim() ||
        rawName.toUpperCase() == 'ASODIA KUSHAL';

    if (!isRawPhone) {
      _displayName = rawName;
    } else {
      final cachedName = CallLogService.resolveContactName(widget.phoneNumber);
      final cleanCached = cachedName.replaceAll(RegExp(r'[^0-9]'), '');
      if (cachedName.isNotEmpty && cleanCached != cleanPhone && cachedName != widget.phoneNumber) {
        _displayName = cachedName;
      }
    }

    _initDynamicCollections();
    _loadExistingLeadInfo();
  }

  void _initDynamicCollections() {
    try {
      _statusSub = MobileLeadService.streamLeadStatuses().listen((statuses) {
        if (mounted && statuses.isNotEmpty) {
          setState(() {
            _dynamicStatuses = statuses;
          });
        }
      });
      _tagSub = MobileLeadService.streamLeadTags().listen((tags) {
        if (mounted && tags.isNotEmpty) {
          setState(() {
            _dynamicTags = tags;
            for (final t in tags) {
              if (!_availableTags.contains(t.name)) {
                _availableTags.add(t.name);
              }
            }
          });
        }
      });
    } catch (e) {
      debugPrint('Error loading dynamic statuses/tags in dialog: $e');
    }
  }

  Future<void> _loadExistingLeadInfo() async {
    final existing = await MobileLeadService.getLeadByPhone(widget.phoneNumber, explicitLeadId: widget.leadId);
    if (existing != null && mounted) {
      setState(() {
        final cleanLeadPhone = widget.phoneNumber.replaceAll(RegExp(r'[^0-9]'), '');
        final cleanExistingName = existing.name.replaceAll(RegExp(r'[^0-9]'), '');
        if (existing.name.trim().isNotEmpty && cleanExistingName != cleanLeadPhone && existing.name.trim() != widget.phoneNumber.trim()) {
          _displayName = existing.name.trim();
        }
        if (existing.status.isNotEmpty) {
          _selectedStatus = existing.status;
        }
        _notesController.text = existing.notes;
        _reminderDate = existing.reminderDate;
        _selectedTags.clear();
        _selectedTags.addAll(existing.tags);
        for (final t in existing.tags) {
          if (!_availableTags.contains(t)) {
            _availableTags.add(t);
          }
        }
      });
    }
  }

  @override
  void dispose() {
    _statusSub?.cancel();
    _tagSub?.cancel();
    _notesController.dispose();
    super.dispose();
  }

  String _formatCallDuration() {
    final h = widget.durationSeconds ~/ 3600;
    final m = (widget.durationSeconds % 3600) ~/ 60;
    final s = widget.durationSeconds % 60;
    final timeStr = DateFormat('hh:mm a').format(DateTime.now());
    return '${h}h ${m}m ${s}s (Rang ${widget.ringingSeconds}s) | $timeStr';
  }

  Future<void> _saveAndProcess(String actionType) async {
    setState(() => _isLoading = true);

    // If a reminder-required status is selected and reminder is missing, pick default tomorrow 11 AM
    final isReminderStatus = _callyzerStatuses.any((s) => s['title'] == _selectedStatus && s['requiresReminder'] == true);
    DateTime? effectiveReminder = _reminderDate;
    if (isReminderStatus && effectiveReminder == null) {
      effectiveReminder = DateTime.now().add(const Duration(days: 1)).copyWith(hour: 11, minute: 0);
    }

    final effectiveName = _displayName.isNotEmpty
        ? _displayName
        : (widget.contactName.isNotEmpty && widget.contactName.trim() != widget.phoneNumber.trim()
            ? widget.contactName
            : widget.phoneNumber);

    final success = await MobileLeadService.saveOrUpdateLeadStatus(
      phoneNumber: widget.phoneNumber,
      contactName: effectiveName,
      status: _selectedStatus,
      explicitLeadId: widget.leadId,
      tags: _selectedTags.toList(),
      notes: _notesController.text.trim(),
      reminderDate: effectiveReminder,
      callType: widget.callType,
      callDuration: widget.durationSeconds,
    );

    if (mounted) {
      setState(() => _isLoading = false);

      if (success) {
        widget.onSaved?.call();

        if (actionType == 'connect') {
          // Open WhatsApp with pre-filled message
          var clean = widget.phoneNumber.replaceAll(RegExp(r'[^0-9]'), '');
          if (clean.length == 10) clean = '91$clean';
          final waUri = Uri.parse('https://wa.me/$clean?text=Hi%20there,%20following%20up%20on%20our%20call.');
          launchUrl(waUri, mode: LaunchMode.externalApplication);
        } else if (actionType == 'add_lead') {
          Get.snackbar(
            'Lead Added to Pipeline',
            '${widget.contactName.isNotEmpty ? widget.contactName : widget.phoneNumber} added with status "$_selectedStatus"',
            snackPosition: SnackPosition.TOP,
            backgroundColor: const Color(0xFF10B981),
            colorText: Colors.white,
            icon: const Icon(Icons.cloud_done_rounded, color: Colors.white),
            duration: const Duration(seconds: 3),
          );
        }

        if (Navigator.canPop(context)) {
          Navigator.pop(context);
        }
      } else {
        Get.snackbar(
          'Saved Locally',
          'Call details saved. Will sync to web CRM when online.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: const Color(0xFFF59E0B),
          colorText: Colors.white,
        );
        Navigator.pop(context);
      }
    }
  }

  void _pickReminderDate() async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _reminderDate ?? DateTime.now().add(const Duration(days: 1)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (context, child) => Theme(data: ThemeData.dark(), child: child!),
    );
    if (pickedDate != null && mounted) {
      if (!context.mounted) return;
      final pickedTime = await showTimePicker(
        context: context,
        initialTime: const TimeOfDay(hour: 11, minute: 0),
        builder: (context, child) => Theme(data: ThemeData.dark(), child: child!),
      );
      if (pickedTime != null) {
        setState(() {
          _reminderDate = DateTime(
            pickedDate.year,
            pickedDate.month,
            pickedDate.day,
            pickedTime.hour,
            pickedTime.minute,
          );
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(maxWidth: 420, maxHeight: MediaQuery.of(context).size.height * 0.9),
      decoration: BoxDecoration(
        color: const Color(0xFF0F1117), // Deep black background matching Image 1
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF232733), width: 1.2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x99000000),
            blurRadius: 32,
            offset: Offset(0, 14),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header: "Last Call Details" and Close Button (matching Image 1)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 16, 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Last Call Details',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: -0.2,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, color: Colors.white, size: 22),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: () => Navigator.pop(context),
                      tooltip: 'Close',
                    ),
                  ],
                ),
              ),

              // Subline: Telecaller number + copy icon (matching Image 1)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Text(
                      _currentTelecallerPhone,
                      style: const TextStyle(fontSize: 13, color: Color(0xFF94A3B8), fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: _currentTelecallerPhone));
                        Get.snackbar('Copied', 'Phone number copied to clipboard', snackPosition: SnackPosition.BOTTOM, duration: const Duration(seconds: 1));
                      },
                      child: const Icon(Icons.copy_rounded, size: 14, color: Color(0xFF94A3B8)),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Call Info Card (Orange Circle Icon + Caller Name & Details matching Image 1)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    // Orange Circle Call Icon (matching Image 1)
                    Container(
                      width: 50,
                      height: 50,
                      decoration: const BoxDecoration(
                        color: Color(0xFFF59E0B),
                        shape: BoxShape.circle,
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.phone_forwarded_rounded,
                          color: Colors.white,
                          size: 26,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _displayName.isNotEmpty ? _displayName.toUpperCase() : widget.phoneNumber,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              letterSpacing: 0.2,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (_displayName.isNotEmpty && _displayName.toUpperCase() != widget.phoneNumber.toUpperCase()) ...[
                            const SizedBox(height: 3),
                            Text(
                              widget.phoneNumber,
                              style: const TextStyle(fontSize: 13.5, color: Color(0xFFCBD5E1), fontWeight: FontWeight.w500),
                            ),
                          ],
                          const SizedBox(height: 3),
                          Text(
                            _formatCallDuration(),
                            style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B), fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),

              // Lead Status Section (matching Image 2)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.flag_rounded, size: 15, color: Color(0xFFF59E0B)),
                        SizedBox(width: 6),
                        Text(
                          'Lead Status',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFE2E8F0),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    // Dynamic Status Chips from Web CRM & Local Presets
                    Builder(
                      builder: (context) {
                        final effectiveStatuses = _dynamicStatuses.isNotEmpty
                            ? _dynamicStatuses.map((st) => {
                                'title': st.title,
                                'color': _parseHex(st.colorHex, const Color(0xFF3B82F6)),
                                'requiresReminder': st.requiresReminder,
                              }).toList()
                            : _callyzerStatuses;

                        return Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: effectiveStatuses.map((st) {
                            final title = st['title'] as String;
                            final color = st['color'] as Color;
                            final isSelected = _selectedStatus.toLowerCase() == title.toLowerCase();

                            return InkWell(
                              onTap: () {
                                setState(() {
                                  _selectedStatus = title;
                                  if (st['requiresReminder'] == true && _reminderDate == null) {
                                    _reminderDate = DateTime.now().add(const Duration(days: 1)).copyWith(hour: 11, minute: 0);
                                  }
                                });
                              },
                              borderRadius: BorderRadius.circular(8),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                decoration: BoxDecoration(
                                  color: isSelected ? color.withValues(alpha: 0.22) : const Color(0xFF181B24),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: isSelected ? color : const Color(0xFF2C3242),
                                    width: isSelected ? 1.6 : 1,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                                    ),
                                    const SizedBox(width: 7),
                                    Text(
                                      title,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                                        color: isSelected ? Colors.white : const Color(0xFF94A3B8),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        );
                      },
                    ),

                    // If status requires reminder (e.g. Call Back, Follow Up, Demo Scheduled)
                    Builder(
                      builder: (context) {
                        final st = _dynamicStatuses.firstWhereOrNull((s) => s.title.toLowerCase() == _selectedStatus.toLowerCase());
                        final requiresReminder = (st != null && st.requiresReminder) ||
                            _selectedStatus == 'Call Back' ||
                            _selectedStatus == 'Follow Up' ||
                            _selectedStatus == 'Demo Scheduled';

                        if (!requiresReminder) return const SizedBox.shrink();

                        return Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: InkWell(
                            onTap: _pickReminderDate,
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEF3C7).withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.4)),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.alarm_on_rounded, size: 16, color: Color(0xFFF59E0B)),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _reminderDate != null
                                          ? 'Reminder: ${DateFormat('EEE, d MMM • hh:mm a').format(_reminderDate!)}'
                                          : 'Tap to set reminder date & time',
                                      style: const TextStyle(fontSize: 12, color: Color(0xFFFDE68A), fontWeight: FontWeight.w600),
                                    ),
                                  ),
                                  const Icon(Icons.edit_calendar_rounded, size: 14, color: Color(0xFFF59E0B)),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Lead Tags Section (Multi-choice Dynamic from Web CRM)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.local_offer_outlined, size: 15, color: Color(0xFF10B981)),
                        SizedBox(width: 6),
                        Text(
                          'Lead Tags',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFE2E8F0),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    // Multi-choice Tag Chips (Dynamic from Web CRM)
                    Builder(
                      builder: (context) {
                        final effectiveTags = _dynamicTags.isNotEmpty
                            ? _dynamicTags.map((t) => t.name).toList()
                            : _availableTags;

                        return Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: effectiveTags.map((tag) {
                            final isSelected = _selectedTags.contains(tag);
                            final tagModel = _dynamicTags.firstWhereOrNull((t) => t.name.toLowerCase() == tag.toLowerCase());
                            final tagColor = tagModel != null ? _parseHex(tagModel.colorHex, const Color(0xFF10B981)) : const Color(0xFF10B981);

                            return InkWell(
                              onTap: () {
                                setState(() {
                                  if (isSelected) {
                                    _selectedTags.remove(tag);
                                  } else {
                                    _selectedTags.add(tag);
                                  }
                                });
                              },
                              borderRadius: BorderRadius.circular(8),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                                decoration: BoxDecoration(
                                  color: isSelected ? tagColor.withValues(alpha: 0.2) : const Color(0xFF181B24),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: isSelected ? tagColor : const Color(0xFF2C3242),
                                    width: isSelected ? 1.5 : 1,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (isSelected) ...[
                                      Icon(Icons.check_rounded, size: 13, color: tagColor),
                                      const SizedBox(width: 5),
                                    ],
                                    Text(
                                      tag,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                        color: isSelected ? Colors.white : const Color(0xFF94A3B8),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        );
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Note Input Section (matching Image 1)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.description_outlined, size: 16, color: Color(0xFF38BDF8)),
                        SizedBox(width: 6),
                        Text(
                          'Add Note',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E222D), // Dark text box background matching Image 1
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFF2C3242)),
                      ),
                      child: Stack(
                        children: [
                          TextField(
                            controller: _notesController,
                            maxLines: 4,
                            style: const TextStyle(fontSize: 13, color: Colors.white),
                            decoration: const InputDecoration(
                              hintText: "Type your call summary or use '/' to add\ncall note template(s) quickly.",
                              hintStyle: TextStyle(fontSize: 12.5, color: Color(0xFF64748B), height: 1.4),
                              contentPadding: EdgeInsets.fromLTRB(14, 14, 46, 14),
                              border: InputBorder.none,
                            ),
                          ),
                          // Microphone Button in bottom right of input box (matching Image 1)
                          Positioned(
                            right: 8,
                            bottom: 8,
                            child: Container(
                              width: 32,
                              height: 32,
                              decoration: const BoxDecoration(
                                color: Color(0xFF0F1117),
                                shape: BoxShape.circle,
                              ),
                              child: IconButton(
                                icon: const Icon(Icons.mic_none_rounded, color: Color(0xFF38BDF8), size: 18),
                                padding: EdgeInsets.zero,
                                onPressed: () {
                                  Get.snackbar('Voice Note', 'Listening for speech input...', snackPosition: SnackPosition.BOTTOM, duration: const Duration(seconds: 1));
                                },
                                tooltip: 'Voice Note',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 22),

              // Bottom 3 Blue Buttons (matching Image 1)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                child: Row(
                  children: [
                    // Button 1: Save & Exit
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _isLoading ? null : () => _saveAndProcess('exit'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2563EB),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: const Text('Save & Exit', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                      ),
                    ),
                    const SizedBox(width: 8),

                    // Button 2: Save & Connect
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _isLoading ? null : () => _saveAndProcess('connect'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2563EB),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: const Text('Save & Connect', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                      ),
                    ),
                    const SizedBox(width: 8),

                    // Button 3: Save & Add Lead
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _isLoading ? null : () => _saveAndProcess('add_lead'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2563EB),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: const Text('Save & Add Lead', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
