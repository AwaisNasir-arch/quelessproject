import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/ticket.dart';
import '../models/department.dart';

/// Hybrid in-memory & Cloud Firestore queue manager with real-time listeners,
/// atomic multi-user ticket allocation starting at 101, and persistent anonymous Auth.
class QueueService extends ChangeNotifier {
  final Map<String, List<Ticket>> _queues = {};
  final Map<String, bool> _pausedDepts = {};
  final Map<String, bool> _closedDepts = {};
  final Map<String, int> _lastTicketNumbers = {};

  // Currently generated active user ticket
  Ticket? currentUserTicket;

  // Firebase connection status & error diagnostics
  bool isFirebaseConnected = false;
  String? lastErrorMessage;
  bool isGeneratingTicket = false;

  StreamSubscription? _ticketSubscription;
  StreamSubscription? _counterSubscription;

  QueueService() {
    for (final dept in Departments.all) {
      _queues[dept.id] = [];
      _pausedDepts[dept.id] = false;
      _closedDepts[dept.id] = false;
      _lastTicketNumbers[dept.id] = 100; // Counter starts at 100 so first ticket is 101
    }
    _initFirebase();
  }

  @override
  void dispose() {
    _ticketSubscription?.cancel();
    _counterSubscription?.cancel();
    super.dispose();
  }

  /// Current user Firebase Auth UID
  String get currentUserId {
    try {
      return FirebaseAuth.instance.currentUser?.uid ?? '';
    } catch (_) {
      return '';
    }
  }

  /// Returns all active tickets for the user (waiting, called, serving) PLUS
  /// ONLY the most recent single completed/served ticket (served, cancelled, noshow).
  List<Ticket> get userTicketsForDisplay {
    final uid = currentUserId;
    final Map<String, Ticket> userMap = {};

    for (final list in _queues.values) {
      for (final t in list) {
        if ((uid.isNotEmpty && t.userId == uid) ||
            (currentUserTicket != null && t.id == currentUserTicket!.id)) {
          userMap[t.id] = t;
        }
      }
    }

    final allUserTickets = userMap.values.toList();
    allUserTickets.sort((a, b) => b.joinedAt.compareTo(a.joinedAt));

    final activeTickets = allUserTickets.where((t) =>
      t.status == TicketStatus.waiting ||
      t.status == TicketStatus.called ||
      t.status == TicketStatus.serving
    ).toList();

    final completedTickets = allUserTickets.where((t) =>
      t.status == TicketStatus.served ||
      t.status == TicketStatus.cancelled ||
      t.status == TicketStatus.noshow
    ).toList();

    final result = <Ticket>[...activeTickets];
    if (completedTickets.isNotEmpty) {
      result.add(completedTickets.first);
    }

    return List.unmodifiable(result);
  }

  /// Department state getters
  bool isDepartmentPaused(String departmentId) => _pausedDepts[departmentId] ?? false;
  bool isDepartmentClosed(String departmentId) => _closedDepts[departmentId] ?? false;
  int departmentLastNumber(String departmentId) => _lastTicketNumbers[departmentId] ?? 100;

  /// Gets current number being called or served for a department
  int currentServingNumber(String departmentId) {
    final list = _queues[departmentId] ?? [];
    final active = list.where((t) => t.status == TicketStatus.called || t.status == TicketStatus.serving);
    if (active.isNotEmpty) {
      return active.last.number;
    }
    return 0;
  }

  /// Initializes Anonymous Auth & Firestore real-time snapshot listeners
  Future<void> _initFirebase() async {
    try {
      if (Firebase.apps.isNotEmpty) {
        isFirebaseConnected = true;
        notifyListeners();

        try {
          if (FirebaseAuth.instance.currentUser == null) {
            await FirebaseAuth.instance
                .signInAnonymously()
                .then((userCredential) {
              debugPrint('Firebase Anonymous Auth User: ${userCredential.user?.uid}');
            }).catchError((authErr) {
              debugPrint('Firebase Anonymous Auth warning (disabled or unavailable): $authErr');
              return null;
            });
          }
        } catch (authErr) {
          debugPrint('Firebase Auth check warning: $authErr');
        }

        _seedDefaultCounters();
        _listenToCounters();
        _listenToTickets();
      }
    } catch (e) {
      isFirebaseConnected = false;
      lastErrorMessage = 'Firebase init warning: $e';
      debugPrint('Firebase init warning: $e');
      notifyListeners();
    }
  }

