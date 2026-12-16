import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/department.dart';
import '../models/ticket.dart';
import '../services/queue_service.dart';
import '../widgets/live_wait_timer.dart';
import 'login_screen.dart';

class UserHomeScreen extends StatefulWidget {
  const UserHomeScreen({super.key});

  @override
  State<UserHomeScreen> createState() => _UserHomeScreenState();
}

class _UserHomeScreenState extends State<UserHomeScreen> {
  int _selectedIndex = 0; // 0: Get Ticket (Homepage), 1: My Tickets Modal

  void _openMyTicketsWindow() {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => const _MyTicketsModalWindow(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<QueueService>(
      builder: (context, queue, _) {
        final displayTickets = queue.userTicketsForDisplay;
        final activeTickets = displayTickets.where(
          (t) =>
              t.status == TicketStatus.waiting ||
              t.status == TicketStatus.called ||
              t.status == TicketStatus.serving,
        ).toList();
        final hasActive = activeTickets.isNotEmpty;

        return Scaffold(
          appBar: AppBar(
            title: const Text('QueueLess – User Portal'),
            centerTitle: true,
            elevation: 0,
            leading: IconButton(
              icon: const Icon(Icons.home_outlined),
              tooltip: 'Return to Portal Selection',
              onPressed: () {
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const LoginScreen()),
                  (route) => false,
                );
              },
            ),
            actions: [
              TextButton.icon(
                onPressed: _openMyTicketsWindow,
                icon: Badge(
                  isLabelVisible: hasActive,
                  label: Text('${activeTickets.length}'),
                  child: const Icon(
                    Icons.confirmation_number_rounded,
                    color: Colors.amberAccent,
                    size: 20,
                  ),
                ),
                label: Text(
                  displayTickets.isNotEmpty
                      ? 'My Tickets (${displayTickets.length})'
                      : 'My Ticket',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          body: const _SelectDepartmentView(),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _selectedIndex,
            onDestinationSelected: (idx) {
              if (idx == 1) {
                setState(() => _selectedIndex = 0);
                _openMyTicketsWindow();
              } else {
                setState(() => _selectedIndex = 0);
              }
            },
            destinations: [
              const NavigationDestination(
                icon: Icon(Icons.storefront_outlined),
                selectedIcon: Icon(Icons.storefront_rounded),
                label: 'Get Ticket',
              ),
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: hasActive,
                  label: Text('${activeTickets.length}'),
                  child: const Icon(Icons.confirmation_number_outlined),
                ),
                selectedIcon: Badge(
                  isLabelVisible: hasActive,
                  label: Text('${activeTickets.length}'),
                  child: const Icon(Icons.confirmation_number_rounded),
                ),
                label: 'My Ticket',
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Department Selection View - Enter user name & select department to obtain ticket
class _SelectDepartmentView extends StatefulWidget {
  const _SelectDepartmentView();

  @override
  State<_SelectDepartmentView> createState() => _SelectDepartmentViewState();
}

class _SelectDepartmentViewState extends State<_SelectDepartmentView> {
  final TextEditingController _nameController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _generateTicket(String departmentId) async {
    final nameInput = _nameController.text.trim();

    if (nameInput.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: Colors.white),
              SizedBox(width: 10),
              Expanded(
                child: Text('Name is required! Please enter your name first.'),
              ),
            ],
          ),
          backgroundColor: Colors.red.shade700,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      );
      return;
    }

    final service = context.read<QueueService>();

    try {
      final newTicket = await service.joinQueue(departmentId, userName: nameInput);
      _nameController.clear();

      final isCafe = departmentId == Departments.cafeId;
      final cardColor = isCafe ? Colors.amber.shade700 : Colors.indigo.shade600;

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle, color: Colors.white),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Ticket ${newTicket.ticketCode} issued for ${newTicket.userName}!',
                  ),
                ),
              ],
            ),
            backgroundColor: cardColor,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        );

