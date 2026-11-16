
import 'package:flutter/material.dart';
import '../services/api_service.dart';

class TaskAccessScreen extends StatefulWidget {
  final String taskId;

  const TaskAccessScreen({
    super.key,
    required this.taskId,
  });

  @override
  State<TaskAccessScreen> createState() => _TaskAccessScreenState();
}

class _TaskAccessScreenState extends State<TaskAccessScreen> {
  bool loading = true;
  bool saving = false;

  String? loadError;

  List<Map<String, dynamic>> users = [];
  Set<String> assigned = {};
  String? primary;
  Map<String, String> sharedPermissions = {};

  // Chuẩn hóa ID từ String hoặc Map.
  String _id(dynamic value) {
    if (value == null) return '';

    if (value is Map) {
      final id = value['_id'] ?? value['id'];
      return id?.toString().trim() ?? '';
    }

    return value.toString().trim();
  }

  // Chuẩn hóa dữ liệu người dùng.
  Map<String, dynamic>? _userMap(dynamic value) {
    if (value is! Map) return null;

    final map = Map<String, dynamic>.from(value);
    final id = _id(map);

    if (id.isEmpty) return null;

    return {
      ...map,
      '_id': id,
    };
  }

  // Chuẩn hóa quyền chia sẻ.
  String _permission(dynamic value) {
    final permission = value?.toString().trim().toLowerCase();

    if (permission == 'viewer') return 'viewer';
    if (permission == 'editor') return 'editor';

    return '';
  }