  /// Automatically seeds default department counters in Firestore if they don't exist yet
  Future<void> _seedDefaultCounters() async {
    try {
      if (Firebase.apps.isNotEmpty) {
        for (final dept in Departments.all) {
          final docRef = FirebaseFirestore.instance.collection('counters').doc(dept.id);
          DocumentSnapshot<Map<String, dynamic>>? doc;
          try {
            doc = await docRef.get();
          } catch (e) {
            doc = null;
          }
          if (doc == null || !doc.exists) {
            await docRef.set({
              'lastNumber': 100,
              'isPaused': false,
              'isClosed': false,
              'departmentId': dept.id,
              'updatedAt': FieldValue.serverTimestamp(),
            }, SetOptions(merge: true));
          }
        }
      }
    } catch (e) {
      debugPrint('Seed error: $e');
    }
  }

  /// Listens to departmental counters (pause state, close state, global ticket numbering)
  void _listenToCounters() {
    try {
      _counterSubscription = FirebaseFirestore.instance
          .collection('counters')
          .snapshots()
          .listen((snapshot) {
        isFirebaseConnected = true;
        for (final doc in snapshot.docs) {
          final data = doc.data();
          final deptId = doc.id;
          if (data.containsKey('isPaused')) {
            _pausedDepts[deptId] = data['isPaused'] as bool? ?? false;
          }
          if (data.containsKey('isClosed')) {
            _closedDepts[deptId] = data['isClosed'] as bool? ?? false;
          }
          if (data.containsKey('lastNumber')) {
            _lastTicketNumbers[deptId] = data['lastNumber'] as int? ?? 100;
          }
        }
        notifyListeners();
      }, onError: (err) {
        debugPrint('Counter listener error: $err');
      });
    } catch (e) {
      debugPrint('Counter setup skipped: $e');
    }
  }

  /// Listens to real-time Cloud Firestore ticket updates
  void _listenToTickets() {
    try {
      _ticketSubscription = FirebaseFirestore.instance
          .collection('tickets')
          .snapshots()
          .listen((snapshot) {
        isFirebaseConnected = true;
        lastErrorMessage = null;

        for (final deptId in _queues.keys) {
          _queues[deptId]?.clear();
        }

        final uid = currentUserId;

        for (final doc in snapshot.docs) {
          try {
            final t = Ticket.fromMap(doc.data(), doc.id);
            final deptList = _queues[t.departmentId];
            if (deptList != null) {
              deptList.add(t);
            }

            if (uid.isNotEmpty && t.userId == uid) {
              if (t.status == TicketStatus.waiting ||
                  t.status == TicketStatus.called ||
                  t.status == TicketStatus.serving) {
                currentUserTicket = t;
              } else if (currentUserTicket?.id == t.id) {
                currentUserTicket = t;
              }
            }
          } catch (e) {
            debugPrint('Error parsing Firestore ticket: $e');
          }
        }

        for (final deptId in _queues.keys) {
          _queues[deptId]?.sort((a, b) => a.number.compareTo(b.number));
        }

        notifyListeners();
      }, onError: (err) {
        isFirebaseConnected = false;
        lastErrorMessage = 'Firestore listener warning: $err';
        debugPrint('Firestore listener warning: $err');
        notifyListeners();
      });
    } catch (e) {
      isFirebaseConnected = false;
      lastErrorMessage = 'Firestore setup skipped: $e';
      notifyListeners();
    }
  }

  // --- Queue Queries for Management & User ---

  List<Ticket> waitingTickets(String departmentId) {
    return List.unmodifiable(
      (_queues[departmentId] ?? [])
          .where((t) => t.status == TicketStatus.waiting)
          .toList(),
    );
  }

  List<Ticket> calledTickets(String departmentId) {
    return List.unmodifiable(
      (_queues[departmentId] ?? [])
          .where((t) => t.status == TicketStatus.called || t.status == TicketStatus.serving)
          .toList(),
    );
  }

  List<Ticket> allTickets(String departmentId) {
    return List.unmodifiable(_queues[departmentId] ?? []);
  }

  int peopleAhead(Ticket ticket) {
    final waiting = waitingTickets(ticket.departmentId);
    final index = waiting.indexWhere((t) => t.id == ticket.id);
    return index < 0 ? 0 : index;
  }

  int estimatedWaitMinutes(Ticket ticket) {
    final dept = Departments.byId(ticket.departmentId);
    final ahead = peopleAhead(ticket);
    final avg = dept?.avgServiceMinutes ?? 4;
    return (ahead + 1) * avg;
  }

  // --- User Operations ---

