import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'prefs_service.dart';
import 'session_manager.dart';

class MobileLeadModel {
  final String id;
  final String name;
  final String phoneNumber;
  final String status;
  final List<String> tags;
  final String notes;
  final DateTime? reminderDate;
  final String assignedTo;
  final String assignedToPhone;
  final String companyName;
  final String connectCode;
  final DateTime? lastCallTime;
  final String lastCallType;
  final int lastCallDuration;
  final int attempts;
  final bool isTrashed;
  final DateTime updatedAt;

  MobileLeadModel({
    required this.id,
    required this.name,
    required this.phoneNumber,
    required this.status,
    this.tags = const [],
    this.notes = '',
    this.reminderDate,
    required this.assignedTo,
    required this.assignedToPhone,
    required this.companyName,
    required this.connectCode,
    this.lastCallTime,
    this.lastCallType = 'outgoing',
    this.lastCallDuration = 0,
    this.attempts = 1,
    this.isTrashed = false,
    DateTime? updatedAt,
  }) : updatedAt = updatedAt ?? DateTime.now();

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'phoneNumber': phoneNumber,
      'status': status,
      'tags': tags,
      'notes': notes,
      'reminderDate': reminderDate?.millisecondsSinceEpoch,
      'assignedTo': assignedTo,
      'assignedToPhone': assignedToPhone,
      'companyName': companyName,
      'connectCode': connectCode,
      'lastCallTime': lastCallTime?.toIso8601String(),
      'lastCallType': lastCallType,
      'lastCallDuration': lastCallDuration,
      'attempts': attempts,
      'isTrashed': isTrashed,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  factory MobileLeadModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    DateTime? reminder;
    if (data['reminderDate'] is int) {
      reminder = DateTime.fromMillisecondsSinceEpoch(data['reminderDate'] as int);
    } else if (data['reminderDate'] is Timestamp) {
      reminder = (data['reminderDate'] as Timestamp).toDate();
    }

    DateTime? lastCall;
    if (data['lastCallTime'] != null) {
      lastCall = DateTime.tryParse(data['lastCallTime'].toString());
    }

    DateTime? updated;
    if (data['updatedAt'] is Timestamp) {
      updated = (data['updatedAt'] as Timestamp).toDate();
    } else if (data['updatedAt'] is String) {
      updated = DateTime.tryParse(data['updatedAt'].toString());
    } else if (data['createdAt'] is Timestamp) {
      updated = (data['createdAt'] as Timestamp).toDate();
    } else if (data['createdAt'] is String) {
      updated = DateTime.tryParse(data['createdAt'].toString());
    }

    return MobileLeadModel(
      id: doc.id,
      name: (data['name'] ?? data['customer_name'] ?? data['phoneNumber'] ?? 'Lead').toString(),
      phoneNumber: (data['phoneNumber'] ?? data['mobile_number'] ?? data['phone'] ?? '').toString(),
      status: data['status'] ?? 'New Inflow',
      tags: (data['tags'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
      notes: data['notes'] ?? '',
      reminderDate: reminder,
      assignedTo: data['assignedTo'] ?? 'Agent',
      assignedToPhone: data['assignedToPhone'] ?? '',
      companyName: data['companyName'] ?? '',
      connectCode: data['connectCode'] ?? '',
      lastCallTime: lastCall,
      lastCallType: data['lastCallType'] ?? 'outgoing',
      lastCallDuration: data['lastCallDuration'] is int ? data['lastCallDuration'] : 0,
      attempts: data['attempts'] is int ? data['attempts'] : 1,
      isTrashed: data['isTrashed'] == true,
      updatedAt: updated,
    );
  }
}

class MobileLeadTagModel {
  final String id;
  final String name;
  final String colorHex;

  MobileLeadTagModel({required this.id, required this.name, this.colorHex = '#3B82F6'});

  factory MobileLeadTagModel.fromFirestore(Map<String, dynamic> data, String docId) {
    return MobileLeadTagModel(
      id: docId,
      name: data['name'] ?? '',
      colorHex: data['colorHex'] ?? '#3B82F6',
    );
  }
}

class MobileLeadStatusModel {
  final String id;
  final String title;
  final String colorHex;
  final bool requiresReminder;
  final bool isDefaultDisplay;
  final int order;

  MobileLeadStatusModel({
    required this.id,
    required this.title,
    this.colorHex = '#3B82F6',
    this.requiresReminder = false,
    this.isDefaultDisplay = true,
    this.order = 0,
  });

