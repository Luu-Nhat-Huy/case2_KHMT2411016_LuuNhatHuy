
import 'package:flutter/material.dart';
import '../models/task_model.dart';
import '../services/api_service.dart';
import 'task_form_screen.dart';
import 'task_access_screen.dart';

class TaskDetailScreen extends StatefulWidget {
  final String taskId;

  const TaskDetailScreen({
    super.key,
    required this.taskId,
  });

  @override
  State<TaskDetailScreen> createState() => _TaskDetailScreenState();
}

class _TaskDetailScreenState extends State<TaskDetailScreen> {
  TaskModel? task;

  bool loading = true;
  String currentUserId = '';

  // Lịch sử hoạt động
  List<Map<String, dynamic>> activities = [];
  bool activitiesLoading = true;
  String? activitiesError;

  // Bảng đối chiếu ID và thông tin người dùng.
  final Map<String, Map<String, dynamic>> userMap = {};

  String _getId(dynamic value) {
    if (value == null) return '';

    if (value is Map) {
      return (value['_id'] ?? value['id'] ?? '').toString().trim();
    }

    return value.toString().trim();
  }

  // Lưu thông tin người dùng vào bảng đối chiếu.
  void _addUser(dynamic value) {
    if (value is! Map) return;

    final user = Map<String, dynamic>.from(value);
    final id = _getId(user);

    if (id.isEmpty) return;

    final oldUser = userMap[id] ?? {};

    userMap[id] = {
      ...oldUser,
      ...user,
      '_id': id,
    };
  }

  // Lấy tên người dùng từ ID hoặc object.
  String _userName(dynamic value) {
    if (value == null) return 'Chưa chọn';

    final id = _getId(value);

    if (value is Map) {
      final name = (value['fullName'] ?? '').toString().trim();
      if (name.isNotEmpty) return name;
    }

    final user = userMap[id];

    if (user != null) {
      final name = (user['fullName'] ?? '').toString().trim();
      if (name.isNotEmpty) return name;

      final email = (user['email'] ?? '').toString().trim();
      if (email.isNotEmpty) return email;
    }

    // Không hiển thị ID thô nếu không tìm được tên.
    return 'Người dùng không xác định';
  }

  // Đọc danh sách người dùng từ API.
  Future<void> _loadUserDirectory() async {
    try {
      final result = await ApiService.getTaskUsers();

      for (final user in result) {
        _addUser(user);
      }
    } catch (e) {
      debugPrint('Không thể tải danh sách người dùng: $e');
    }
  }

  // Lưu người dùng có trong dữ liệu công việc.
  void _collectTaskUsers(Map<String, dynamic> json) {
    _addUser(json['createdBy']);
    _addUser(json['assignedTo']);
    _addUser(json['primaryAssignee']);

    final assignedUsers = json['assignedUsers'];

    if (assignedUsers is List) {
      for (final user in assignedUsers) {
        _addUser(user);
      }
    }

    final sharedWith = json['sharedWith'];

    if (sharedWith is List) {
      for (final entry in sharedWith) {
        if (entry is Map) {
          _addUser(entry['user']);
        }
      }
    }
  }

  // Kiểm tra người tạo.
  bool get isCreator {
    if (task == null || currentUserId.isEmpty) return false;

    return _getId(task!.createdBy) == currentUserId;
  }

  // Kiểm tra quyền Editor.
  bool get isEditor {
    if (task == null || currentUserId.isEmpty) return false;

    return task!.sharedWith.any((entry) {
      final userId = _getId(entry['user']);
      final permission =
      entry['permission']?.toString().toLowerCase();

      return userId == currentUserId && permission == 'editor';
    });
  }

  bool get canEdit => isCreator || isEditor;

  bool get canManageAccess => isCreator;

  @override
  void initState() {
    super.initState();

    _load();
    _loadCurrentUser();
    _loadActivities();
  }

  // Tải thông tin người dùng hiện tại.
  Future<void> _loadCurrentUser() async {
    try {
      final user = await ApiService.getProfile();

      if (!mounted) return;

      setState(() {
        currentUserId =
            (user['_id'] ?? user['id'] ?? '').toString();
      });
    } catch (e) {
      debugPrint('Lỗi lấy thông tin người dùng: $e');
    }
  }

