enum TicketStatus { waiting, called, serving, served, skipped, cancelled, noshow }

class Ticket {
  final String id;
  final int number;
  final String departmentId;
  final String departmentName;
  final String userName;
  final String userId;
  final DateTime joinedAt;
  TicketStatus status;
  DateTime? calledAt;
  DateTime? servedAt;

  Ticket({
    required this.id,
    required this.number,
    required this.departmentId,
    required this.departmentName,
    required this.userName,
    this.userId = '',
    required this.joinedAt,
    this.status = TicketStatus.waiting,
    this.calledAt,
    this.servedAt,
  });

  /// Department ticket code prefix (e.g. C-101 for Café, A-101 for Admin Office)
  String get ticketCode {
    final prefix = departmentId == 'cafe' ? 'C' : 'A';
    final numStr = number.toString().padLeft(3, '0');
    return '$prefix-$numStr';
  }

  /// Calculates elapsed wait time since the ticket was generated.
  /// If called or served, calculates total time spent waiting before service.
  Duration get currentWaitDuration {
    final end = servedAt ?? calledAt ?? DateTime.now();
    return end.difference(joinedAt);
  }

  /// Formatted elapsed time in MM:SS string format.
  String get formattedWaitTime {
    final dur = currentWaitDuration;
    final minutes = dur.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = dur.inSeconds.remainder(60).toString().padLeft(2, '0');
    final hours = dur.inHours > 0 ? '${dur.inHours}:' : '';
    return '$hours$minutes:$seconds';
  }

  /// Converts ticket instance to map for Firebase Firestore storage
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'number': number,
      'departmentId': departmentId,
      'departmentName': departmentName,
      'userName': userName,
      'userId': userId,
      'joinedAt': joinedAt.toIso8601String(),
      'status': status.name,
      'calledAt': calledAt?.toIso8601String(),
      'servedAt': servedAt?.toIso8601String(),
    };
  }

  /// Factory constructor to create a Ticket from Firebase Firestore map
  factory Ticket.fromMap(Map<String, dynamic> map, [String? docId]) {
    DateTime parseDate(dynamic val) {
      if (val == null) return DateTime.now();
      if (val is String) return DateTime.tryParse(val) ?? DateTime.now();
      if (val is int) return DateTime.fromMillisecondsSinceEpoch(val);
      try {
        return (val as dynamic).toDate();
      } catch (_) {
        return DateTime.now();
      }
    }

    return Ticket(
      id: docId ?? map['id'] ?? '',
      number: map['number'] as int? ?? 101,
      departmentId: map['departmentId'] as String? ?? 'cafe',
      departmentName: map['departmentName'] as String? ?? 'Café',
      userName: map['userName'] as String? ?? 'Guest',
      userId: map['userId'] as String? ?? '',
      joinedAt: parseDate(map['joinedAt']),
      status: TicketStatus.values.firstWhere(
        (e) => e.name == map['status'],
        orElse: () => TicketStatus.waiting,
      ),
      calledAt: map['calledAt'] != null ? parseDate(map['calledAt']) : null,
      servedAt: map['servedAt'] != null ? parseDate(map['servedAt']) : null,
    );
  }
}