  factory MobileLeadStatusModel.fromFirestore(Map<String, dynamic> data, String docId) {
    return MobileLeadStatusModel(
      id: docId,
      title: (data['name'] ?? data['title'] ?? '').toString(),
      colorHex: (data['colorHex'] ?? '#3B82F6').toString(),
      requiresReminder: data['isReminderRequired'] == true || data['requiresReminder'] == true,
      isDefaultDisplay: data['isDefaultDisplay'] != false,
      order: data['order'] is int ? data['order'] : 0,
    );
  }
}

class MobileLeadService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Stream dynamic Lead Tags configured in Web CRM from Firestore
  static Stream<List<MobileLeadTagModel>> streamLeadTags() {
    return _firestore.collection('lead_tags').snapshots().map((snap) {
      if (snap.docs.isEmpty) {
        return [
          MobileLeadTagModel(id: 'tag_1', name: 'Hot Lead', colorHex: '#EF4444'),
          MobileLeadTagModel(id: 'tag_2', name: 'High Budget', colorHex: '#10B981'),
          MobileLeadTagModel(id: 'tag_3', name: 'Instagram', colorHex: '#EC4899'),
          MobileLeadTagModel(id: 'tag_4', name: 'Urgent', colorHex: '#F59E0B'),
          MobileLeadTagModel(id: 'tag_5', name: 'Google Sheet', colorHex: '#3B82F6'),
          MobileLeadTagModel(id: 'tag_6', name: 'Enterprise Bundle', colorHex: '#8B5CF6'),
          MobileLeadTagModel(id: 'tag_7', name: 'New', colorHex: '#06B6D4'),
        ];
      }
      return snap.docs.map((d) => MobileLeadTagModel.fromFirestore(d.data(), d.id)).toList();
    }).handleError((_) => <MobileLeadTagModel>[]);
  }