        // Open My Tickets modal window centered on screen
        showDialog(
          context: context,
          builder: (ctx) => const _MyTicketsModalWindow(),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception: ', '')),
            backgroundColor: Colors.red.shade700,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final queue = context.watch<QueueService>();

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const SizedBox(height: 8),
        Text(
          'Get Your Ticket',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
        const SizedBox(height: 6),
        Text(
          'Enter user name below and select a department to join the queue.',
          style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
        ),
        const SizedBox(height: 20),

        // Name Bar Input Field
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade300),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.badge_outlined,
                      size: 20, color: Theme.of(context).colorScheme.primary),
                  const SizedBox(width: 8),
                  const Text(
                    'User Name',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Text(
                    '*',
                    style: TextStyle(
                      color: Colors.red,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _nameController,
                decoration: InputDecoration(
                  hintText: 'Enter full name (Required)',
                  prefixIcon: const Icon(Icons.person_outline),
                  filled: true,
                  fillColor: Colors.grey.shade50,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 24),

        Text(
          'Select Department',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: Colors.grey.shade800,
          ),
        ),
        const SizedBox(height: 12),

        // Display departments: Café and Administration Office
        ...Departments.all.map((dept) {
          final isCafe = dept.id == Departments.cafeId;
          final waiting = queue.departmentWaitingCount(dept.id);
          final isPaused = queue.isDepartmentPaused(dept.id);
          final isClosed = queue.isDepartmentClosed(dept.id);
          final cardColor = isClosed
              ? Colors.grey
              : (isCafe ? Colors.amber.shade700 : Colors.indigo.shade600);

          return AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            margin: const EdgeInsets.only(bottom: 16),
            child: Card(
              elevation: isClosed ? 1 : 3,
              color: isClosed ? Colors.grey.shade100 : Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: InkWell(
                onTap: (isClosed || isPaused || queue.isGeneratingTicket)
                    ? null
                    : () => _generateTicket(dept.id),
                borderRadius: BorderRadius.circular(16),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: cardColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          isCafe
                              ? Icons.local_cafe_rounded
                              : Icons.account_balance_rounded,
                          color: cardColor,
                          size: 32,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  dept.name,
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: isClosed ? Colors.grey.shade600 : Colors.black87,
                                  ),
                                ),
                                if (isPaused) ...[
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: Colors.orange.shade100,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      'PAUSED',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.orange.shade900,
                                      ),
                                    ),
                                  ),
                                ],
                                if (isClosed) ...[
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: Colors.red.shade100,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      'CLOSED',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.red.shade900,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              dept.description,
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Icon(Icons.people_alt_outlined,
                                    size: 14, color: Colors.grey.shade600),
                                const SizedBox(width: 4),
                                Text(
                                  '$waiting in queue',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.grey.shade700,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Icon(Icons.access_time_rounded,
                                    size: 14, color: Colors.grey.shade600),
                                const SizedBox(width: 4),
                                Text(
                                  '~${dept.avgServiceMinutes} min/person',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.arrow_forward_ios_rounded,
                          size: 18, color: Colors.grey.shade400),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
      ],
    );
  }
}

/// Centered Modal Window displaying all active tickets + last served ticket
class _MyTicketsModalWindow extends StatelessWidget {
  const _MyTicketsModalWindow();

  @override
  Widget build(BuildContext context) {
    final queue = context.watch<QueueService>();
    final tickets = queue.userTicketsForDisplay;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480, maxHeight: 620),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E3A8A).withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.confirmation_number_rounded,
                      color: Color(0xFF1E3A8A),
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'My Tickets',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'All active tickets & last completed ticket',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(height: 1),
              const SizedBox(height: 12),

              // Tickets List or Empty State
              Expanded(
                child: tickets.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.confirmation_number_outlined,
                              size: 48,
                              color: Colors.grey.shade400,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'No tickets generated yet',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.grey.shade700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Select a department on the home page to get your first ticket.',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade500,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        itemCount: tickets.length,
                        itemBuilder: (ctx, index) {
                          final ticket = tickets[index];
                          return _TicketCardItem(ticket: ticket);
                        },
                      ),
              ),

              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 12),

              // Bottom Action Button: Get Another Ticket
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                  },
                  icon: const Icon(Icons.add_rounded),
                  label: const Text(
                    'Get Another Ticket',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF1E3A8A),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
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