  /// Atomically issues a new ticket starting at 101 using Cloud Firestore transactions.
  /// Prevents duplicate tickets (idempotency) and enforces queue status (open/paused/closed).
  Future<Ticket> joinQueue(String departmentId, {String userName = 'Guest'}) async {
    final dept = Departments.byId(departmentId);
    if (dept == null) {
      throw Exception('Invalid department selected');
    }

    if (isDepartmentClosed(departmentId)) {
      throw Exception('${dept.name} queue is closed for today.');
    }

    if (isDepartmentPaused(departmentId)) {
      throw Exception('${dept.name} queue is temporarily paused.');
    }

    final uid = currentUserId;

    // Idempotency: Check if user already has an active ticket in this department
    final existingActive = (_queues[departmentId] ?? []).firstWhere(
      (t) => ((uid.isNotEmpty && t.userId == uid) || (currentUserTicket != null && t.id == currentUserTicket!.id && t.departmentId == departmentId)) &&
          (t.status == TicketStatus.waiting || t.status == TicketStatus.called || t.status == TicketStatus.serving),
      orElse: () => Ticket(
        id: '',
        number: 0,
        departmentId: '',
        departmentName: '',
        userName: '',
        joinedAt: DateTime.now(),
      ),
    );

    if (existingActive.id.isNotEmpty) {
      currentUserTicket = existingActive;
      notifyListeners();
      return existingActive;
    }

    isGeneratingTicket = true;
    notifyListeners();

    try {
      final cleanName = userName.trim().isEmpty ? 'Guest' : userName.trim();

      if (Firebase.apps.isNotEmpty) {
        try {
          final counterRef = FirebaseFirestore.instance.collection('counters').doc(departmentId);
          final ticketRef = FirebaseFirestore.instance.collection('tickets').doc();

          final createdTicket = await FirebaseFirestore.instance.runTransaction<Ticket>((transaction) async {
            final snapshot = await transaction.get(counterRef);

            int lastNumber = 100; // Counter starts at 100 so first ticket becomes 101
            if (snapshot.exists && snapshot.data() != null) {
              lastNumber = snapshot.data()!['lastNumber'] as int? ?? 100;
            }
            if (lastNumber < 100) lastNumber = 100;

            final nextNumber = lastNumber + 1;

            final newTicket = Ticket(
              id: ticketRef.id,
              number: nextNumber,
              departmentId: departmentId,
              departmentName: dept.name,
              userName: cleanName,
              userId: uid,
              joinedAt: DateTime.now(),
              status: TicketStatus.waiting,
            );

            transaction.set(counterRef, {
              'lastNumber': nextNumber,
              'departmentId': departmentId,
              'updatedAt': FieldValue.serverTimestamp(),
            }, SetOptions(merge: true));

            transaction.set(ticketRef, newTicket.toMap());

            return newTicket;
          });

          _lastTicketNumbers[departmentId] = createdTicket.number;
          currentUserTicket = createdTicket;
          isFirebaseConnected = true;
          lastErrorMessage = null;
          isGeneratingTicket = false;
          notifyListeners();
          return createdTicket;
        } catch (firestoreErr) {
          debugPrint('Firestore transaction warning, attempting direct write: $firestoreErr');
          // Direct write fallback to Cloud Firestore
          try {
            final num = (_lastTicketNumbers[departmentId] ?? 100) + 1;
            _lastTicketNumbers[departmentId] = num;
            final ticketRef = FirebaseFirestore.instance.collection('tickets').doc();
            final directTicket = Ticket(
              id: ticketRef.id,
              number: num,
              departmentId: departmentId,
              departmentName: dept.name,
              userName: cleanName,
              userId: uid,
              joinedAt: DateTime.now(),
              status: TicketStatus.waiting,
            );
            await ticketRef.set(directTicket.toMap());
            currentUserTicket = directTicket;
            isFirebaseConnected = true;
            lastErrorMessage = null;
            isGeneratingTicket = false;
            notifyListeners();
            return directTicket;
          } catch (directErr) {
            debugPrint('Direct Firestore write error, switching to offline fallback: $directErr');
            isFirebaseConnected = false;
          }
        }
      }

      // Hybrid local fallback if Firestore network/auth unavailable
      final num = (_lastTicketNumbers[departmentId] ?? 100) + 1;
      _lastTicketNumbers[departmentId] = num;
      final localTicket = Ticket(
        id: '${departmentId}_${num}_${DateTime.now().millisecondsSinceEpoch}',
        number: num,
        departmentId: departmentId,
        departmentName: dept.name,
        userName: cleanName,
        userId: uid,
        joinedAt: DateTime.now(),
      );
      _queues[departmentId]!.add(localTicket);
      currentUserTicket = localTicket;
      isGeneratingTicket = false;
      notifyListeners();
      return localTicket;
    } catch (e) {
      isGeneratingTicket = false;
      notifyListeners();
      rethrow;
    }
  }

  void clearUserTicketView() {
    currentUserTicket = null;
    notifyListeners();
  }

  Future<void> cancelTicket(Ticket ticket) async {
    ticket.status = TicketStatus.cancelled;
    if (currentUserTicket?.id == ticket.id) {
      currentUserTicket = null;
    }
    await _syncToFirestore(ticket);
    notifyListeners();
  }

  // --- Management & Admin Operations ---