  /// Add custom tag from mobile app and sync to Firestore
  static Future<void> addCustomTag(String tagName, {String colorHex = '#3B82F6'}) async {
    try {
      final docId = 'tag_${DateTime.now().millisecondsSinceEpoch}';
      await _firestore.collection('lead_tags').doc(docId).set({
        'id': docId,
        'name': tagName.trim(),
        'colorHex': colorHex,
        'createdAt': 'App Sync',
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('Error adding custom tag: $e');
    }
  }

  /// Stream dynamic Lead Statuses configured in Web CRM from Firestore
  static Stream<List<MobileLeadStatusModel>> streamLeadStatuses() {
    return _firestore.collection('lead_statuses').snapshots().map((snap) {
      if (snap.docs.isEmpty) {
        return [
          MobileLeadStatusModel(id: 'st_positive', title: 'Positive', colorHex: '#10B981', order: 1),
          MobileLeadStatusModel(id: 'st_call_back', title: 'Call Back', colorHex: '#F59E0B', requiresReminder: true, order: 2),
          MobileLeadStatusModel(id: 'st_follow_up', title: 'Follow Up', colorHex: '#6366F1', requiresReminder: true, order: 3),
          MobileLeadStatusModel(id: 'st_contacted', title: 'Contacted', colorHex: '#3B82F6', order: 4),
          MobileLeadStatusModel(id: 'st_negative', title: 'Negative', colorHex: '#EF4444', order: 5),
          MobileLeadStatusModel(id: 'st_not_pickup', title: 'Not Pickup Call', colorHex: '#F97316', order: 6),
          MobileLeadStatusModel(id: 'st_new_inflow', title: 'New Inflow', colorHex: '#0EA5E9', order: 7),
          MobileLeadStatusModel(id: 'st_demo_scheduled', title: 'Demo Scheduled', colorHex: '#14B8A6', requiresReminder: true, order: 8),
          MobileLeadStatusModel(id: 'st_quotation_sent', title: 'Quotation Sent', colorHex: '#8B5CF6', order: 9),
          MobileLeadStatusModel(id: 'st_closed_won', title: 'Closed - Won', colorHex: '#059669', order: 10),
          MobileLeadStatusModel(id: 'st_closed_lost', title: 'Closed - Lost', colorHex: '#E11D48', order: 11),
          MobileLeadStatusModel(id: 'st_not_interested', title: 'Not Interested', colorHex: '#64748B', order: 12),
        ];
      }
      final list = snap.docs.map((d) => MobileLeadStatusModel.fromFirestore(d.data(), d.id)).toList();
      list.sort((a, b) => a.order.compareTo(b.order));
      return list;
    }).handleError((_) => <MobileLeadStatusModel>[]);
  }

  /// Clean phone number to digits only (e.g. 919876543210 -> 9876543210)
  static String normalizePhone(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length > 10) {
      return digits.substring(digits.length - 10);
    }
    return digits;
  }

  /// Create a deterministic lead document ID based on normalized 10-digit phone
  static String generateLeadId(String phoneNumber) {
    final clean = normalizePhone(phoneNumber);
    return 'lead_$clean';
  }

  /// Find existing Firestore lead doc by checking doc ID variants and phoneNumber field queries
  static Future<DocumentSnapshot?> findExistingLeadDoc(String phoneNumber) async {
    final clean = normalizePhone(phoneNumber);
    if (clean.isEmpty) return null;

    final possibleDocIds = [
      'lead_$clean',
      clean,
      '+91$clean',
      '91$clean',
      phoneNumber.trim(),
    ];

    // 1. Direct doc ID lookup
    for (final id in possibleDocIds) {
      try {
        final doc = await _firestore.collection('leads').doc(id).get();
        if (doc.exists) return doc;
      } catch (_) {}
    }

    // 2. Query by phoneNumber / phone / mobile_number fields
    final phoneVariants = [
      clean,
      '+91$clean',
      '91$clean',
      phoneNumber.trim(),
    ];

    for (final field in ['phoneNumber', 'phone', 'mobile_number', 'customer_phone']) {
      try {
        final snap = await _firestore
            .collection('leads')
            .where(field, whereIn: phoneVariants)
            .limit(1)
            .get();
        if (snap.docs.isNotEmpty) {
          return snap.docs.first;
        }
      } catch (_) {}
    }

    return null;
  }

  /// Fetch existing lead by phone number or explicit lead ID
  static Future<MobileLeadModel?> getLeadByPhone(String phoneNumber, {String? explicitLeadId}) async {
    try {
      if (explicitLeadId != null && explicitLeadId.isNotEmpty) {
        final doc = await _firestore.collection('leads').doc(explicitLeadId).get();
        if (doc.exists) {
          return MobileLeadModel.fromFirestore(doc);
        }
      }

      final doc = await findExistingLeadDoc(phoneNumber);
      if (doc != null && doc.exists) {
        return MobileLeadModel.fromFirestore(doc);
      }
    } catch (e) {
      debugPrint('Error getting lead by phone: $e');
    }
    return null;
  }

  /// Save or update lead status, notes, tags, and call activity directly in Firestore
  static Future<bool> saveOrUpdateLeadStatus({
    required String phoneNumber,
    required String contactName,
    required String status,
    String? explicitLeadId,
    List<String> tags = const [],
    String notes = '',
    DateTime? reminderDate,
    String callType = 'outgoing',
    int callDuration = 0,
  }) async {
    try {
      final user = SessionManager.currentUser;
      final userName = user?.name.isNotEmpty == true ? user!.name : PrefsService.userName;
      final userPhone = user?.phone.isNotEmpty == true ? user!.phone : PrefsService.userPhone;
      final companyName = user?.companyName.isNotEmpty == true ? user!.companyName : PrefsService.companyName;
      final connectCode = user?.connectCode.isNotEmpty == true ? user!.connectCode : PrefsService.connectCode;

      // 1. Locate existing document
      DocumentSnapshot? existingDoc;
      if (explicitLeadId != null && explicitLeadId.isNotEmpty) {
        try {
          existingDoc = await _firestore.collection('leads').doc(explicitLeadId).get();
        } catch (_) {}
      }
      if (existingDoc == null || !existingDoc.exists) {
        existingDoc = await findExistingLeadDoc(phoneNumber);
      }

      final docId = existingDoc?.id ?? (explicitLeadId?.isNotEmpty == true ? explicitLeadId! : generateLeadId(phoneNumber));
      final docRef = _firestore.collection('leads').doc(docId);

      // Check if lead already exists to increment attempts
      int currentAttempts = 1;
      final existingData = existingDoc != null && existingDoc.exists && existingDoc.data() is Map<String, dynamic>
          ? (existingDoc.data() as Map<String, dynamic>)
          : <String, dynamic>{};

      final existingAttempts = existingData['attempts'];
      if (existingAttempts is int) {
        currentAttempts = existingAttempts + 1;
      }

      final cleanName = contactName.trim().isNotEmpty ? contactName.trim() : phoneNumber;
      final effectiveCode = existingData['connectCode']?.toString().isNotEmpty == true
          ? existingData['connectCode'].toString()
          : connectCode;

      final payload = {
        'id': docId,
        'name': cleanName.isNotEmpty && cleanName != phoneNumber ? cleanName : (existingData['name'] ?? cleanName),
        'phoneNumber': phoneNumber,
        'phone': phoneNumber, // Ensure compatibility with Web CRM
        'status': status,
        'tags': tags.isNotEmpty ? tags : (existingData['tags'] ?? []),
        'notes': notes.isNotEmpty ? notes : (existingData['notes'] ?? ''),
        'reminderDate': reminderDate?.millisecondsSinceEpoch ?? existingData['reminderDate'],
        'assignedTo': existingData['assignedTo'] ?? (userName.isNotEmpty ? userName : 'Telecaller'),
        'assignedToPhone': existingData['assignedToPhone'] ?? userPhone,
        'companyName': companyName.isNotEmpty ? companyName : (existingData['companyName'] ?? ''),
        'connectCode': effectiveCode,
        'lastCallTime': DateTime.now().toIso8601String(),
        'lastCallType': callType,
        'lastCallDuration': callDuration,
        'attempts': currentAttempts,
        'isTrashed': false,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      await docRef.set(payload, SetOptions(merge: true));

      // Append call history item in sub-collection
      try {
        await docRef.collection('call_activities').add({
          'timestamp': DateTime.now().toIso8601String(),
          'callType': callType,
          'durationSeconds': callDuration,
          'callerName': userName,
          'callerPhone': userPhone,
          'status': status,
          'notes': notes,
        });
      } catch (_) {}

      // Save local note in CallLogService if available
      try {
        await PrefsService.setCallNote(phoneNumber, notes);
      } catch (_) {}

      debugPrint('✅ [MobileLeadService] Lead successfully saved to Firestore: $docId ($status)');
      return true;
    } catch (e) {
      debugPrint('❌ [MobileLeadService] Error saving lead to Firestore: $e');
      return false;
    }
  }

  /// Real-time stream of leads assigned to this employee / organization
  /// Strict Role Restriction: Regular department employees ONLY see leads assigned to them.
  /// Department Head / Admin sees all department leads.
  static Stream<List<MobileLeadModel>> streamMyLeads() {
    final user = SessionManager.currentUser;
    final code = user?.connectCode.isNotEmpty == true ? user!.connectCode : PrefsService.connectCode;

    if (code.isEmpty) {
      return Stream.value(<MobileLeadModel>[]);
    }

    final userPhone = user?.phone.isNotEmpty == true ? user!.phone : PrefsService.userPhone;
    final userName = user?.name.isNotEmpty == true ? user!.name : PrefsService.userName;
    final userRole = (user?.role ?? '').toLowerCase();

    final isManager = userRole.contains('head') ||
                      userRole.contains('admin') ||
                      userRole.contains('super') ||
                      userRole.contains('lead') ||
                      userRole.contains('client');

    final cleanCode = code.replaceAll('-', '');
    final codes = {code, cleanCode}.toList();
    final cleanUserPhone = normalizePhone(userPhone);
    final cleanUserName = userName.trim().toLowerCase();

    return _firestore
        .collection('leads')
        .where('connectCode', whereIn: codes)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => MobileLeadModel.fromFirestore(doc))
          .where((l) {
            if (l.isTrashed) return false;

            // Department Heads & Admins see all leads of the department
            if (isManager) return true;

            // Employees only see leads explicitly assigned to them by the Dept Head:
            final leadPhone = normalizePhone(l.assignedToPhone);
            if (leadPhone.isNotEmpty && cleanUserPhone.isNotEmpty) {
              return leadPhone == cleanUserPhone;
            }

            final leadAssignee = l.assignedTo.trim().toLowerCase();
            if (leadAssignee.isNotEmpty &&
                leadAssignee != 'unassigned' &&
                leadAssignee != '-' &&
                leadAssignee != 'telecaller' &&
                leadAssignee != 'agent' &&
                cleanUserName.isNotEmpty) {
              return leadAssignee == cleanUserName;
            }

            // Unassigned leads (allocated to department by Super Admin, but not yet assigned to an employee by Dept Head) are hidden
            return false;
          })
          .toList();
    }).handleError((error) {
      debugPrint('⚠️ [MobileLeadService] Stream error (e.g. offline/rules): $error');
      return <MobileLeadModel>[];
    });
  }
}