/// Single Ticket Item in the My Tickets Modal Window
class _TicketCardItem extends StatelessWidget {
  final Ticket ticket;

  const _TicketCardItem({required this.ticket});

  @override
  Widget build(BuildContext context) {
    final queue = context.watch<QueueService>();
    final ahead = queue.peopleAhead(ticket);
    final estWait = queue.estimatedWaitMinutes(ticket);

    final isCafe = ticket.departmentId == Departments.cafeId;
    final primaryColor = isCafe ? Colors.amber.shade800 : Colors.indigo.shade700;

    final isCalled = ticket.status == TicketStatus.called;
    final isServing = ticket.status == TicketStatus.serving;
    final isWaiting = ticket.status == TicketStatus.waiting;
    final isServed = ticket.status == TicketStatus.served;

    Color statusBg;
    Color statusText;
    String statusLabel;

    if (isServing) {
      statusBg = Colors.purple.shade100;
      statusText = Colors.purple.shade900;
      statusLabel = 'SERVING';
    } else if (isCalled) {
      statusBg = Colors.green.shade100;
      statusText = Colors.green.shade900;
      statusLabel = 'CALLED';
    } else if (isServed) {
      statusBg = Colors.blue.shade100;
      statusText = Colors.blue.shade900;
      statusLabel = 'SERVED';
    } else if (ticket.status == TicketStatus.cancelled) {
      statusBg = Colors.red.shade100;
      statusText = Colors.red.shade900;
      statusLabel = 'CANCELLED';
    } else if (ticket.status == TicketStatus.noshow) {
      statusBg = Colors.orange.shade100;
      statusText = Colors.orange.shade900;
      statusLabel = 'NO-SHOW';
    } else {
      statusBg = Colors.amber.shade100;
      statusText = Colors.amber.shade900;
      statusLabel = 'WAITING';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: primaryColor.withValues(alpha: 0.3)),
        boxShadow: [
          BoxShadow(
            color: primaryColor.withValues(alpha: 0.06),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: primaryColor,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  ticket.ticketCode,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ticket.departmentName,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    Text(
                      'For: ${ticket.userName}',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: statusBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(
                    color: statusText,
                    fontWeight: FontWeight.bold,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 10),

          // Details Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (isWaiting) ...[
                Row(
                  children: [
                    const Icon(Icons.people_outline, size: 16, color: Colors.grey),
                    const SizedBox(width: 4),
                    Text(
                      'Ahead: $ahead',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
                Row(
                  children: [
                    const Icon(Icons.timelapse_rounded, size: 16, color: Colors.grey),
                    const SizedBox(width: 4),
                    Text(
                      'Est: $estWait min',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ],
              LiveWaitTimer(
                joinedAt: ticket.joinedAt,
                endTime: ticket.servedAt ?? ticket.calledAt,
                showLabel: true,
                style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
              ),
            ],
          ),

          if (isWaiting) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: Colors.red.shade700,
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(50, 30),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () {
                  showDialog(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Cancel Ticket?'),
                      content: Text(
                        'Cancel ticket ${ticket.ticketCode} for ${ticket.departmentName}?',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Keep Ticket'),
                        ),
                        FilledButton(
                          style: FilledButton.styleFrom(
                              backgroundColor: Colors.red),
                          onPressed: () {
                            context.read<QueueService>().cancelTicket(ticket);
                            Navigator.pop(ctx);
                          },
                          child: const Text('Cancel Ticket'),
                        ),
                      ],
                    ),
                  );
                },
                icon: const Icon(Icons.cancel_outlined, size: 16),
                label: const Text('Cancel Ticket', style: TextStyle(fontSize: 12)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
