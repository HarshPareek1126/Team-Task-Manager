import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../providers/auth_provider.dart';
import '../config/theme.dart';

// ─── PROJECTS LIST ────────────────────────────────────────────────────────────

class ProjectsScreen extends StatefulWidget {
  const ProjectsScreen({super.key});

  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  List<Project> _projects = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final data = await ApiService.getProjects();
      setState(() { _projects = data; _loading = false; });
    } on ApiException catch (e) {
      setState(() { _error = e.message; _loading = false; });
    }
  }

  Future<void> _showCreateDialog() async {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New Project', style: TextStyle(fontWeight: FontWeight.w700)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Project Name', hintText: 'e.g. Mobile App Redesign')),
            const SizedBox(height: 12),
            TextField(controller: descCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Description (optional)')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              if (nameCtrl.text.trim().isEmpty) return;
              Navigator.pop(ctx);
              try {
                final project = await ApiService.createProject(
                    nameCtrl.text.trim(), descCtrl.text.trim().isEmpty ? null : descCtrl.text.trim());
                setState(() => _projects.insert(0, project));
              } on ApiException catch (e) {
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(e.message), backgroundColor: AppTheme.danger));
              }
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Projects'),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => Navigator.pop(context)),
        actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showCreateDialog,
        icon: const Icon(Icons.add),
        label: const Text('New Project'),
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text(_error!), const SizedBox(height: 12), ElevatedButton(onPressed: _load, child: const Text('Retry'))]))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: _projects.isEmpty
                      ? const Center(
                          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Icon(Icons.folder_open, size: 64, color: AppTheme.textSecondary),
                          SizedBox(height: 12),
                          Text('No projects yet. Create your first one!', style: TextStyle(color: AppTheme.textSecondary)),
                        ]))
                      : ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: _projects.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 12),
                          itemBuilder: (_, i) => _ProjectCard(
                            project: _projects[i],
                            onTap: () async {
                              await Navigator.push(context, MaterialPageRoute(
                                  builder: (_) => ProjectDetailScreen(projectId: _projects[i].id)));
                              _load();
                            },
                          ),
                        ),
                ),
    );
  }
}