  // Tải chi tiết công việc.
  Future<void> _load() async {
    if (mounted) {
      setState(() {
        loading = true;
      });
    }

    try {
      final json = await ApiService.getTaskById(widget.taskId);

      // Bổ sung thông tin người dùng từ dữ liệu công việc.
      _collectTaskUsers(json);

      // Bổ sung danh sách người dùng từ API.
      await _loadUserDirectory();

      if (!mounted) return;

      setState(() {
        task = TaskModel.fromJson(json);
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        loading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  // Tải lịch sử hoạt động.
  Future<void> _loadActivities() async {
    if (!mounted) return;

    setState(() {
      activitiesLoading = true;
      activitiesError = null;
    });

    try {
      // Lấy lịch sử và danh sách người dùng.
      final results = await Future.wait([
        ApiService.getTaskActivities(widget.taskId),
        ApiService.getTaskUsers(),
      ]);

      final activityRows =
      results[0] as List<Map<String, dynamic>>;

      final userRows =
      results[1] as List<Map<String, dynamic>>;

      for (final user in userRows) {
        _addUser(user);
      }

      // Lấy thêm thông tin actor từ lịch sử.
      for (final activity in activityRows) {
        _addUser(activity['actor']);

        final changes = activity['changes'];

        if (changes is List) {
          for (final change in changes) {
            if (change is! Map) continue;

            final oldValue = change['oldValue'];
            final newValue = change['newValue'];

            _collectHistoryUsers(oldValue);
            _collectHistoryUsers(newValue);
          }
        }
      }

      if (!mounted) return;

      setState(() {
        activities = activityRows;
        activitiesLoading = false;
        activitiesError = null;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        activitiesLoading = false;
        activitiesError = e.toString();
      });
    }
  }

  // Thu thập người dùng từ dữ liệu lịch sử.
  void _collectHistoryUsers(dynamic value) {
    if (value is List) {
      for (final item in value) {
        _collectHistoryUsers(item);
      }
      return;
    }

    if (value is Map) {
      if (value.containsKey('user')) {
        _collectHistoryUsers(value['user']);
      } else {
        _addUser(value);
      }
    }
  }

  // Mở màn hình phân công và chia sẻ.
  Future<void> _manageAccess() async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => TaskAccessScreen(
          taskId: widget.taskId,
        ),
      ),
    );

    if (changed == true) {
      await _load();
      await _loadActivities();
    }
  }

  String _date(DateTime? d) {
    if (d == null) return 'Chưa thiết lập';

    return '${d.day}/${d.month}/${d.year}';
  }

  String _status(String s) {
    if (s == 'completed') return 'Đã hoàn thành';
    if (s == 'in-progress') return 'Đang thực hiện';

    return 'Chưa thực hiện';
  }

  String _priority(String s) {
    if (s == 'high') return 'Cao';
    if (s == 'low') return 'Thấp';

    return 'Trung bình';
  }

  // Chỉnh sửa công việc.
  Future<void> _edit() async {
    final current = task;

    if (current == null || !canEdit) return;

    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => TaskFormScreen(task: current),
      ),
    );

