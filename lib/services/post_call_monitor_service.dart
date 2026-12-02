import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../widgets/post_call_lead_status_dialog.dart';
import 'call_log_service.dart';
import 'mobile_lead_service.dart';

class PostCallMonitorService with WidgetsBindingObserver {
  static final PostCallMonitorService _instance = PostCallMonitorService._internal();
  factory PostCallMonitorService() => _instance;
  PostCallMonitorService._internal();

  static const MethodChannel _channel = MethodChannel('com.callyzer.app/post_call');
  static String? lastDialedNumber;
  static String? lastDialedName;
  static String? lastDialedLeadId;
  static DateTime? lastDialedTime;
  static bool _isInitialized = false;

  static void init() {
    if (_isInitialized) return;
    _isInitialized = true;

    WidgetsBinding.instance.addObserver(_instance);
    _setupMethodChannel();
    checkAndSyncPendingLead();
  }

  /// Sync any lead status saved by Android PostCallOverlayService
  static Future<void> checkAndSyncPendingLead() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final hasPending = prefs.getBool('pending_lead_sync') ?? false;
      if (hasPending) {
        final phone = prefs.getString('pending_lead_phone') ?? '';
        final name = prefs.getString('pending_lead_name') ?? '';
        final status = prefs.getString('pending_lead_status') ?? 'Positive';
        final notes = prefs.getString('pending_lead_notes') ?? '';

        await prefs.remove('pending_lead_sync');
        await prefs.remove('pending_lead_phone');
        await prefs.remove('pending_lead_name');
        await prefs.remove('pending_lead_status');
        await prefs.remove('pending_lead_notes');

        if (phone.isNotEmpty) {
          debugPrint('Syncing pending lead status from native overlay: $phone -> $status');
          await MobileLeadService.saveOrUpdateLeadStatus(
            phoneNumber: phone,
            contactName: name,
            status: status,
            notes: notes,
          );
        }
      }
    } catch (e) {
      debugPrint('Error syncing pending lead: $e');
    }
  }

  /// Check whether 'Display over other apps' (SYSTEM_ALERT_WINDOW) is granted
  static Future<bool> isOverlayPermissionGranted() async {
    try {
      final bool? granted = await _channel.invokeMethod<bool>('checkOverlayPermission');
      return granted ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Open Android settings to allow 'Display over other apps'
  static Future<void> requestOverlayPermission() async {
    try {
      await _channel.invokeMethod('requestOverlayPermission');
    } catch (_) {}
  }

  /// Trigger native WindowManager overlay over any system dialer/app
  static Future<void> showNativeOverlay({
    required String phoneNumber,
    String callType = 'outgoing',
    int durationSeconds = 0,
  }) async {
    try {
      await _channel.invokeMethod('showNativeOverlay', {
        'phoneNumber': phoneNumber,
        'callType': callType,
        'durationSeconds': durationSeconds,
      });
    } catch (_) {}
  }

  static void _setupMethodChannel() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onCallEnded') {
        final data = call.arguments as Map<dynamic, dynamic>? ?? {};
        final phone = data['phoneNumber']?.toString() ?? '';
        final type = data['callType']?.toString() ?? 'outgoing';

        if (phone.isNotEmpty) {
          triggerPostCallDialog(
            phoneNumber: phone,
            callType: type,
          );
        }
      }
    });

    // Check if initial call data was passed on startup
    _channel.invokeMethod<Map<dynamic, dynamic>>('getInitialCallData').then((data) {
      if (data != null) {
        final phone = data['phoneNumber']?.toString() ?? '';
        final type = data['callType']?.toString() ?? 'outgoing';
        if (phone.isNotEmpty) {
          Future.delayed(const Duration(milliseconds: 1200), () {
            triggerPostCallDialog(phoneNumber: phone, callType: type);
          });
        }
      }
    }).catchError((_) {});
  }

  /// Mark when the user initiates a phone call from the app
  static void markOutgoingCall(String phoneNumber, {String? contactName, String? leadId}) {
    lastDialedNumber = phoneNumber;
    lastDialedName = contactName;
    lastDialedLeadId = leadId;
    lastDialedTime = DateTime.now();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      checkAndSyncPendingLead();
      // Check if we just returned from a dialed call
      if (lastDialedNumber != null && lastDialedTime != null) {
        final elapsed = DateTime.now().difference(lastDialedTime!);
        // If dialed within the last 30 minutes
        if (elapsed.inMinutes < 30) {
          final phone = lastDialedNumber!;
          final name = lastDialedName;
          final leadId = lastDialedLeadId;
          lastDialedNumber = null;
          lastDialedName = null;
          lastDialedLeadId = null;
          lastDialedTime = null;

          Future.delayed(const Duration(milliseconds: 600), () async {
            // Find recent call log to get duration if possible
            int duration = 0;
            String type = 'outgoing';
            try {
              final logs = await CallLogService.fetchCallLogsInBackground(forceRefresh: true);
              final recentMatch = logs.firstWhere(
                (l) => l.number.contains(phone) || phone.contains(l.number),
                orElse: () => logs.isNotEmpty ? logs.first : throw Exception(),
              );
              duration = recentMatch.durationInSeconds;
              type = recentMatch.type.name;
            } catch (_) {}

            triggerPostCallDialog(
              phoneNumber: phone,
              contactName: name,
              callType: type,
              durationSeconds: duration,
              leadId: leadId,
            );
          });
        }
      }
    }
  }

  /// Display the Truecaller-style Post Call Lead Status Dialog
  static void triggerPostCallDialog({
    required String phoneNumber,
    String? contactName,
    String callType = 'outgoing',
    int durationSeconds = 0,
    VoidCallback? onSaved,
    String? leadId,
  }) {
    final name = (contactName != null && contactName.isNotEmpty && contactName.trim() != phoneNumber.trim())
        ? contactName
        : CallLogService.resolveContactName(phoneNumber);

    PostCallLeadStatusDialog.show(
      phoneNumber: phoneNumber,
      contactName: name,
      callType: callType,
      durationSeconds: durationSeconds,
      onSaved: onSaved,
      leadId: leadId,
    );
  }
}
