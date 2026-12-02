import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../services/mobile_lead_service.dart';
import '../../services/post_call_monitor_service.dart';
import '../../utils/app_theme.dart';
import '../../widgets/post_call_lead_status_dialog.dart';

class MyLeadsView extends StatefulWidget {
  const MyLeadsView({super.key});

  @override
  State<MyLeadsView> createState() => _MyLeadsViewState();
}

class _MyLeadsViewState extends State<MyLeadsView> {
  String _activeTab = 'new'; // 'due', 'scheduled', 'new', 'called'

  // Multi-choice filters
  final Set<String> _selectedStatuses = {};
  final Set<String> _selectedTags = {};
  String _selectedDateFilter = 'all'; // 'all', 'today', 'yesterday', 'custom'
  DateTimeRange? _customDateRange;

  // Dynamic statuses & tags from Web CRM
  List<MobileLeadStatusModel> _dynamicStatuses = [];
  List<MobileLeadTagModel> _dynamicTags = [];
  StreamSubscription? _statusSub;
  StreamSubscription? _tagSub;

  @override
  void initState() {
    super.initState();
    _initDynamicCollections();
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
          });
        }
      });
    } catch (e) {
      debugPrint('Error streaming dynamic statuses/tags in my_leads: $e');
    }
  }

  @override
  void dispose() {
    _statusSub?.cancel();
    _tagSub?.cancel();
    super.dispose();
  }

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

  // Standard status list matching Takse Call platform
  static const List<String> _allStatuses = [
    'New Inflow',
    'Positive',
    'Call Back',
    'Follow Up',
    'Contacted',
    'Demo Scheduled',
    'Quotation Sent',
    'Closed - Won',
    'Closed - Lost',
    'Negative',
    'Not Pickup Call',
    'Not Interested',
  ];

  // Standard tag list
  static const List<String> _allTags = [
    'Hot Lead',
    'High Budget',
    'Instagram',
    'Urgent',
    'Google Sheet',
    'Enterprise Bundle',
    'New',
  ];

  bool _isCalledLead(MobileLeadModel l) {
    final s = l.status.trim().toLowerCase();
    final isNewStatus = s == 'new inflow' || s == 'sent' || s == 'pending' || s == 'new' || s == 'new lead' || s.isEmpty;
    // If status has been updated to Positive/Call Back/etc. or a call was logged:
    return !isNewStatus || l.lastCallTime != null;
  }

  String _getDisplayStatus(String status) {
    final s = status.trim().toLowerCase();
    if (s == 'sent' || s == 'pending' || s == 'new inflow' || s == 'new' || s.isEmpty) {
      return 'New Lead';
    }
    return status;
  }

  Color _getStatusColor(String status) {
    final s = status.trim().toLowerCase();
    if (s == 'sent' || s == 'pending' || s == 'new inflow' || s == 'new' || s == 'new lead') {
      return const Color(0xFF0EA5E9); // Bright cyan/blue for New Leads
    }

    final match = _dynamicStatuses.firstWhereOrNull((st) => st.title.toLowerCase() == s);
    if (match != null) {
      return _parseHex(match.colorHex);
    }

    switch (status) {
      case 'Positive':
        return const Color(0xFF10B981);
      case 'Call Back':
        return const Color(0xFFF59E0B);
      case 'Follow Up':
        return const Color(0xFF6366F1);
      case 'Contacted':
        return const Color(0xFF3B82F6);
      case 'Demo Scheduled':
        return const Color(0xFF14B8A6);
      case 'Quotation Sent':
        return const Color(0xFF8B5CF6);
      case 'Closed - Won':
        return const Color(0xFF059669);
      case 'Closed - Lost':
        return const Color(0xFFE11D48);
      case 'Negative':
        return const Color(0xFFEF4444);
      case 'Not Pickup Call':
        return const Color(0xFF64748B);
      case 'Not Interested':
      default:
        return const Color(0xFF6B7280);
    }
  }

  void _showAddLeadDialog() {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    String selectedStatus = 'New Inflow';

    Get.dialog(
      Dialog(
        backgroundColor: const Color(0xFF151821),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Row(
                children: [
                  Icon(Icons.person_add_alt_1_rounded, color: Color(0xFF2563EB), size: 22),
                  SizedBox(width: 8),
                  Text('Add New Lead', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: nameCtrl,
                style: const TextStyle(color: Colors.white, fontSize: 14),
                decoration: InputDecoration(
                  labelText: 'Lead Full Name',
                  labelStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                  filled: true,
                  fillColor: const Color(0xFF1E2433),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                style: const TextStyle(color: Colors.white, fontSize: 14),
                decoration: InputDecoration(
                  labelText: 'Phone Number (10 digits)',
                  labelStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                  prefixText: '+91 ',
                  prefixStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                  filled: true,
                  fillColor: const Color(0xFF1E2433),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(onPressed: () => Get.back(), child: const Text('Cancel', style: TextStyle(color: Color(0xFF94A3B8)))),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: () async {
                      final name = nameCtrl.text.trim();
                      final phone = phoneCtrl.text.trim();
                      if (phone.isEmpty) {
                        Get.snackbar('Validation', 'Please enter a phone number', backgroundColor: const Color(0xFFEF4444), colorText: Colors.white);
                        return;
                      }
                      Get.back();
                      await MobileLeadService.saveOrUpdateLeadStatus(
                        phoneNumber: phone,
                        contactName: name.isNotEmpty ? name : phone,
                        status: selectedStatus,
                        notes: 'Created via mobile app',
                      );
                      Get.snackbar('Success', 'Lead added and synced to cloud!', backgroundColor: const Color(0xFF10B981), colorText: Colors.white);
                    },
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2563EB), foregroundColor: Colors.white),
                    child: const Text('Save Lead'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _getDateFilterLabel() {
    switch (_selectedDateFilter) {
      case 'today':
        return 'Today';
      case 'yesterday':
        return 'Y\'day';
      case 'custom':
        if (_customDateRange != null) {
          final s = DateFormat('d MMM').format(_customDateRange!.start);
          final e = DateFormat('d MMM').format(_customDateRange!.end);
          return '$s - $e';
        }
        return 'Custom';
      case 'all':
      default:
        return 'Date';
    }
  }

  void _showDateFilterModal() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF151821),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Filter by Date & Time',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, color: Colors.white70, size: 20),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _dateOptionTile(
                  icon: Icons.all_inclusive_rounded,
                  title: 'All Time',
                  subtitle: 'Show leads across all dates',
                  isSelected: _selectedDateFilter == 'all',
                  onTap: () {
                    setState(() {
                      _selectedDateFilter = 'all';
                      _customDateRange = null;
                    });
                    Navigator.pop(ctx);
                  },
                ),
                _dateOptionTile(
                  icon: Icons.today_rounded,
                  title: 'Today',
                  subtitle: DateFormat('EEE, d MMM yyyy').format(DateTime.now()),
                  isSelected: _selectedDateFilter == 'today',
                  onTap: () {
                    setState(() {
                      _selectedDateFilter = 'today';
                      _customDateRange = null;
                    });
                    Navigator.pop(ctx);
                  },
                ),
                _dateOptionTile(
                  icon: Icons.event_repeat_rounded,
                  title: 'Yesterday',
                  subtitle: DateFormat('EEE, d MMM yyyy').format(DateTime.now().subtract(const Duration(days: 1))),
                  isSelected: _selectedDateFilter == 'yesterday',
                  onTap: () {
                    setState(() {
                      _selectedDateFilter = 'yesterday';
                      _customDateRange = null;
                    });
                    Navigator.pop(ctx);
                  },
                ),
                _dateOptionTile(
                  icon: Icons.date_range_rounded,
                  title: 'Custom Date Range',
                  subtitle: _customDateRange != null
                      ? '${DateFormat('d MMM yyyy').format(_customDateRange!.start)} - ${DateFormat('d MMM yyyy').format(_customDateRange!.end)}'
                      : 'Pick any start and end date',
                  isSelected: _selectedDateFilter == 'custom',
                  onTap: () async {
                    Navigator.pop(ctx);
                    final now = DateTime.now();
                    final picked = await showDateRangePicker(
                      context: context,
                      firstDate: DateTime(2023),
                      lastDate: now.add(const Duration(days: 365)),
                      initialDateRange: _customDateRange ??
                          DateTimeRange(
                            start: now.subtract(const Duration(days: 7)),
                            end: now,
                          ),
                      builder: (context, child) => Theme(data: ThemeData.dark(), child: child!),
                    );
                    if (picked != null) {
                      setState(() {
                        _selectedDateFilter = 'custom';
                        _customDateRange = picked;
                      });
                    }
                  },
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _dateOptionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF2563EB).withValues(alpha: 0.15) : const Color(0xFF1B1D26),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? const Color(0xFF2563EB) : const Color(0xFF282B3C),
            width: isSelected ? 1.4 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: isSelected ? const Color(0xFF38BDF8) : const Color(0xFF94A3B8)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                      color: isSelected ? Colors.white : const Color(0xFFCBD5E1),
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                  ),
                ],
              ),
            ),
            if (isSelected)
              const Icon(Icons.check_circle_rounded, color: Color(0xFF38BDF8), size: 18),
          ],
        ),
      ),
    );
  }

  void _showStatusFilterModal(List<MobileLeadModel> allLeads) {
    // Clone currently selected set for editing
    final tempSelected = Set<String>.from(_selectedStatuses);
    final List<String> availableStatuses = ['New Lead'];
    final rawStatuses = _dynamicStatuses.isNotEmpty
        ? _dynamicStatuses.map((s) => s.title).toList()
        : _allStatuses;
    for (final s in rawStatuses) {
      if (s != 'New Lead' && s != 'New Inflow' && s != 'Sent') {
        availableStatuses.add(s);
      }
    }

    // Compute lead count per status for UI hints
    final Map<String, int> statusCounts = {};
    for (final l in allLeads) {
      final disp = _getDisplayStatus(l.status);
      statusCounts[disp] = (statusCounts[disp] ?? 0) + 1;
      statusCounts[l.status] = (statusCounts[l.status] ?? 0) + 1;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF151821),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return SafeArea(
              child: Container(
                constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.75),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.flag_rounded, size: 18, color: Color(0xFFF59E0B)),
                            SizedBox(width: 8),
                            Text(
                              'Filter by Lead Status',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                            ),
                          ],
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, color: Colors.white70, size: 20),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${tempSelected.length} of ${availableStatuses.length} selected',
                          style: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                        ),
                        Row(
                          children: [
                            TextButton(
                              onPressed: () {
                                setModalState(() {
                                  if (tempSelected.length == availableStatuses.length) {
                                    tempSelected.clear();
                                  } else {
                                    tempSelected.addAll(availableStatuses);
                                  }
                                });
                              },
                              child: Text(
                                tempSelected.length == availableStatuses.length ? 'Clear All' : 'Select All',
                                style: const TextStyle(fontSize: 12, color: Color(0xFF38BDF8), fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const Divider(color: Color(0xFF282B3C)),
                    Expanded(
                      child: ListView.separated(
                        itemCount: availableStatuses.length,
                        separatorBuilder: (ctx, i) => const SizedBox(height: 6),
                        itemBuilder: (context, index) {
                          final status = availableStatuses[index];
                          final isChecked = tempSelected.contains(status);
                          final color = _getStatusColor(status);
                          final count = statusCounts[status] ?? 0;

                          return InkWell(
                            onTap: () {
                              setModalState(() {
                                if (isChecked) {
                                  tempSelected.remove(status);
                                } else {
                                  tempSelected.add(status);
                                }
                              });
                            },
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              decoration: BoxDecoration(
                                color: isChecked ? color.withValues(alpha: 0.15) : const Color(0xFF1B1D26),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: isChecked ? color : const Color(0xFF282B3C),
                                  width: isChecked ? 1.4 : 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 10,
                                    height: 10,
                                    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      status,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: isChecked ? FontWeight.bold : FontWeight.w500,
                                        color: isChecked ? Colors.white : const Color(0xFFCBD5E1),
                                      ),
                                    ),
                                  ),
                                  if (count > 0)
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      margin: const EdgeInsets.only(right: 8),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF232733),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        '$count',
                                        style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8), fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                  Icon(
                                    isChecked ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
                                    color: isChecked ? color : const Color(0xFF64748B),
                                    size: 20,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: () {
                        setState(() {
                          _selectedStatuses.clear();
                          _selectedStatuses.addAll(tempSelected);
                        });
                        Navigator.pop(ctx);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2563EB),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      child: Text('Apply Filter (${tempSelected.length})', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showTagFilterModal(List<MobileLeadModel> allLeads) {
    final tempSelected = Set<String>.from(_selectedTags);

    // Collect all unique tags across dynamic remote tags, leads, and predefined tags
    final Set<String> allUniqueTags = _dynamicTags.isNotEmpty
        ? _dynamicTags.map((t) => t.name).toSet()
        : Set<String>.from(_allTags);
    final Map<String, int> tagCounts = {};
    for (final l in allLeads) {
      for (final t in l.tags) {
        allUniqueTags.add(t);
        tagCounts[t] = (tagCounts[t] ?? 0) + 1;
      }
    }
    final tagList = allUniqueTags.toList()..sort();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF151821),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return SafeArea(
              child: Container(
                constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.7),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.local_offer_rounded, size: 18, color: Color(0xFF10B981)),
                            SizedBox(width: 8),
                            Text(
                              'Filter by Lead Tags',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                            ),
                          ],
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, color: Colors.white70, size: 20),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${tempSelected.length} selected',
                          style: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                        ),
                        TextButton(
                          onPressed: () {
                            setModalState(() => tempSelected.clear());
                          },
                          child: const Text('Clear', style: TextStyle(fontSize: 12, color: Color(0xFFEF4444), fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                    const Divider(color: Color(0xFF282B3C)),
                    const SizedBox(height: 6),
                    Expanded(
                      child: SingleChildScrollView(
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: tagList.map((tag) {
                            final isChecked = tempSelected.contains(tag);
                            final count = tagCounts[tag] ?? 0;
                            final tagModel = _dynamicTags.firstWhereOrNull((t) => t.name.toLowerCase() == tag.toLowerCase());
                            final tagColor = tagModel != null ? _parseHex(tagModel.colorHex, const Color(0xFF10B981)) : const Color(0xFF10B981);

                            return FilterChip(
                              label: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    tag,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: isChecked ? FontWeight.bold : FontWeight.w500,
                                      color: isChecked ? Colors.white : const Color(0xFFCBD5E1),
                                    ),
                                  ),
                                  if (count > 0) ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                      decoration: BoxDecoration(
                                        color: isChecked ? Colors.white.withValues(alpha: 0.25) : const Color(0xFF2C3242),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        '$count',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                          color: isChecked ? Colors.white : const Color(0xFF94A3B8),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              selected: isChecked,
                              selectedColor: tagColor.withValues(alpha: 0.25),
                              backgroundColor: const Color(0xFF1B1D26),
                              checkmarkColor: tagColor,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                                side: BorderSide(
                                  color: isChecked ? tagColor : const Color(0xFF282B3C),
                                  width: isChecked ? 1.4 : 1,
                                ),
                              ),
                              onSelected: (selected) {
                                setModalState(() {
                                  if (selected) {
                                    tempSelected.add(tag);
                                  } else {
                                    tempSelected.remove(tag);
                                  }
                                });
                              },
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: () {
                        setState(() {
                          _selectedTags.clear();
                          _selectedTags.addAll(tempSelected);
                        });
                        Navigator.pop(ctx);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2563EB),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      child: Text('Apply Filter (${tempSelected.length})', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildFilterPill({
    required IconData icon,
    required String label,
    required bool isActive,
    required Color activeColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
        decoration: BoxDecoration(
          color: isActive ? activeColor.withValues(alpha: 0.16) : const Color(0xFF1B1D26),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isActive ? activeColor : const Color(0xFF282B3C),
            width: isActive ? 1.4 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: isActive ? activeColor : const Color(0xFF94A3B8)),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
                  color: isActive ? Colors.white : const Color(0xFF94A3B8),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 2),
            Icon(Icons.keyboard_arrow_down_rounded, size: 14, color: isActive ? activeColor : const Color(0xFF64748B)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();

    return Scaffold(
      backgroundColor: AppColors.background,
      floatingActionButton: FloatingActionButton(
        heroTag: 'my_leads_fab',
        onPressed: _showAddLeadDialog,
        backgroundColor: const Color(0xFF2563EB),
        shape: const CircleBorder(),
        elevation: 6,
        child: const Icon(
          Icons.add_rounded,
          color: Colors.white,
          size: 28,
        ),
      ),
      body: SafeArea(
        child: StreamBuilder<List<MobileLeadModel>>(
          stream: MobileLeadService.streamMyLeads(),
          builder: (context, snapshot) {
            final allLeads = snapshot.data ?? [];

            final dueLeads = allLeads.where((l) => l.reminderDate != null && l.reminderDate!.isBefore(now)).toList();
            final scheduledLeads = allLeads.where((l) => l.reminderDate != null && l.reminderDate!.isAfter(now)).toList();
            final newLeads = allLeads.where((l) => !_isCalledLead(l)).toList();
            final calledLeads = allLeads.where((l) => _isCalledLead(l)).toList();

            List<MobileLeadModel> baseLeads;
            switch (_activeTab) {
              case 'due':
                baseLeads = dueLeads;
                break;
              case 'scheduled':
                baseLeads = scheduledLeads;
                break;
              case 'called':
                baseLeads = calledLeads;
                break;
              case 'new':
              default:
                baseLeads = newLeads;
                break;
            }

            // Apply Multi-choice and Date filters
            final displayedLeads = baseLeads.where((lead) {
              // 1. Status Filter (Multiple choice)
              if (_selectedStatuses.isNotEmpty) {
                final dispStatus = _getDisplayStatus(lead.status);
                final matches = _selectedStatuses.contains(lead.status) ||
                    _selectedStatuses.contains(dispStatus) ||
                    (_selectedStatuses.contains('New Lead') &&
                        (lead.status == 'Sent' || lead.status == 'Pending' || lead.status == 'New Inflow' || lead.status.isEmpty));
                if (!matches) return false;
              }

              // 2. Tag Filter (Multiple choice)
              if (_selectedTags.isNotEmpty) {
                final hasMatchingTag = lead.tags.any((t) => _selectedTags.contains(t));
                if (!hasMatchingTag) return false;
              }

              // 3. Date & Time Filter (Today, Yesterday, Custom)
              if (_selectedDateFilter != 'all') {
                final leadDate = lead.lastCallTime ?? lead.updatedAt;
                final startOfToday = DateTime(now.year, now.month, now.day);
                final endOfToday = DateTime(now.year, now.month, now.day, 23, 59, 59, 999);

                if (_selectedDateFilter == 'today') {
                  if (leadDate.isBefore(startOfToday) || leadDate.isAfter(endOfToday)) {
                    return false;
                  }
                } else if (_selectedDateFilter == 'yesterday') {
                  final startOfYesterday = startOfToday.subtract(const Duration(days: 1));
                  final endOfYesterday = DateTime(startOfYesterday.year, startOfYesterday.month, startOfYesterday.day, 23, 59, 59, 999);
                  if (leadDate.isBefore(startOfYesterday) || leadDate.isAfter(endOfYesterday)) {
                    return false;
                  }
                } else if (_selectedDateFilter == 'custom' && _customDateRange != null) {
                  final start = DateTime(_customDateRange!.start.year, _customDateRange!.start.month, _customDateRange!.start.day);
                  final end = DateTime(_customDateRange!.end.year, _customDateRange!.end.month, _customDateRange!.end.day, 23, 59, 59, 999);
                  if (leadDate.isBefore(start) || leadDate.isAfter(end)) {
                    return false;
                  }
                }
              }

              return true;
            }).toList();

            final bool hasActiveFilter =
                _selectedDateFilter != 'all' || _selectedStatuses.isNotEmpty || _selectedTags.isNotEmpty;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Title Header & Refresh Button
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'My Leads',
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: -0.5,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.3)),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.cloud_done_rounded, size: 14, color: Color(0xFF10B981)),
                            SizedBox(width: 4),
                            Text('Live Cloud', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF10B981))),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // Sub-Tabs Header (Due (X) | Scheduled (X) | My Leads (X) | Called (X))
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: Row(
                    children: [
                      _buildTabButton('Due (${dueLeads.length})', 'due'),
                      const SizedBox(width: 6),
                      _buildTabButton('Scheduled (${scheduledLeads.length})', 'scheduled'),
                      const SizedBox(width: 6),
                      _buildTabButton('My Leads (${newLeads.length})', 'new'),
                      const SizedBox(width: 6),
                      _buildTabButton('Called (${calledLeads.length})', 'called'),
                    ],
                  ),
                ),

                // Responsive Multi-choice Filter Bar (No horizontal scrolling required!)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  child: Row(
                    children: [
                      // Date & Time Filter Pill
                      Expanded(
                        child: _buildFilterPill(
                          icon: Icons.calendar_today_rounded,
                          label: _getDateFilterLabel(),
                          isActive: _selectedDateFilter != 'all',
                          activeColor: const Color(0xFF38BDF8),
                          onTap: _showDateFilterModal,
                        ),
                      ),
                      const SizedBox(width: 6),

                      // Lead Status Multi-choice Filter Pill
                      Expanded(
                        child: _buildFilterPill(
                          icon: Icons.flag_rounded,
                          label: _selectedStatuses.isEmpty
                              ? 'Status'
                              : 'Status (${_selectedStatuses.length})',
                          isActive: _selectedStatuses.isNotEmpty,
                          activeColor: const Color(0xFFF59E0B),
                          onTap: () => _showStatusFilterModal(allLeads),
                        ),
                      ),
                      const SizedBox(width: 6),

                      // Lead Tag Multi-choice Filter Pill
                      Expanded(
                        child: _buildFilterPill(
                          icon: Icons.local_offer_rounded,
                          label: _selectedTags.isEmpty
                              ? 'Tags'
                              : 'Tags (${_selectedTags.length})',
                          isActive: _selectedTags.isNotEmpty,
                          activeColor: const Color(0xFF10B981),
                          onTap: () => _showTagFilterModal(allLeads),
                        ),
                      ),

                      // Reset Button (compact icon button so it fits without scrolling)
                      if (hasActiveFilter) ...[
                        const SizedBox(width: 6),
                        InkWell(
                          onTap: () {
                            setState(() {
                              _selectedDateFilter = 'all';
                              _customDateRange = null;
                              _selectedStatuses.clear();
                              _selectedTags.clear();
                            });
                          },
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEF4444).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.4)),
                            ),
                            child: const Icon(Icons.close_rounded, size: 16, color: Color(0xFFEF4444)),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                // Lead List or Empty State
                Expanded(
                  child: displayedLeads.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 32),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(22),
                                  decoration: BoxDecoration(
                                    color: AppColors.surface,
                                    shape: BoxShape.circle,
                                    border: Border.all(color: AppColors.cardBorder, width: 1),
                                  ),
                                  child: Icon(
                                    hasActiveFilter ? Icons.filter_alt_off_rounded : Icons.touch_app_outlined,
                                    size: 40,
                                    color: hasActiveFilter ? const Color(0xFFF59E0B) : AppColors.primary,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  hasActiveFilter
                                      ? 'No leads match the selected filters'
                                      : (_activeTab == 'due'
                                          ? 'No Due Scheduled leads data available'
                                          : (_activeTab == 'scheduled'
                                              ? 'No upcoming scheduled leads'
                                              : (_activeTab == 'called'
                                                  ? 'No called leads yet.\nTap on any lead to call & update status!'
                                                  : 'No new leads pending in pipeline!'))),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: Color(0xFF94A3B8),
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                if (hasActiveFilter) ...[
                                  const SizedBox(height: 14),
                                  TextButton.icon(
                                    onPressed: () {
                                      setState(() {
                                        _selectedDateFilter = 'all';
                                        _customDateRange = null;
                                        _selectedStatuses.clear();
                                        _selectedTags.clear();
                                      });
                                    },
                                    icon: const Icon(Icons.refresh_rounded, size: 16),
                                    label: const Text('Reset All Filters'),
                                    style: TextButton.styleFrom(
                                      foregroundColor: const Color(0xFF38BDF8),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 6, 16, 80),
                          itemCount: displayedLeads.length,
                          separatorBuilder: (context, index) => const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final lead = displayedLeads[index];
                            final displayStatus = _getDisplayStatus(lead.status);
                            final statusColor = _getStatusColor(displayStatus);
                            final leadDate = lead.lastCallTime ?? lead.updatedAt;

                            return InkWell(
                              onTap: () {
                                PostCallLeadStatusDialog.show(
                                  phoneNumber: lead.phoneNumber,
                                  contactName: lead.name,
                                  callType: lead.lastCallType,
                                  durationSeconds: lead.lastCallDuration,
                                  leadId: lead.id,
                                );
                              },
                              borderRadius: BorderRadius.circular(14),
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF1B1D26),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: const Color(0xFF282B3C)),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        CircleAvatar(
                                          radius: 20,
                                          backgroundColor: statusColor.withValues(alpha: 0.2),
                                          child: Text(
                                            lead.name.isNotEmpty ? lead.name[0].toUpperCase() : 'L',
                                            style: TextStyle(fontWeight: FontWeight.bold, color: statusColor, fontSize: 16),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                lead.name,
                                                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Colors.white),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                lead.phoneNumber,
                                                style: const TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
                                              ),
                                            ],
                                          ),
                                        ),
                                        // Status Badge
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: statusColor.withValues(alpha: 0.15),
                                            borderRadius: BorderRadius.circular(12),
                                            border: Border.all(color: statusColor.withValues(alpha: 0.4)),
                                          ),
                                          child: Text(
                                            displayStatus,
                                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: statusColor),
                                          ),
                                        ),
                                      ],
                                    ),

                                    // Display Lead Tags as small chips
                                    if (lead.tags.isNotEmpty) ...[
                                      const SizedBox(height: 8),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        children: lead.tags.map((tag) {
                                          return Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFF232738),
                                              borderRadius: BorderRadius.circular(6),
                                              border: Border.all(color: const Color(0xFF33384D)),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const Icon(Icons.local_offer_rounded, size: 10, color: Color(0xFF10B981)),
                                                const SizedBox(width: 4),
                                                Text(
                                                  tag,
                                                  style: const TextStyle(fontSize: 10.5, color: Color(0xFFCBD5E1), fontWeight: FontWeight.w600),
                                                ),
                                              ],
                                            ),
                                          );
                                        }).toList(),
                                      ),
                                    ],

                                    if (lead.notes.isNotEmpty) ...[
                                      const SizedBox(height: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF14161F),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          'Note: ${lead.notes}',
                                          style: const TextStyle(fontSize: 12, color: Color(0xFFCBD5E1), fontStyle: FontStyle.italic),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 10),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          'Attempts: ${lead.attempts} • ${DateFormat('d MMM, hh:mm a').format(leadDate)}',
                                          style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                                        ),
                                        Row(
                                          children: [
                                            // Call button
                                            IconButton(
                                              icon: const Icon(Icons.phone_outlined, size: 20, color: Color(0xFF3B82F6)),
                                              constraints: const BoxConstraints(),
                                              padding: const EdgeInsets.symmetric(horizontal: 6),
                                              onPressed: () {
                                                PostCallMonitorService.markOutgoingCall(lead.phoneNumber, contactName: lead.name, leadId: lead.id);
                                                launchUrl(Uri.parse('tel:${lead.phoneNumber}'), mode: LaunchMode.externalApplication);
                                              },
                                              tooltip: 'Call Lead',
                                            ),
                                            // Update Lead Status button
                                            IconButton(
                                              icon: const Icon(Icons.flag_circle_rounded, size: 20, color: Color(0xFFF59E0B)),
                                              constraints: const BoxConstraints(),
                                              padding: const EdgeInsets.symmetric(horizontal: 6),
                                              onPressed: () {
                                                PostCallLeadStatusDialog.show(
                                                  phoneNumber: lead.phoneNumber,
                                                  contactName: lead.name,
                                                  callType: lead.lastCallType,
                                                  durationSeconds: lead.lastCallDuration,
                                                  leadId: lead.id,
                                                );
                                              },
                                              tooltip: 'Update Lead Status',
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildTabButton(String title, String tabKey) {
    final isSelected = _activeTab == tabKey;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _activeTab = tabKey),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 2),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFF1E2638) : const Color(0xFF1B1D26),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected ? AppColors.primary : const Color(0xFF282B3C),
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Center(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 11,
                color: isSelected ? Colors.white : const Color(0xFF94A3B8),
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ),
    );
  }
}
