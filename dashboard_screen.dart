import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../providers/auth_provider.dart';
import '../config/theme.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  DashboardData? _data;
  bool _loading = true;
  String? _error;
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final data = await ApiService.getDashboard();
      setState(() { _data = data; _loading = false; });
    } on ApiException catch (e) {
      setState(() { _error = e.message; _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Hello, ${user?.name.split(' ').first ?? 'there'} 👋',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            Text(user?.globalRole == 'admin' ? 'Admin' : 'Member',
                style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
          ],
        ),
        actions: [
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await context.read<AuthProvider>().logout();
            },
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _ErrorView(error: _error!, onRetry: _load)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _StatsRow(data: _data!),
                        const SizedBox(height: 24),
                        if (_data!.overdueTasks.isNotEmpty) ...[
                          _SectionHeader(
                            title: '🔴 Overdue Tasks',
                            count: _data!.overdueTasks.length,
                          ),
                          const SizedBox(height: 12),
                          ..._data!.overdueTasks.map((t) => _TaskCard(task: t, isOverdue: true)),
                          const SizedBox(height: 24),
                        ],
                        _SectionHeader(title: '🕐 Recent Activity', count: _data!.recentTasks.length),
                        const SizedBox(height: 12),
                        if (_data!.recentTasks.isEmpty)
                          const _EmptyState(message: 'No tasks yet. Create one in your project!')
                        else
                          ..._data!.recentTasks.map((t) => _TaskCard(task: t)),
                      ],
                    ),
                  ),
                ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (i) {
          if (i == 1) Navigator.pushNamed(context, '/projects');
          setState(() => _selectedIndex = i);
        },
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: 'Dashboard'),
          NavigationDestination(icon: Icon(Icons.folder_outlined), selectedIcon: Icon(Icons.folder), label: 'Projects'),
        ],
      ),
    );
  }
}

class _StatsRow extends StatelessWidget {
  final DashboardData data;
  const _StatsRow({required this.data});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(child: _StatCard(label: 'Projects', value: '${data.totalProjects}', icon: Icons.folder, color: AppTheme.primary)),
            const SizedBox(width: 12),
            Expanded(child: _StatCard(label: 'Total Tasks', value: '${data.totalTasks}', icon: Icons.task, color: AppTheme.secondary)),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: _StatCard(label: 'To Do', value: '${data.todoTasks}', icon: Icons.circle_outlined, color: AppTheme.todoColor)),
            const SizedBox(width: 12),
            Expanded(child: _StatCard(label: 'In Progress', value: '${data.inProgressTasks}', icon: Icons.timelapse, color: AppTheme.inProgressColor)),
            const SizedBox(width: 12),
            Expanded(child: _StatCard(label: 'Done', value: '${data.doneTasks}', icon: Icons.check_circle, color: AppTheme.doneColor)),
          ],
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label, value;
  final IconData icon;
  final Color color;

  const _StatCard({required this.label, required this.value, required this.icon, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 8),
          Text(value, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: color)),
          Text(label, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final int count;
  const _SectionHeader({required this.title, required this.count});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(color: AppTheme.primary.withOpacity(0.1), borderRadius: BorderRadius.circular(20)),
          child: Text('$count', style: const TextStyle(fontSize: 12, color: AppTheme.primary, fontWeight: FontWeight.w600)),
        ),
      ],
    );
  }
}

class _TaskCard extends StatelessWidget {
  final Task task;
  final bool isOverdue;
  const _TaskCard({required this.task, this.isOverdue = false});

  @override
  Widget build(BuildContext context) {
    final statusColor = isOverdue ? AppTheme.overdueColor : AppTheme.statusColor(task.status.value);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Container(
          width: 4, height: 40,
          decoration: BoxDecoration(color: statusColor, borderRadius: BorderRadius.circular(4)),
        ),
        title: Text(task.title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (task.projectName != null)
              Text(task.projectName!, style: const TextStyle(fontSize: 12, color: AppTheme.primary)),
            Row(
              children: [
                if (task.assignedToName != null) ...[
                  const Icon(Icons.person_outline, size: 12, color: AppTheme.textSecondary),
                  const SizedBox(width: 4),
                  Text(task.assignedToName!, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
                  const SizedBox(width: 12),
                ],
                if (task.dueDate != null) ...[
                  Icon(Icons.calendar_today, size: 12, color: isOverdue ? AppTheme.danger : AppTheme.textSecondary),
                  const SizedBox(width: 4),
                  Text(
                    DateFormat('MMM d').format(task.dueDate!),
                    style: TextStyle(fontSize: 12, color: isOverdue ? AppTheme.danger : AppTheme.textSecondary),
                  ),
                ],
              ],
            ),
          ],
        ),
        trailing: _StatusBadge(status: isOverdue ? 'overdue' : task.status.value),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String status;
  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    final color = status == 'overdue' ? AppTheme.overdueColor : AppTheme.statusColor(status);
    final label = status == 'overdue' ? 'Overdue' : AppTheme.statusLabel(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Text(label, style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w600)),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final String message;
  const _EmptyState({required this.message});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          children: [
            const Icon(Icons.inbox, size: 48, color: AppTheme.textSecondary),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.textSecondary)),
          ],
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String error;
  final VoidCallback onRetry;
  const _ErrorView({required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.error_outline, size: 48, color: AppTheme.danger),
          const SizedBox(height: 12),
          Text(error, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          ElevatedButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}