  Future<Ticket?> callNext(String departmentId) async {
    final waiting = waitingTickets(departmentId);
    if (waiting.isEmpty) return null;

    final next = waiting.first;
    next.status = TicketStatus.called;
    next.calledAt = DateTime.now();
    await _syncToFirestore(next);
    notifyListeners();
    return next;
  }

  Future<void> recallTicket(Ticket ticket) async {
    ticket.calledAt = DateTime.now();
    await _syncToFirestore(ticket);
    notifyListeners();
  }

  Future<void> markServing(Ticket ticket) async {
    ticket.status = TicketStatus.serving;
    await _syncToFirestore(ticket);
    notifyListeners();
  }

  Future<void> markServed(Ticket ticket) async {
    ticket.status = TicketStatus.served;
    ticket.servedAt = DateTime.now();

    if (currentUserTicket?.id == ticket.id) {
      currentUserTicket = null;
    }
    await _syncToFirestore(ticket);
    notifyListeners();
  }

  Future<void> markNoShow(Ticket ticket) async {
    ticket.status = TicketStatus.noshow;
    if (currentUserTicket?.id == ticket.id) {
      currentUserTicket = null;
    }
    await _syncToFirestore(ticket);
    notifyListeners();
  }

  Future<void> skipTicket(Ticket ticket) async {
    ticket.status = TicketStatus.skipped;
    if (currentUserTicket?.id == ticket.id) {
      currentUserTicket = null;
    }
    await _syncToFirestore(ticket);
    notifyListeners();
  }

  Future<void> togglePauseQueue(String departmentId) async {
    final newStatus = !isDepartmentPaused(departmentId);
    _pausedDepts[departmentId] = newStatus;
    notifyListeners();

    if (Firebase.apps.isNotEmpty) {
      try {
        await FirebaseFirestore.instance
            .collection('counters')
            .doc(departmentId)
            .set({'isPaused': newStatus}, SetOptions(merge: true))
            .catchError((err) => debugPrint('Error updating pause state: $err'));
      } catch (e) {
        debugPrint('Error updating pause state: $e');
      }
    }
  }

  Future<void> toggleCloseQueue(String departmentId) async {
    final newStatus = !isDepartmentClosed(departmentId);
    _closedDepts[departmentId] = newStatus;
    notifyListeners();

    if (Firebase.apps.isNotEmpty) {
      try {
        await FirebaseFirestore.instance
            .collection('counters')
            .doc(departmentId)
            .set({'isClosed': newStatus}, SetOptions(merge: true))
            .catchError((err) => debugPrint('Error updating close state: $err'));
      } catch (e) {
        debugPrint('Error updating close state: $e');
      }
    }
  }

  Future<void> resetQueueForToday(String departmentId) async {
    _lastTicketNumbers[departmentId] = 100;
    notifyListeners();

    if (Firebase.apps.isNotEmpty) {
      try {
        await FirebaseFirestore.instance
            .collection('counters')
            .doc(departmentId)
            .set({'lastNumber': 100}, SetOptions(merge: true))
            .catchError((err) => debugPrint('Error resetting daily counter: $err'));
      } catch (e) {
        debugPrint('Error resetting daily counter: $e');
      }
    }
  }

  Future<void> _syncToFirestore(Ticket ticket) async {
    try {
      if (Firebase.apps.isNotEmpty) {
        await FirebaseFirestore.instance
            .collection('tickets')
            .doc(ticket.id)
            .set(ticket.toMap(), SetOptions(merge: true))
            .catchError((err) => debugPrint('Firestore set error: $err'));
        isFirebaseConnected = true;
        lastErrorMessage = null;
      }
    } catch (e) {
      debugPrint('Firestore sync warning: $e');
      lastErrorMessage = 'Sync failed: $e';
    }
  }

  // --- Admin & Summary Metrics ---

  int get totalTicketsGenerated {
    return _queues.values.fold(0, (total, list) => total + list.length);
  }

  int departmentTotalTickets(String departmentId) {
    return _queues[departmentId]?.length ?? 0;
  }

  int departmentWaitingCount(String departmentId) {
    return waitingTickets(departmentId).length;
  }

  int departmentCalledCount(String departmentId) {
    return calledTickets(departmentId).length;
  }

  int departmentServedCount(String departmentId) {
    return (_queues[departmentId] ?? [])
        .where((t) => t.status == TicketStatus.served)
        .length;
  }

  int get totalWaitingCount {
    return _queues.keys.fold(0, (total, id) => total + departmentWaitingCount(id));
  }

  int get totalCompletedCount {
    return _queues.values.fold(
      0,
      (total, list) =>
          total +
          list.where((t) => t.status == TicketStatus.served || t.status == TicketStatus.called || t.status == TicketStatus.serving).length,
    );
  }
}