  // Thêm hoặc cập nhật người dùng theo ID.
  void _addUser(
      Map<String, Map<String, dynamic>> collection,
      dynamic value,
      ) {
    final user = _userMap(value);

    if (user == null) return;

    final id = _id(user);
    final oldUser = collection[id] ?? {};

    collection[id] = {
      ...oldUser,
      ...user,
      '_id': id,
    };
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  // Tải danh sách người dùng và thông tin phân quyền.
  Future<void> _load() async {
    if (loading && users.isNotEmpty) return;

    setState(() {
      loading = true;
      loadError = null;
    });

    try {
      final results = await Future.wait([
        ApiService.getTaskUsers(),
        ApiService.getTaskById(widget.taskId),
      ]);

      final userRows =
      results[0] as List<Map<String, dynamic>>;

      final task =
      results[1] as Map<String, dynamic>;

      // Lưu người dùng theo ID để tránh trùng lặp.
      final allUsers = <String, Map<String, dynamic>>{};

      // 1. Danh sách người dùng từ API.
      for (final user in userRows) {
        _addUser(allUsers, user);
      }

      // 2. Người được giao.
      final assignedIds = <String>{};

      final assignedRows = task['assignedUsers'];

      if (assignedRows is List) {
        for (final value in assignedRows) {
          final id = _id(value);

          if (id.isNotEmpty) {
            assignedIds.add(id);
          }

          _addUser(allUsers, value);
        }
      }

      // Tương thích dữ liệu cũ chỉ có assignedTo.
      final assignedToId = _id(task['assignedTo']);

      if (assignedIds.isEmpty && assignedToId.isNotEmpty) {
        assignedIds.add(assignedToId);
      }

      _addUser(allUsers, task['assignedTo']);

      // 3. Người phụ trách chính.
      final primaryAssignee = task['primaryAssignee'];

      final primaryId = _id(
        primaryAssignee ?? task['assignedTo'],
      );

      _addUser(allUsers, primaryAssignee);

      if (primaryId.isNotEmpty) {
        assignedIds.add(primaryId);
      }

      // 4. Người được chia sẻ và quyền tương ứng.
      final permissions = <String, String>{};

      final shareRows = task['sharedWith'];

      if (shareRows is List) {
        for (final row in shareRows) {
          if (row is! Map) continue;

          final userValue = row['user'];
          final id = _id(userValue);
          final permission = _permission(row['permission']);

          _addUser(allUsers, userValue);

          if (id.isNotEmpty && permission.isNotEmpty) {
            permissions[id] = permission;
          }
        }
      }

      // 5. Sắp xếp danh sách theo tên.
      final mergedUsers = allUsers.values.toList();

      mergedUsers.sort((a, b) {
        final nameA =
        (a['fullName'] ?? '').toString().toLowerCase();

        final nameB =
        (b['fullName'] ?? '').toString().toLowerCase();

        return nameA.compareTo(nameB);
      });

      if (!mounted) return;

      setState(() {
        users = mergedUsers;
        assigned = assignedIds;
        primary = primaryId.isEmpty ? null : primaryId;
        sharedPermissions = permissions;
        loading = false;
        loadError = null;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        loading = false;
        loadError = e.toString();
      });
    }
  }

  // Lấy tên người dùng.
  String _name(Map<String, dynamic> user) {
    final name = user['fullName']?.toString().trim() ?? '';
    final email = user['email']?.toString().trim() ?? '';

    if (name.isEmpty && email.isEmpty) {
      return 'Không tìm thấy thông tin người dùng';
    }

    if (name.isEmpty) return email;
    if (email.isEmpty) return name;

    return '$name ($email)';
  }

  // Tên quyền chia sẻ.
  String _permissionName(String? permission) {
    switch (permission) {
      case 'viewer':
        return 'Viewer – Chỉ xem';
      case 'editor':
        return 'Editor – Được chỉnh sửa';
      default:
        return 'Không chia sẻ';
    }
  }

  void _message(String message, {bool error = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: error ? Colors.red : Colors.green,
        ),
      );
  }

  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontWeight: FontWeight.bold,
        color: Color(0xFF3867F4),
        fontSize: 15,
      ),
    );
  }

  // Lưu thay đổi phân quyền.
  Future<void> _save() async {
    if (saving) return;

    if (primary != null && !assigned.contains(primary)) {
      _message(
        'Người phụ trách chính phải nằm trong danh sách được giao.',
        error: true,
      );
      return;
    }

    if (assigned.any(sharedPermissions.containsKey)) {
      _message(
        'Một người không thể vừa được giao vừa được chia sẻ.',
        error: true,
      );
      return;
    }

    final validShared = <Map<String, String>>[];

    for (final entry in sharedPermissions.entries) {
      if (entry.key.isEmpty) continue;

      if (entry.value != 'viewer' &&
          entry.value != 'editor') {
        continue;
      }

      validShared.add({
        'user': entry.key,
        'permission': entry.value,
      });
    }

    setState(() {
      saving = true;
    });

    try {
      await ApiService.updateTaskAccess(
        widget.taskId,
        assignedUsers: assigned.toList(),
        primaryAssignee: primary,
        sharedWith: validShared,
      );

      if (!mounted) return;

      _message('Đã cập nhật phân công và quyền truy cập.');

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      _message('Không thể lưu thay đổi: $e', error: true);
    } finally {
      if (mounted) {
        setState(() {
          saving = false;
        });
      }
    }
  }

  // Giao diện người được giao.
  Widget _buildAssignedSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('NGƯỜI ĐƯỢC GIAO'),
        const SizedBox(height: 6),
        const Text(
          'Có thể chọn nhiều người cùng thực hiện công việc.',
        ),
        const SizedBox(height: 8),

        ...users.map((user) {
          final id = _id(user);
          final checked = assigned.contains(id);

          return CheckboxListTile(
            value: checked,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(
              user['fullName']?.toString().trim().isNotEmpty == true
                  ? user['fullName'].toString()
                  : 'Không tên',
            ),
            subtitle: Text(
              user['email']?.toString() ?? '',
            ),
            onChanged: saving || id.isEmpty
                ? null
                : (value) {
              setState(() {
                if (value == true) {
                  assigned.add(id);
                  sharedPermissions.remove(id);
                } else {
                  assigned.remove(id);

                  if (primary == id) {
                    primary = null;
                  }
                }
              });
            },
          );
        }),
      ],
    );
  }

  // Giao diện chọn người phụ trách chính.
  Widget _buildPrimarySection() {
    final assignedUsers = users
        .where((user) => assigned.contains(_id(user)))
        .toList();

    final validPrimary = assignedUsers.any(
          (user) => _id(user) == primary,
    )
        ? primary
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('NGƯỜI PHỤ TRÁCH CHÍNH'),
        const SizedBox(height: 8),

        DropdownButtonFormField<String>(
          key: ValueKey(validPrimary),
          initialValue: validPrimary,
          isExpanded: true,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            hintText: 'Chọn người phụ trách chính',
          ),
          items: [
            const DropdownMenuItem<String>(
              value: null,
              child: Text('Chưa chọn'),
            ),
            ...assignedUsers.map(
                  (user) => DropdownMenuItem<String>(
                value: _id(user),
                child: Text(
                  _name(user),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
          onChanged: saving
              ? null
              : (value) {
            setState(() {
              primary = value;
            });
          },
        ),
      ],
    );
  }

  // Giao diện chia sẻ công việc.
  Widget _buildSharedSection() {
    final shareableUsers = users
        .where((user) => !assigned.contains(_id(user)))
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('CHIA SẺ CÔNG VIỆC'),
        const SizedBox(height: 4),
        const Text(
          'Chọn Viewer để chỉ xem hoặc Editor để được chỉnh sửa.',
        ),
        const SizedBox(height: 8),

        if (shareableUsers.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'Không có người dùng khác để chia sẻ.',
              style: TextStyle(color: Colors.grey),
            ),
          ),

        ...shareableUsers.map((user) {
          final id = _id(user);
          final permission = sharedPermissions[id];

          return Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 8,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user['fullName']?.toString().trim().isNotEmpty == true
                        ? user['fullName'].toString()
                        : 'Không tên',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    user['email']?.toString() ?? '',
                    style: const TextStyle(
                      color: Colors.grey,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 8),

                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          key: ValueKey('$id-${permission ?? 'none'}'),
                          initialValue: permission,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            border: OutlineInputBorder(),
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                          ),
                          hint: const Text('Không chia sẻ'),
                          items: const [
                            DropdownMenuItem<String>(
                              value: 'viewer',
                              child: Text('Viewer – Chỉ xem'),
                            ),
                            DropdownMenuItem<String>(
                              value: 'editor',
                              child: Text('Editor – Được chỉnh sửa'),
                            ),
                          ],
                          onChanged: saving
                              ? null
                              : (value) {
                            setState(() {
                              if (value == null) {
                                sharedPermissions.remove(id);
                              } else {
                                sharedPermissions[id] = value;
                              }
                            });
                          },
                        ),
                      ),

                      if (permission != null) ...[
                        const SizedBox(width: 4),
                        IconButton(
                          tooltip: 'Thu hồi quyền',
                          onPressed: saving
                              ? null
                              : () {
                            setState(() {
                              sharedPermissions.remove(id);
                            });
                          },
                          icon: const Icon(
                            Icons.remove_circle_outline,
                            color: Colors.red,
                          ),
                        ),
                      ],
                    ],
                  ),

                  Text(
                    'Trạng thái: ${_permissionName(permission)}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.grey,
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Phân công & chia sẻ'),
        actions: [
          IconButton(
            tooltip: 'Tải lại',
            onPressed: loading || saving ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: loading
          ? const Center(
        child: CircularProgressIndicator(),
      )
          : loadError != null
          ? Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline,
                size: 48,
                color: Colors.red,
              ),
              const SizedBox(height: 12),
              const Text(
                'Không thể tải thông tin phân quyền.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                loadError!,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh),
                label: const Text('Thử lại'),
              ),
            ],
          ),
        ),
      )
          : users.isEmpty
          ? Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.people_outline,
              size: 50,
              color: Colors.grey,
            ),
            const SizedBox(height: 12),
            const Text('Không có dữ liệu người dùng.'),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.refresh),
              label: const Text('Tải lại'),
            ),
          ],
        ),
      )
          : ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildAssignedSection(),

          const Divider(height: 32),

          _buildPrimarySection(),

          const Divider(height: 32),

          _buildSharedSection(),

          const SizedBox(height: 24),

          SizedBox(
            height: 50,
            child: FilledButton.icon(
              onPressed: saving ? null : _save,
              icon: saving
                  ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
                  : const Icon(Icons.save),
              label: Text(
                saving ? 'Đang lưu...' : 'Lưu thay đổi',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