class _ProjectCard extends StatelessWidget {
  final Project project;
  final VoidCallback onTap;
  const _ProjectCard({required this.project, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40, height: 40,
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.folder, color: AppTheme.primary, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(project.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                        if (project.description != null)
                          Text(project.description!, maxLines: 1, overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary)),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: project.amAdmin ? AppTheme.primary.withOpacity(0.1) : Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      project.amAdmin ? 'Admin' : 'Member',
                      style: TextStyle(
                        fontSize: 11, fontWeight: FontWeight.w600,
                        color: project.amAdmin ? AppTheme.primary : AppTheme.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  _InfoChip(icon: Icons.task_alt, label: '${project.taskCount} tasks'),
                  const SizedBox(width: 12),
                  _InfoChip(icon: Icons.people_outline, label: '${project.memberCount} members'),
                  const Spacer(),
                  Text(
                    DateFormat('MMM d, y').format(project.createdAt),
                    style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;
  const _InfoChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      Icon(icon, size: 14, color: AppTheme.textSecondary),
      const SizedBox(width: 4),
      Text(label, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
    ]);
  }
}

// ─── PROJECT DETAIL ───────────────────────────────────────────────────────────

class ProjectDetailScreen extends StatefulWidget {
  final int projectId;
  const ProjectDetailScreen({super.key, required this.projectId});

  @override
  State<ProjectDetailScreen> createState() => _ProjectDetailScreenState();
}

class _ProjectDetailScreenState extends State<ProjectDetailScreen>
    with SingleTickerProviderStateMixin {
  Project? _project;
  List<Task> _tasks = [];
  bool _loading = true;
  late TabController _tabCtrl;
  String _statusFilter = 'all';

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 4, vsync: this);
    _tabCtrl.addListener(() {
      final statuses = ['all', 'todo', 'in_progress', 'done'];
      setState(() => _statusFilter = statuses[_tabCtrl.index]);
      _loadTasks();
    });
    _load();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final project = await ApiService.getProject(widget.projectId);
      final tasks = await ApiService.getTasks(widget.projectId);
      setState(() { _project = project; _tasks = tasks; _loading = false; });
    } on ApiException catch (e) {
      setState(() => _loading = false);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: AppTheme.danger));
    }
  }

  Future<void> _loadTasks() async {
    try {
      final status = _statusFilter == 'all' ? null : _statusFilter;
      final tasks = await ApiService.getTasks(widget.projectId, status: status);
      setState(() => _tasks = tasks);
    } catch (_) {}
  }

  Future<void> _showAddTaskDialog() async {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    String status = 'todo';
    int? assignedTo;
    DateTime? dueDate;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
          padding: EdgeInsets.fromLTRB(24, 24, 24, MediaQuery.of(ctx).viewInsets.bottom + 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Create Task', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 16),
              TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Task Title *')),
              const SizedBox(height: 12),
              TextField(controller: descCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Description')),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: status,
                decoration: const InputDecoration(labelText: 'Status'),
                items: const [
                  DropdownMenuItem(value: 'todo', child: Text('To Do')),
                  DropdownMenuItem(value: 'in_progress', child: Text('In Progress')),
                  DropdownMenuItem(value: 'done', child: Text('Done')),
                ],
                onChanged: (v) => setModal(() => status = v!),
              ),
              const SizedBox(height: 12),
              if (_project != null)
                DropdownButtonFormField<int?>(
                  value: assignedTo,
                  decoration: const InputDecoration(labelText: 'Assign To'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Unassigned')),
                    ..._project!.members.map((m) => DropdownMenuItem(value: m.id, child: Text(m.name))),
                  ],
                  onChanged: (v) => setModal(() => assignedTo = v),
                ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.calendar_today, color: AppTheme.primary),
                title: Text(dueDate == null ? 'Set Due Date' : DateFormat('MMM d, y').format(dueDate!)),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: ctx,
                    initialDate: DateTime.now().add(const Duration(days: 1)),
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 365)),
                  );
                  if (picked != null) setModal(() => dueDate = picked);
                },
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async {
                    if (titleCtrl.text.trim().isEmpty) return;
                    Navigator.pop(ctx);
                    try {
                      await ApiService.createTask(
                        title: titleCtrl.text.trim(),
                        description: descCtrl.text.trim().isEmpty ? null : descCtrl.text.trim(),
                        projectId: widget.projectId,
                        assignedTo: assignedTo,
                        status: status,
                        dueDate: dueDate != null ? DateFormat('yyyy-MM-dd').format(dueDate!) : null,
                      );
                      _loadTasks();
                    } on ApiException catch (e) {
                      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(e.message), backgroundColor: AppTheme.danger));
                    }
                  },
                  child: const Text('Create Task'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showAddMemberDialog() async {
    final emailCtrl = TextEditingController();
    String role = 'member';
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Add Member'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: emailCtrl, decoration: const InputDecoration(labelText: 'Member Email')),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: role,
                items: const [
                  DropdownMenuItem(value: 'member', child: Text('Member')),
                  DropdownMenuItem(value: 'admin', child: Text('Admin')),
                ],
                onChanged: (v) => setD(() => role = v!),
                decoration: const InputDecoration(labelText: 'Role'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(ctx);
                try {
                  await ApiService.addMember(widget.projectId, emailCtrl.text.trim(), role);
                  _load();
                  if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Member added!')));
                } on ApiException catch (e) {
                  if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(e.message), backgroundColor: AppTheme.danger));
                }
              },
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _updateTaskStatus(Task task, String newStatus) async {
    try {
      await ApiService.updateTask(task.id, status: newStatus);
      _loadTasks();
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: AppTheme.danger));
    }
  }

  Future<void> _deleteTask(int taskId) async {
    try {
      await ApiService.deleteTask(taskId);
      _loadTasks();
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: AppTheme.danger));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_project?.name ?? 'Project'),
        actions: [
          if (_project?.amAdmin == true)
            IconButton(icon: const Icon(Icons.person_add), onPressed: _showAddMemberDialog),
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
        ],
        bottom: TabBar(
          controller: _tabCtrl,
          tabs: const [
            Tab(text: 'All'),
            Tab(text: 'To Do'),
            Tab(text: 'In Progress'),
            Tab(text: 'Done'),
          ],
          labelColor: AppTheme.primary,
          unselectedLabelColor: AppTheme.textSecondary,
          indicatorColor: AppTheme.primary,
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddTaskDialog,
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        child: const Icon(Icons.add),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                if (_project != null) _MembersBar(members: _project!.members),
                Expanded(
                  child: _tasks.isEmpty
                      ? const Center(
                          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Icon(Icons.task, size: 48, color: AppTheme.textSecondary),
                          SizedBox(height: 12),
                          Text('No tasks here. Add one!', style: TextStyle(color: AppTheme.textSecondary)),
                        ]))
                      : ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: _tasks.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 10),
                          itemBuilder: (_, i) => _TaskTile(
                            task: _tasks[i],
                            isAdmin: _project?.amAdmin ?? false,
                            onStatusChange: (s) => _updateTaskStatus(_tasks[i], s),
                            onDelete: () => _deleteTask(_tasks[i].id),
                          ),
                        ),
                ),
              ],
            ),
    );
  }
}

