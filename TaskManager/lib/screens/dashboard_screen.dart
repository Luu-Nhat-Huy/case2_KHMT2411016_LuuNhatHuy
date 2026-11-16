
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/task_model.dart';
import '../services/api_service.dart';
import 'notification_screen.dart';
import 'task_form_screen.dart';
import 'task_detail_screen.dart';
import 'profile_screen.dart';

class DashboardScreen extends StatefulWidget {
  final VoidCallback onLogout;

  const DashboardScreen({super.key, required this.onLogout});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final searchController = TextEditingController();

  List<TaskModel> tasks = [];
  List<TaskModel> overviewTasks = [];

  bool loading = true;
  String? loadError;

  int unreadNotificationCount = 0;

  final Set<String> busyTaskIds = {};

  String view = 'all';
  String statusFilter = 'all';
  String priorityFilter = 'all';

  String sortBy = 'createdAt';
  String order = 'desc';

  Map<String, dynamic>? user;

  static const Color blue = Color(0xFF3867F4);
  static const Color pageBackground = Color(0xFFF5F7FC);
  static const Color textDark = Color(0xFF17213A);
  static const Color textGrey = Color(0xFF8993A7);

  static const Color todoColor = Color(0xFF4F83F1);
  static const Color doingColor = Color(0xFF9271E8);
  static const Color doneColor = Color(0xFF20A779);
  static const Color overdueColor = Color(0xFFE5484D);