    if (changed == true) {
      await _load();
      await _loadActivities();
    }
  }

  // Danh sách người được giao.
  String _assigneeNames() {
    if (task == null) return 'Chưa giao';

    final names = task!.assignedUsers
        .map((user) => _userName(user))
        .where((name) =>
    name != 'Chưa chọn' &&
        name != 'Người dùng không xác định')
        .toList();

    return names.isEmpty ? 'Chưa giao' : names.join(', ');
  }

  // Danh sách người được chia sẻ.
  String _sharedNames() {
    if (task == null) return 'Chưa chia sẻ';

    final names = task!.sharedWith.map((entry) {
      final user = entry['user'];
      final name = _userName(user);

      final permission =
      entry['permission']?.toString().toLowerCase();

      final role = permission == 'editor'
          ? 'Editor – Được chỉnh sửa'
          : 'Viewer – Chỉ xem';

      return '$name ($role)';
    }).toList();

    return names.isEmpty ? 'Chưa chia sẻ' : names.join(', ');
  }

  // Tên trường dữ liệu.
  String _fieldName(String field) {
    switch (field) {
      case 'title':
        return 'Tên công việc';

      case 'description':
        return 'Mô tả';

      case 'status':
        return 'Trạng thái';

      case 'priority':
        return 'Mức độ ưu tiên';

      case 'startDate':
        return 'Ngày bắt đầu';

      case 'dueDate':
        return 'Hạn hoàn thành';

      case 'primaryAssignee':
        return 'Người phụ trách chính';

      case 'assignedUsers':
      case 'assignedTo':
        return 'Người được giao';

      case 'sharedWith':
        return 'Quyền chia sẻ';

      default:
        return field;
    }
  }

  // Chuyển đổi danh sách người được giao.
  String _formatUserList(dynamic value) {
    if (value == null) return 'Không có';

    if (value is! List || value.isEmpty) {
      return 'Không có';
    }

    final names = value.map((item) {
      return _userName(item);
    }).toList();

    return names.join(', ');
  }

  // Chuyển đổi người phụ trách chính.
  String _formatPrimary(dynamic value) {
    if (value == null) return 'Chưa chọn';

    final id = _getId(value);

    if (id.isEmpty) return 'Chưa chọn';

    return _userName(value);
  }

  // Chuyển đổi quyền chia sẻ.
  String _formatShared(dynamic value) {
    if (value == null) return 'Không có';

    if (value is! List || value.isEmpty) {
      return 'Không có';
    }

    final result = <String>[];

    for (final entry in value) {
      if (entry is! Map) continue;

      final user = entry['user'];
      final name = _userName(user);

      final permission =
      entry['permission']?.toString().toLowerCase();

      String role;

      if (permission == 'editor') {
        role = 'Editor – Được chỉnh sửa';
      } else if (permission == 'viewer') {
        role = 'Viewer – Chỉ xem';
      } else {
        role = 'Chưa xác định quyền';
      }

      result.add('$name ($role)');
    }

    return result.isEmpty ? 'Không có' : result.join(', ');
  }

  // Chuyển đổi giá trị lịch sử.
  String _changeValue(dynamic value, {String field = ''}) {
    if (field == 'assignedUsers' || field == 'assignedTo') {
      if (field == 'assignedTo') {
        return value == null ? 'Chưa giao' : _userName(value);
      }

      return _formatUserList(value);
    }

    if (field == 'primaryAssignee') {
      return _formatPrimary(value);
    }

    if (field == 'sharedWith') {
      return _formatShared(value);
    }

    if (value == null) return 'Trống';

    if (value is bool) {
      return value ? 'Có' : 'Không';
    }

    if (value is List) {
      if (value.isEmpty) return 'Không có';

      return value.map((item) {
        return _changeValue(item);
      }).join(', ');
    }

    if (value is Map) {
      return (value['fullName'] ??
          value['name'] ??
          value['email'] ??
          'Thông tin')
          .toString();
    }

    final stringValue = value.toString();

    // Định dạng ngày ISO.
    final date = DateTime.tryParse(stringValue);

    if (date != null && stringValue.contains('T')) {
      return '${date.day}/${date.month}/${date.year}';
    }

    switch (stringValue) {
      case 'todo':
        return 'Chưa thực hiện';

      case 'in-progress':
        return 'Đang thực hiện';

      case 'completed':
        return 'Đã hoàn thành';

      case 'high':
        return 'Cao';

      case 'medium':
        return 'Trung bình';

      case 'low':
        return 'Thấp';

      default:
        return stringValue.isEmpty ? 'Trống' : stringValue;
    }
  }

  // Thời gian hoạt động.
  String _activityDate(dynamic value) {
    if (value == null) return 'Không rõ thời gian';

    final date = DateTime.tryParse(value.toString());

    if (date == null) return 'Không rõ thời gian';

    final local = date.toLocal();

    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');

    return '$hour:$minute - $day/$month/${local.year}';
  }

  IconData _activityIcon(String action) {
    switch (action) {
      case 'created':
        return Icons.add_circle_outline;

      case 'updated':
        return Icons.edit_outlined;

      case 'deleted':
        return Icons.delete_outline;

      case 'assigned':
        return Icons.assignment_ind_outlined;

      case 'shared':
        return Icons.people_outline;

      case 'access_updated':
        return Icons.admin_panel_settings_outlined;

      case 'status_changed':
        return Icons.sync_alt;

      default:
        return Icons.history;
    }
  }

  Color _activityColor(String action) {
    switch (action) {
      case 'created':
        return Colors.green;

      case 'updated':
        return const Color(0xFF3867F4);

      case 'deleted':
        return Colors.red;

      case 'assigned':
        return Colors.orange;

      case 'shared':
        return Colors.purple;

      case 'access_updated':
        return Colors.deepPurple;

      case 'status_changed':
        return Colors.teal;

      default:
        return Colors.blueGrey;
    }
  }

  // Một mục lịch sử hoạt động.
  Widget _activityCard(Map<String, dynamic> activity) {
    final actor = activity['actor'];

    final actorName = actor is Map
        ? (actor['fullName'] ??
        actor['email'] ??
        'Người dùng')
        .toString()
        : 'Người dùng';

    final description =
        activity['description']?.toString() ??
            'Đã thực hiện một thao tác';

    final action = activity['action']?.toString() ?? '';

    final changes = activity['changes'];

    final color = _activityColor(action);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 19,
                  backgroundColor: color.withOpacity(0.12),
                  child: Icon(
                    _activityIcon(action),
                    color: color,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        actorName,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _activityDate(activity['createdAt']),
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            Text(
              description,
              style: const TextStyle(
                fontSize: 14,
                height: 1.4,
              ),
            ),

            if (changes is List && changes.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 10),

              const Text(
                'Chi tiết thay đổi',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 8),

              ...changes.whereType<Map>().map((change) {
                final field =
                    change['field']?.toString() ?? '';

                final oldValue = _changeValue(
                  change['oldValue'],
                  field: field,
                );

                final newValue = _changeValue(
                  change['newValue'],
                  field: field,
                );

                return Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _fieldName(field),
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade700,
                          fontWeight: FontWeight.w600,
                        ),
                      ),

                      const SizedBox(height: 4),

                      Wrap(
                        crossAxisAlignment:
                        WrapCrossAlignment.center,
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          Text(
                            oldValue,
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.red.shade700,
                            ),
                          ),

                          const Icon(
                            Icons.arrow_forward,
                            size: 15,
                            color: Colors.grey,
                          ),

                          Text(
                            newValue,
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.green.shade700,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }

  // Khu vực lịch sử hoạt động.
  Widget _buildActivitySection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.history,
              color: Color(0xFF3867F4),
            ),
            const SizedBox(width: 8),

            const Expanded(
              child: Text(
                'Lịch sử hoạt động',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),

            IconButton(
              tooltip: 'Tải lại lịch sử',
              onPressed:
              activitiesLoading ? null : _loadActivities,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),

        const SizedBox(height: 8),

        if (activitiesLoading)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(),
            ),
          )
        else if (activitiesError != null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  const Icon(
                    Icons.error_outline,
                    color: Colors.red,
                    size: 32,
                  ),
                  const SizedBox(height: 8),

                  const Text(
                    'Không thể tải lịch sử hoạt động',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                    ),
                  ),

                  const SizedBox(height: 6),

                  Text(
                    activitiesError!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.grey.shade600,
                      fontSize: 12,
                    ),
                  ),

                  const SizedBox(height: 10),

                  OutlinedButton.icon(
                    onPressed: _loadActivities,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Thử lại'),
                  ),
                ],
              ),
            ),
          )
        else if (activities.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Center(
                  child: Column(
                    children: [
                      Icon(
                        Icons.history_toggle_off,
                        size: 38,
                        color: Colors.grey.shade500,
                      ),
                      const SizedBox(height: 8),

                      const Text(
                        'Chưa có lịch sử hoạt động',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                        ),
                      ),

                      const SizedBox(height: 4),

                      Text(
                        'Các thao tác trên công việc sẽ được ghi lại tại đây.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else ...[
              Text(
                '${activities.length} hoạt động',
                style: TextStyle(
                  color: Colors.grey.shade600,
                  fontSize: 12,
                ),
              ),

              const SizedBox(height: 10),

              ...activities.map(_activityCard),
            ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Chi tiết công việc'),
        actions: [
          if (!loading && canManageAccess)
            IconButton(
              onPressed: _manageAccess,
              icon: const Icon(Icons.group_add_outlined),
              tooltip: 'Phân công & chia sẻ',
            ),

          if (!loading && canEdit)
            IconButton(
              onPressed: _edit,
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'Chỉnh sửa',
            ),
        ],
      ),

      body: loading
          ? const Center(
        child: CircularProgressIndicator(),
      )
          : task == null
          ? const Center(
        child: Text('Không tìm thấy công việc'),
      )
          : ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            task!.title,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 18),

          _item(
            'Mô tả',
            task!.description.isEmpty
                ? 'Không có mô tả'
                : task!.description,
            Icons.notes,
          ),

          _item(
            'Trạng thái',
            _status(task!.status),
            Icons.flag_outlined,
          ),

          _item(
            'Mức độ ưu tiên',
            _priority(task!.priority),
            Icons.priority_high,
          ),

          _item(
            'Ngày bắt đầu',
            _date(task!.startDate),
            Icons.event_available,
          ),

          _item(
            'Hạn hoàn thành',
            _date(task!.dueDate),
            Icons.calendar_month,
          ),

          _item(
            'Ngày tạo',
            _date(task!.createdAt),
            Icons.history,
          ),

          _item(
            'Người tạo',
            task!.creatorName,
            Icons.person_outline,
          ),

          _item(
            'Người phụ trách chính',
            task!.primaryAssignee?['fullName']?.toString()
                .trim()
                .isNotEmpty ==
                true
                ? task!.primaryAssignee!['fullName'].toString()
                : (task!.assigneeName.isNotEmpty
                ? task!.assigneeName
                : 'Chưa chọn'),
            Icons.star_outline,
          ),

          _item(
            'Những người cùng thực hiện',
            _assigneeNames(),
            Icons.assignment_ind_outlined,
          ),

          _item(
            'Người được chia sẻ',
            _sharedNames(),
            Icons.people_outline,
          ),

          const SizedBox(height: 12),

          _buildActivitySection(),
        ],
      ),
    );
  }

  Widget _item(
      String label,
      String value,
      IconData icon,
      ) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: Icon(
          icon,
          color: const Color(0xFF3867F4),
        ),
        title: Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: Colors.grey,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}