class _MembersBar extends StatelessWidget {
  final List<ProjectMember> members;
  const _MembersBar({required this.members});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          const Text('Team: ', style: TextStyle(color: AppTheme.textSecondary, fontSize: 13)),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: members.map((m) => Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Tooltip(
                    message: '${m.name} (${m.role})',
                    child: CircleAvatar(
                      radius: 16,
                      backgroundColor: m.isAdmin ? AppTheme.primary : AppTheme.secondary,
                      child: Text(m.name[0].toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                    ),
                  ),
                )).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TaskTile extends StatelessWidget {
  final Task task;
  final bool isAdmin;
  final Function(String) onStatusChange;
  final VoidCallback onDelete;

  const _TaskTile({required this.task, required this.isAdmin, required this.onStatusChange, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final statusColor = AppTheme.statusColor(task.status.value);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(task.title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                ),
                PopupMenuButton<String>(
                  onSelected: (v) {
                    if (v == 'delete') {
                      showDialog(
                        context: context,
                        builder: (_) => AlertDialog(
                          title: const Text('Delete Task?'),
                          content: Text('Delete "${task.title}"?'),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.danger),
                              onPressed: () { Navigator.pop(context); onDelete(); },
                              child: const Text('Delete'),
                            ),
                          ],
                        ),
                      );
                    } else {
                      onStatusChange(v);
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(value: 'todo', child: Text('→ To Do')),
                    const PopupMenuItem(value: 'in_progress', child: Text('→ In Progress')),
                    const PopupMenuItem(value: 'done', child: Text('→ Done')),
                    if (isAdmin) const PopupMenuDivider(),
                    if (isAdmin) const PopupMenuItem(value: 'delete', child: Text('Delete', style: TextStyle(color: AppTheme.danger))),
                  ],
                ),
              ],
            ),
            if (task.description != null) ...[
              const SizedBox(height: 4),
              Text(task.description!, style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary)),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: statusColor.withOpacity(0.3)),
                  ),
                  child: Text(AppTheme.statusLabel(task.status.value),
                      style: TextStyle(fontSize: 11, color: statusColor, fontWeight: FontWeight.w600)),
                ),
                const SizedBox(width: 10),
                if (task.assignedToName != null) ...[
                  const Icon(Icons.person_outline, size: 13, color: AppTheme.textSecondary),
                  const SizedBox(width: 4),
                  Text(task.assignedToName!, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
                ],
                const Spacer(),
                if (task.dueDate != null) ...[
                  Icon(Icons.calendar_today, size: 12, color: task.isOverdue ? AppTheme.danger : AppTheme.textSecondary),
                  const SizedBox(width: 4),
                  Text(
                    DateFormat('MMM d').format(task.dueDate!),
                    style: TextStyle(fontSize: 12, color: task.isOverdue ? AppTheme.danger : AppTheme.textSecondary, fontWeight: task.isOverdue ? FontWeight.w600 : FontWeight.normal),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