  @override
  void initState() {
    super.initState();
    _loadUser();
    _load();
    _loadUnreadNotifications();
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  // =====================================================
  // THÔNG BÁO
  // =====================================================

  Future<void> _loadUnreadNotifications() async {
    try {
      final count = await ApiService.getUnreadNotificationCount();

      if (!mounted) return;

      setState(() {
        unreadNotificationCount = count;
      });
    } catch (e) {
      debugPrint('Lỗi tải số thông báo: $e');
    }
  }

  // =====================================================
  // NGƯỜI DÙNG
  // =====================================================

  Future<void> _loadUser() async {
    try {
      final value = await ApiService.getProfile();

      if (!mounted) return;
      setState(() => user = value);
    } catch (_) {
      try {
        final value = await ApiService.getUser();

        if (!mounted) return;
        setState(() => user = value);
      } catch (e) {
        if (mounted) {
          _message('Không thể tải thông tin người dùng: $e', error: true);
        }
      }
    }
  }

  // =====================================================
  // TẢI DANH SÁCH
  // =====================================================

  Future<void> _load() async {
    if (!mounted) return;

    setState(() {
      loading = true;
      loadError = null;
    });

    try {
      // Danh sách công việc theo bộ lọc hiện tại.
      final rows = await ApiService.getTasks(
        search: searchController.text.trim(),
        status: statusFilter,
        priority: priorityFilter,
        sortBy: sortBy,
        order: order,
        view: view,
      );

      // Danh sách thống kê: bỏ lọc trạng thái để biểu đồ luôn
      // thể hiện đủ 4 trạng thái.
      final overviewRows = statusFilter == 'all'
          ? rows
          : await ApiService.getTasks(
        search: searchController.text.trim(),
        status: 'all',
        priority: priorityFilter,
        sortBy: sortBy,
        order: order,
        view: view,
      );

      if (!mounted) return;

      setState(() {
        tasks = rows.map((e) => TaskModel.fromJson(e)).toList();
        overviewTasks =
            overviewRows.map((e) => TaskModel.fromJson(e)).toList();
        loadError = null;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        loadError = e.toString();
      });

      debugPrint('Lỗi tải danh sách công việc: $e');
    } finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  // =====================================================
  // THÔNG BÁO KẾT QUẢ
  // =====================================================

  void _message(String text, {bool error = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
        backgroundColor:
        error ? Colors.red.shade700 : const Color(0xFF238A62),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // =====================================================
  // THÊM / SỬA CÔNG VIỆC
  // =====================================================

  Future<void> _openForm([TaskModel? task]) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => TaskFormScreen(task: task),
      ),
    );

    if (!mounted) return;

    if (changed == true) {
      await _load();

      if (mounted) {
        _message(
          task == null
              ? 'Đã thêm công việc thành công'
              : 'Đã cập nhật công việc thành công',
        );
      }
    }
  }

  // =====================================================
  // CHI TIẾT CÔNG VIỆC
  // =====================================================

  Future<void> _openDetail(TaskModel task) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TaskDetailScreen(taskId: task.id),
      ),
    );

    if (mounted) await _load();
  }

  // =====================================================
  // VAI TRÒ NGƯỜI DÙNG
  // =====================================================

  String _idOf(dynamic value) {
    if (value is Map) {
      return (value['_id'] ?? value['id'] ?? '').toString();
    }

    return value?.toString() ?? '';
  }

  bool _isOwner(TaskModel task) {
    return _idOf(task.createdBy) == _idOf(user);
  }

  bool _isAssignee(TaskModel task) {
    final currentUserId = _idOf(user);

    return _idOf(task.assignedTo) == currentUserId ||
        task.assignedUsers.any((u) => _idOf(u) == currentUserId);
  }

  // =====================================================
  // XÓA CÔNG VIỆC
  // =====================================================

  Future<void> _delete(TaskModel task) async {
    if (busyTaskIds.contains(task.id)) return;

    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa công việc?'),
        content: Text('Bạn có chắc muốn xóa "${task.title}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );

    if (yes != true || !mounted) return;

    setState(() => busyTaskIds.add(task.id));

    try {
      await ApiService.deleteTask(task.id);

      if (!mounted) return;

      _message('Đã xóa công việc thành công');
      await _load();
    } catch (e) {
      if (mounted) {
        _message('Không thể xóa công việc: $e', error: true);
      }
    } finally {
      if (mounted) {
        setState(() => busyTaskIds.remove(task.id));
      }
    }
  }

  // =====================================================
  // CẬP NHẬT TRẠNG THÁI
  // =====================================================

  Future<void> _changeStatus(TaskModel task) async {
    if (busyTaskIds.contains(task.id)) return;

    final selected = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              title: Text(
                'Cập nhật trạng thái',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            for (final item in const [
              ('todo', 'Chưa thực hiện'),
              ('in-progress', 'Đang thực hiện'),
              ('completed', 'Đã hoàn thành'),
            ])
              ListTile(
                title: Text(item.$2),
                trailing: task.status == item.$1
                    ? const Icon(Icons.check, color: blue)
                    : null,
                onTap: () => Navigator.pop(ctx, item.$1),
              ),
          ],
        ),
      ),
    );

    if (selected == null || selected == task.status || !mounted) {
      return;
    }

    setState(() => busyTaskIds.add(task.id));

    try {
      await ApiService.updateTask(task.id, {'status': selected});

      if (!mounted) return;

      _message('Đã cập nhật trạng thái thành công');
      await _load();
    } catch (e) {
      if (mounted) {
        _message('Không thể cập nhật trạng thái: $e', error: true);
      }
    } finally {
      if (mounted) {
        setState(() => busyTaskIds.remove(task.id));
      }
    }
  }

  // =====================================================
  // ĐĂNG XUẤT
  // =====================================================

  Future<void> _logout() async {
    try {
      await ApiService.clearSession();

      if (!mounted) return;
      widget.onLogout();
    } catch (e) {
      if (mounted) {
        _message('Đăng xuất thất bại: $e', error: true);
      }
    }
  }

  // =====================================================
  // HÀM HỖ TRỢ
  // =====================================================

  String _viewLabel(String value) {
    switch (value) {
      case 'created':
        return 'Tôi tạo';
      case 'responsible':
        return 'Tôi phụ trách';
      case 'shared':
        return 'Được chia sẻ';
      default:
        return 'Tất cả';
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'todo':
        return 'Chưa thực hiện';
      case 'in-progress':
        return 'Đang thực hiện';
      case 'completed':
        return 'Đã hoàn thành';
      case 'overdue':
        return 'Quá hạn';
      default:
        return 'Không xác định';
    }
  }

  String _priorityLabel(String priority) {
    if (priority == 'high') return 'Cao';
    if (priority == 'low') return 'Thấp';
    return 'Trung bình';
  }

  String _date(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  DateTime _dateOnly(DateTime date) {
    final local = date.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  // =====================================================
  // THỐNG KÊ TRẠNG THÁI
  // =====================================================

  int _countStatus(String status) {
    if (status == 'overdue') {
      return overdueTasks.length;
    }

    return overviewTasks.where((task) => task.status == status).length;
  }

  int get totalOverview => overviewTasks.length;

  double _percentage(int value) {
    if (totalOverview == 0) return 0;
    return value / totalOverview * 100;
  }

  List<TaskModel> get overdueTasks {
    final today = _dateOnly(DateTime.now());

    return overviewTasks.where((task) {
      if (task.status == 'completed' || task.dueDate == null) {
        return false;
      }

      return task.status == 'overdue' ||
          _dateOnly(task.dueDate!).isBefore(today);
    }).toList()
      ..sort((a, b) => a.dueDate!.compareTo(b.dueDate!));
  }

  List<TaskModel> get upcomingTasks {
    final today = _dateOnly(DateTime.now());
    final limit = today.add(const Duration(days: 3));

    return tasks.where((task) {
      if (task.status == 'completed' ||
          task.status == 'overdue' ||
          task.dueDate == null) {
        return false;
      }

      final due = _dateOnly(task.dueDate!);
      return !due.isBefore(today) && !due.isAfter(limit);
    }).toList()
      ..sort((a, b) => a.dueDate!.compareTo(b.dueDate!));
  }

  // =====================================================
  // NHẤN TRẠNG THÁI TRÊN BIỂU ĐỒ ĐỂ LỌC
  // =====================================================

  Future<void> _selectChartStatus(String status) async {
    setState(() {
      statusFilter = statusFilter == status ? 'all' : status;
    });

    await _load();
  }

  // =====================================================
  // BIỂU ĐỒ TRÒN DONUT
  // =====================================================


  Widget _buildDonutChart() {
    final data = [
      ChartStatus(
        status: 'todo',
        label: 'Chưa thực hiện',
        count: _countStatus('todo'),
        color: todoColor,
      ),
      ChartStatus(
        status: 'in-progress',
        label: 'Đang thực hiện',
        count: _countStatus('in-progress'),
        color: doingColor,
      ),
      ChartStatus(
        status: 'completed',
        label: 'Đã hoàn thành',
        count: _countStatus('completed'),
        color: doneColor,
      ),
      ChartStatus(
        status: 'overdue',
        label: 'Quá hạn',
        count: _countStatus('overdue'),
        color: overdueColor,
      ),
    ];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF24365C).withValues(alpha: .045),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Tổng quan công việc',
                  style: TextStyle(
                    color: textDark,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                _viewLabel(view),
                style: const TextStyle(
                  color: blue,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              SizedBox(
                width: 116,
                height: 116,
                child: GestureDetector(
                  onTapUp: (details) {
                    if (totalOverview == 0) return;

                    final selected =
                    DonutChartPainter.getTappedSegment(
                      details.localPosition,
                      const Size(116, 116),
                      data,
                    );

                    if (selected != null) {
                      _selectChartStatus(selected);
                    }
                  },
                  child: CustomPaint(
                    painter: DonutChartPainter(
                      data: data,
                      selectedStatus: statusFilter,
                    ),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$totalOverview',
                            style: const TextStyle(
                              color: textDark,
                              fontSize: 27,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const Text(
                            'công việc',
                            style: TextStyle(
                              color: textGrey,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: data.map((item) {
                    final selected = statusFilter == item.status;
                    final percent = _percentage(item.count);

                    return InkWell(
                      onTap: () => _selectChartStatus(item.status),
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 6,
                          horizontal: 4,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: item.color,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 7),
                            Expanded(
                              child: Text(
                                item.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: textDark,
                                  fontWeight: selected
                                      ? FontWeight.w800
                                      : FontWeight.w500,
                                ),
                              ),
                            ),
                            Text(
                              '${item.count}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: textDark,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(width: 7),
                            SizedBox(
                              width: 36,
                              child: Text(
                                '${percent.toStringAsFixed(0)}%',
                                textAlign: TextAlign.end,
                                style: TextStyle(
                                  fontSize: 10,
                                  color: item.color,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (selected)
                              Padding(
                                padding: const EdgeInsets.only(left: 3),
                                child: Icon(
                                  Icons.check_circle,
                                  size: 13,
                                  color: item.color,
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
          if (statusFilter != 'all') ...[
            const SizedBox(height: 5),
            Row(
              children: [
                const Icon(
                  Icons.filter_alt,
                  size: 13,
                  color: textGrey,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    'Đang lọc: ${_statusLabel(statusFilter)}',
                    style: const TextStyle(
                      color: textGrey,
                      fontSize: 10,
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: () => _selectChartStatus(statusFilter),
                  child: const Text(
                    'Bỏ lọc',
                    style: TextStyle(
                      color: blue,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }


  // =====================================================
  // THEO DÕI THỜI HẠN
  // =====================================================

  Widget _deadlineTaskTile(
      TaskModel task, {
        required bool overdue,
      }) {
    final color = overdue ? overdueColor : const Color(0xFFED9B36);

    return InkWell(
      onTap: () => _openDetail(task),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: .2)),
        ),
        child: Row(
          children: [
            Icon(
              overdue
                  ? Icons.warning_amber_rounded
                  : Icons.schedule_rounded,
              color: color,
              size: 22,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    task.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Hạn hoàn thành: ${_date(task.dueDate!)}',
                    style: TextStyle(
                      fontSize: 11,
                      color: color,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: textGrey),
          ],
        ),
      ),
    );
  }

  Widget _buildDeadlineSection() {
    final overdue = overdueTasks;
    final upcoming = upcomingTasks;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Theo dõi thời hạn',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 5),
        const Text(
          'Các công việc cần chú ý về thời gian hoàn thành.',
          style: TextStyle(color: textGrey, fontSize: 12),
        ),
        const SizedBox(height: 12),
        _deadlineGroup(
          title: 'Công việc quá hạn',
          count: overdue.length,
          color: overdueColor,
          background: const Color(0xFFFFEEEE),
          icon: Icons.error_outline,
          emptyText: 'Không có công việc quá hạn.',
          children: overdue
              .map((task) => _deadlineTaskTile(task, overdue: true))
              .toList(),
        ),
        const SizedBox(height: 12),
        _deadlineGroup(
          title: 'Sắp đến hạn (3 ngày tới)',
          count: upcoming.length,
          color: const Color(0xFFED9B36),
          background: const Color(0xFFFFF7E9),
          icon: Icons.schedule,
          emptyText: 'Không có công việc sắp đến hạn.',
          children: upcoming
              .map((task) => _deadlineTaskTile(task, overdue: false))
              .toList(),
        ),
      ],
    );
  }

  Widget _deadlineGroup({
    required String title,
    required int count,
    required Color color,
    required Color background,
    required IconData icon,
    required String emptyText,
    required List<Widget> children,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
              ),
              _tag('$count', color),
            ],
          ),
          const SizedBox(height: 10),
          if (children.isEmpty)
            Text(
              emptyText,
              style: const TextStyle(
                color: Color(0xFF77839A),
                fontSize: 12,
              ),
            )
          else
            ...children,
        ],
      ),
    );
  }

  // =====================================================
  // TRẠNG THÁI TẢI / LỖI / TRỐNG
  // =====================================================

  Widget _buildTaskListState() {
    if (loading && tasks.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(35),
        child: Center(
          child: Column(
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 12),
              Text(
                'Đang tải danh sách công việc...',
                style: TextStyle(
                  color: Color(0xFF7A849B),
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (loadError != null && tasks.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          children: [
            const Icon(
              Icons.cloud_off_outlined,
              size: 45,
              color: Colors.redAccent,
            ),
            const SizedBox(height: 12),
            const Text(
              'Không thể tải dữ liệu',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 7),
            Text(
              loadError!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: textGrey, fontSize: 12),
            ),
            const SizedBox(height: 15),
            FilledButton.icon(
              onPressed: loading ? null : _load,
              icon: const Icon(Icons.refresh),
              label: const Text('Thử lại'),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (loadError != null)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF1F0),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(Icons.warning_amber_rounded, color: Colors.red),
                const SizedBox(width: 9),
                const Expanded(
                  child: Text(
                    'Không thể làm mới dữ liệu. '
                        'Đang hiển thị danh sách đã tải trước đó.',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
                IconButton(
                  onPressed: loading ? null : _load,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
          ),
        if (loading)
          const Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: LinearProgressIndicator(),
          ),
        if (tasks.isEmpty)
          Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Column(
              children: [
                Icon(
                  Icons.inbox_outlined,
                  size: 42,
                  color: Color(0xFF9AA4B8),
                ),
                SizedBox(height: 10),
                Text(
                  'Chưa có công việc nào',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                SizedBox(height: 4),
                Text(
                  'Thử đổi danh sách hoặc tạo công việc mới.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: textGrey),
                ),
              ],
            ),
          )
        else
          ...tasks.map(_taskCard),
      ],
    );
  }

  // =====================================================
  // TÌM KIẾM - LỌC - SẮP XẾP
  // =====================================================

  Widget _buildSearchToolbar() {
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 52,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: const Color(0xFFE8ECF4)),
            ),
            child: TextField(
              controller: searchController,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) {
                if (!loading) _load();
              },
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Tìm kiếm công việc...',
                hintStyle: const TextStyle(
                  color: Color(0xFFA0A9BA),
                  fontSize: 13,
                ),
                prefixIcon: const Icon(Icons.search_rounded, color: blue),
                suffixIcon: searchController.text.isNotEmpty
                    ? IconButton(
                  onPressed: () {
                    searchController.clear();
                    setState(() {});
                    if (!loading) _load();
                  },
                  icon: const Icon(Icons.close_rounded, size: 19),
                )
                    : null,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 15),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          height: 52,
          child: OutlinedButton.icon(
            onPressed: loading ? null : _showFilterSheet,
            icon: const Icon(Icons.tune_rounded, size: 18),
            label: const Text('Lọc'),
            style: OutlinedButton.styleFrom(
              foregroundColor: blue,
              backgroundColor: Colors.white,
              side: const BorderSide(color: Color(0xFFE8ECF4)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
          ),
        ),
        const SizedBox(width: 7),
        SizedBox(
          width: 48,
          height: 52,
          child: OutlinedButton(
            onPressed: loading ? null : _showSortSheet,
            style: OutlinedButton.styleFrom(
              foregroundColor: blue,
              backgroundColor: Colors.white,
              side: const BorderSide(color: Color(0xFFE8ECF4)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
              padding: EdgeInsets.zero,
            ),
            child: const Icon(Icons.swap_vert_rounded, size: 23),
          ),
        ),
      ],
    );
  }

  // =====================================================
  // BỘ LỌC
  // =====================================================

  Future<void> _showFilterSheet() async {
    String tempView = view;
    String tempStatus = statusFilter;
    String tempPriority = priorityFilter;

    final result = await showModalBottomSheet<Map<String, String>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            Widget optionChip(
                String value,
                String label,
                String current,
                ValueChanged<String> onSelected,
                ) {
              final selected = current == value;

              return ChoiceChip(
                label: Text(label),
                selected: selected,
                showCheckmark: false,
                onSelected: (_) => onSelected(value),
                selectedColor: const Color(0xFFE8EEFF),
                backgroundColor: const Color(0xFFF5F7FB),
                side: BorderSide(
                  color: selected
                      ? const Color(0xFFB9C9FF)
                      : const Color(0xFFE8ECF4),
                ),
                labelStyle: TextStyle(
                  color: selected ? blue : const Color(0xFF68758E),
                  fontSize: 12,
                  fontWeight:
                  selected ? FontWeight.w700 : FontWeight.w500,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              );
            }

            Widget sectionTitle(String title, IconData icon) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    Icon(icon, color: blue, size: 19),
                    const SizedBox(width: 8),
                    Text(
                      title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                        color: textDark,
                      ),
                    ),
                  ],
                ),
              );
            }

            Widget dropdown<T>({
              required String title,
              required T value,
              required List<DropdownMenuItem<T>> items,
              required ValueChanged<T?> onChanged,
            }) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF536078),
                    ),
                  ),
                  const SizedBox(height: 7),
                  DropdownButtonFormField<T>(
                    value: value,
                    isExpanded: true,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: const Color(0xFFF7F8FC),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    items: items,
                    onChanged: onChanged,
                  ),
                ],
              );
            }

            return SafeArea(
              child: Container(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * .85,
                ),
                padding: EdgeInsets.fromLTRB(
                  20,
                  12,
                  20,
                  20 + MediaQuery.of(context).viewInsets.bottom,
                ),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(25),
                  ),
                ),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: const Color(0xFFDDE2EC),
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Lọc công việc',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: textDark,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(sheetContext),
                            icon: const Icon(Icons.close_rounded),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      sectionTitle('Vai trò công việc', Icons.folder_open),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          optionChip('all', 'Tất cả', tempView, (v) {
                            setSheetState(() => tempView = v);
                          }),
                          optionChip('created', 'Tôi tạo', tempView, (v) {
                            setSheetState(() => tempView = v);
                          }),
                          optionChip(
                            'responsible',
                            'Tôi phụ trách',
                            tempView,
                                (v) {
                              setSheetState(() => tempView = v);
                            },
                          ),
                          optionChip(
                            'shared',
                            'Được chia sẻ',
                            tempView,
                                (v) {
                              setSheetState(() => tempView = v);
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 22),
                      sectionTitle(
                        'Trạng thái',
                        Icons.check_circle_outline_rounded,
                      ),
                      dropdown<String>(
                        title: 'Chọn trạng thái',
                        value: tempStatus,
                        items: const [
                          DropdownMenuItem(
                            value: 'all',
                            child: Text('Tất cả trạng thái'),
                          ),
                          DropdownMenuItem(
                            value: 'todo',
                            child: Text('Chưa thực hiện'),
                          ),
                          DropdownMenuItem(
                            value: 'in-progress',
                            child: Text('Đang thực hiện'),
                          ),
                          DropdownMenuItem(
                            value: 'completed',
                            child: Text('Đã hoàn thành'),
                          ),
                          DropdownMenuItem(
                            value: 'overdue',
                            child: Text('Quá hạn'),
                          ),
                        ],
                        onChanged: (v) {
                          setSheetState(() => tempStatus = v ?? 'all');
                        },
                      ),
                      const SizedBox(height: 18),
                      sectionTitle('Mức độ ưu tiên', Icons.flag_outlined),
                      dropdown<String>(
                        title: 'Chọn mức ưu tiên',
                        value: tempPriority,
                        items: const [
                          DropdownMenuItem(
                            value: 'all',
                            child: Text('Tất cả mức ưu tiên'),
                          ),
                          DropdownMenuItem(
                            value: 'low',
                            child: Text('Thấp'),
                          ),
                          DropdownMenuItem(
                            value: 'medium',
                            child: Text('Trung bình'),
                          ),
                          DropdownMenuItem(
                            value: 'high',
                            child: Text('Cao'),
                          ),
                        ],
                        onChanged: (v) {
                          setSheetState(() => tempPriority = v ?? 'all');
                        },
                      ),
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () {
                                Navigator.pop(sheetContext, {
                                  'view': 'all',
                                  'status': 'all',
                                  'priority': 'all',
                                });
                              },
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 48),
                              ),
                              child: const Text('Đặt lại'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 2,
                            child: FilledButton.icon(
                              onPressed: () {
                                Navigator.pop(sheetContext, {
                                  'view': tempView,
                                  'status': tempStatus,
                                  'priority': tempPriority,
                                });
                              },
                              icon: const Icon(
                                Icons.filter_alt_rounded,
                                size: 18,
                              ),
                              label: const Text('Áp dụng bộ lọc'),
                              style: FilledButton.styleFrom(
                                backgroundColor: blue,
                                minimumSize: const Size(0, 48),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    if (result == null || !mounted) return;

    setState(() {
      view = result['view'] ?? 'all';
      statusFilter = result['status'] ?? 'all';
      priorityFilter = result['priority'] ?? 'all';
    });

    await _load();
  }

  // =====================================================
  // SẮP XẾP
  // =====================================================

  Future<void> _showSortSheet() async {
    String tempSortBy = sortBy;
    String tempOrder = order;

    final result = await showModalBottomSheet<Map<String, String>>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            Widget sortOption(
                String value,
                String title,
                String subtitle,
                IconData icon,
                ) {
              final selected = tempSortBy == value;

              return InkWell(
                onTap: () => setSheetState(() => tempSortBy = value),
                borderRadius: BorderRadius.circular(13),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 9),
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: selected
                        ? const Color(0xFFEDF2FF)
                        : const Color(0xFFF8F9FC),
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(
                      color: selected
                          ? const Color(0xFFB9C9FF)
                          : const Color(0xFFE9EDF5),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(icon, color: selected ? blue : textGrey),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: selected ? blue : textDark,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              subtitle,
                              style: const TextStyle(
                                color: textGrey,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (selected)
                        const Icon(Icons.check_circle_rounded, color: blue),
                    ],
                  ),
                ),
              );
            }

            return SafeArea(
              child: Container(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(25),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xFFDDE2EC),
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Sắp xếp công việc',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: textDark,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(sheetContext),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Sắp xếp theo',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: textDark,
                      ),
                    ),
                    const SizedBox(height: 12),
                    sortOption(
                      'createdAt',
                      'Ngày tạo',
                      'Công việc mới tạo hoặc cũ hơn',
                      Icons.calendar_today_rounded,
                    ),
                    sortOption(
                      'dueDate',
                      'Hạn hoàn thành',
                      'Công việc có hạn gần hoặc xa hơn',
                      Icons.event_available_rounded,
                    ),
                    sortOption(
                      'priority',
                      'Mức ưu tiên',
                      'Sắp xếp theo độ ưu tiên công việc',
                      Icons.flag_rounded,
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Thứ tự hiển thị',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: textDark,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: ChoiceChip(
                            avatar: const Icon(
                              Icons.arrow_downward_rounded,
                              size: 17,
                            ),
                            label: const Text('Giảm dần'),
                            selected: tempOrder == 'desc',
                            onSelected: (_) {
                              setSheetState(() => tempOrder = 'desc');
                            },
                            showCheckmark: false,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ChoiceChip(
                            avatar: const Icon(
                              Icons.arrow_upward_rounded,
                              size: 17,
                            ),
                            label: const Text('Tăng dần'),
                            selected: tempOrder == 'asc',
                            onSelected: (_) {
                              setSheetState(() => tempOrder = 'asc');
                            },
                            showCheckmark: false,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 49,
                      child: FilledButton.icon(
                        onPressed: () {
                          Navigator.pop(sheetContext, {
                            'sortBy': tempSortBy,
                            'order': tempOrder,
                          });
                        },
                        icon: const Icon(Icons.swap_vert_rounded),
                        label: const Text('Áp dụng sắp xếp'),
                        style: FilledButton.styleFrom(
                          backgroundColor: blue,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (result == null || !mounted) return;

    setState(() {
      sortBy = result['sortBy'] ?? 'createdAt';
      order = result['order'] ?? 'desc';
    });

    await _load();
  }

  // =====================================================
  // GIAO DIỆN DASHBOARD
  // =====================================================

  @override
  Widget build(BuildContext context) {
    final name = user?['fullName']?.toString() ?? 'Bạn';

    return Scaffold(
      backgroundColor: pageBackground,
      appBar: AppBar(
        backgroundColor: pageBackground,
        title: const Text(
          'Task Manager',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Thông báo',
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const NotificationScreen(),
                ),
              );

              if (mounted) _loadUnreadNotifications();
            },
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(Icons.notifications_outlined, size: 27),
                if (unreadNotificationCount > 0)
                  Positioned(
                    right: -5,
                    top: -5,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      constraints: const BoxConstraints(
                        minWidth: 17,
                        minHeight: 17,
                      ),
                      decoration: const BoxDecoration(
                        color: Colors.red,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        unreadNotificationCount > 99
                            ? '99+'
                            : '$unreadNotificationCount',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Hồ sơ cá nhân',
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const ProfileScreen(),
                ),
              );

              if (mounted) _loadUser();
            },
            icon: const Icon(Icons.account_circle_outlined),
          ),
          IconButton(
            tooltip: 'Tải lại',
            onPressed: loading ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: 'Đăng xuất',
            onPressed: _logout,
            icon: const Icon(Icons.logout_rounded),
          ),
          const SizedBox(width: 6),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: loading && tasks.isEmpty ? null : () => _openForm(),
        backgroundColor: blue,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Thêm việc'),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 100),
          children: [
            Text(
              'Xin chào, $name 👋',
              style: const TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.w800,
                color: textDark,
              ),
            ),
            const SizedBox(height: 5),
            const Text(
              'Theo dõi công việc cá nhân và công việc nhóm.',
              style: TextStyle(color: Color(0xFF7A849B)),
            ),
            const SizedBox(height: 16),
            _buildSearchToolbar(),
            const SizedBox(height: 22),
            _buildDonutChart(),
            const SizedBox(height: 22),
            _buildDeadlineSection(),
            const SizedBox(height: 22),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Danh sách công việc',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: textDark,
                    ),
                  ),
                ),
                if (statusFilter != 'all')
                  TextButton.icon(
                    onPressed: () => _selectChartStatus(statusFilter),
                    icon: const Icon(Icons.filter_alt_off, size: 16),
                    label: const Text('Bỏ lọc trạng thái'),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            _buildTaskListState(),
          ],
        ),
      ),
    );
  }

  // =====================================================
  // THẺ CÔNG VIỆC
  // =====================================================

  Widget _taskCard(TaskModel task) {
    final done = task.status == 'completed';

    final isOverdue = task.status == 'overdue' ||
        (task.dueDate != null &&
            !done &&
            _dateOnly(task.dueDate!).isBefore(_dateOnly(DateTime.now())));

    final color = isOverdue
        ? overdueColor
        : done
        ? doneColor
        : task.status == 'todo'
        ? const Color(0xFFED9B36)
        : blue;

    final owner = _isOwner(task);
    final assignee = _isAssignee(task);
    final isBusy = busyTaskIds.contains(task.id);

    return InkWell(
      onTap: isBusy ? null : () => _openDetail(task),
      borderRadius: BorderRadius.circular(17),
      child: Container(
        margin: const EdgeInsets.only(bottom: 11),
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(17),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: .025),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 4,
              height: 78,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    task.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: Color(0xFF26314A),
                    ),
                  ),
                  if (task.description.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        task.description,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: textGrey,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  const SizedBox(height: 7),
                  Wrap(
                    spacing: 6,
                    runSpacing: 5,
                    children: [
                      _tag(
                        _statusLabel(isOverdue ? 'overdue' : task.status),
                        color,
                      ),
                      _tag(
                        'Ưu tiên: ${_priorityLabel(task.priority)}',
                        const Color(0xFF77839A),
                      ),
                      if (task.dueDate != null)
                        _tag(
                          'Hạn: ${_date(task.dueDate!)}',
                          const Color(0xFF77839A),
                        ),
                      if (task.assigneeName.isNotEmpty)
                        _tag(
                          'Phụ trách: ${task.assigneeName}',
                          blue,
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Người tạo: ${task.creatorName}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: textGrey,
                    ),
                  ),
                ],
              ),
            ),
            if (assignee && !owner)
              IconButton(
                tooltip: 'Cập nhật trạng thái',
                onPressed: isBusy ? null : () => _changeStatus(task),
                icon: isBusy
                    ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
                    : const Icon(Icons.flag_outlined, color: blue),
              ),
            if (owner)
              PopupMenuButton<String>(
                enabled: !isBusy,
                onSelected: (v) {
                  if (v == 'edit') _openForm(task);
                  if (v == 'delete') _delete(task);
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'edit',
                    child: Text('Chỉnh sửa'),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: Text('Xóa'),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  // =====================================================
  // NHÃN
  // =====================================================

  Widget _tag(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .09),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10,
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

// =======================================================
// MODEL DỮ LIỆU BIỂU ĐỒ
// =======================================================

class ChartStatus {
  final String status;
  final String label;
  final int count;
  final Color color;

  const ChartStatus({
    required this.status,
    required this.label,
    required this.count,
    required this.color,
  });
}

// =======================================================
// CUSTOM PAINTER VẼ BIỂU ĐỒ DONUT
// =======================================================

class DonutChartPainter extends CustomPainter {
  final List<ChartStatus> data;
  final String selectedStatus;

  DonutChartPainter({
    required this.data,
    required this.selectedStatus,
  });

  static const double startAngle = -math.pi / 2;
  static const double strokeWidth = 25;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 18;

    final rect = Rect.fromCircle(
      center: center,
      radius: radius,
    );

    final total = data.fold<int>(0, (sum, item) => sum + item.count);

    final backgroundPaint = Paint()
      ..color = const Color(0xFFEDF0F5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    canvas.drawCircle(center, radius, backgroundPaint);

    if (total == 0) return;

    double angle = startAngle;

    for (final item in data) {
      if (item.count == 0) continue;

      final sweep = item.count / total * math.pi * 2;

      final selected =
          selectedStatus == 'all' || selectedStatus == item.status;

      final paint = Paint()
        ..color = selected
            ? item.color
            : item.color.withValues(alpha: .22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = selected ? strokeWidth : strokeWidth - 3
        ..strokeCap = StrokeCap.butt
        ..isAntiAlias = true;

      canvas.drawArc(
        rect,
        angle,
        sweep,
        false,
        paint,
      );

      angle += sweep;
    }
  }

  // Đã đổi tên hitTest thành getTappedSegment để tránh trùng
  // với phương thức hitTest() có sẵn trong CustomPainter.
  static String? getTappedSegment(
      Offset position,
      Size size,
      List<ChartStatus> data,
      ) {
    final center = Offset(size.width / 2, size.height / 2);
    final dx = position.dx - center.dx;
    final dy = position.dy - center.dy;

    final distance = math.sqrt(dx * dx + dy * dy);

    final radius = math.min(size.width, size.height) / 2 - 18;

    // Chỉ nhận thao tác nhấn vào vòng tròn, không nhận phần giữa.
    if (distance < radius - 18 || distance > radius + 18) {
      return null;
    }

    final total = data.fold<int>(0, (sum, item) => sum + item.count);

    if (total == 0) return null;

    double angle = math.atan2(dy, dx) - startAngle;

    while (angle < 0) {
      angle += math.pi * 2;
    }

    while (angle >= math.pi * 2) {
      angle -= math.pi * 2;
    }

    double currentAngle = 0;

    for (final item in data) {
      if (item.count == 0) continue;

      final sweep = item.count / total * math.pi * 2;

      if (angle >= currentAngle && angle < currentAngle + sweep) {
        return item.status;
      }

      currentAngle += sweep;
    }

    return null;
  }

  @override
  bool shouldRepaint(covariant DonutChartPainter oldDelegate) {
    if (oldDelegate.selectedStatus != selectedStatus) return true;
    if (oldDelegate.data.length != data.length) return true;

    for (int i = 0; i < data.length; i++) {
      if (oldDelegate.data[i].count != data[i].count ||
          oldDelegate.data[i].color != data[i].color ||
          oldDelegate.data[i].status != data[i].status) {
        return true;
      }
    }

    return false;
  }
}
