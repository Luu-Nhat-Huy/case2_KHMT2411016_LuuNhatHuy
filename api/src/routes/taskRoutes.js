const express = require("express");
const router = express.Router();

const authMiddleware = require("../middleware/authMiddleware");

const {
  createTask,
  getTasks,
  getTaskById,
  getTaskActivities,
  updateTask,
  deleteTask,
  getTaskUsers,
  updateTaskAccess,
} = require("../controllers/taskController");

router.use(authMiddleware);

router.get("/users", getTaskUsers);

router.post("/", createTask);
router.get("/", getTasks);

// Lịch sử hoạt động
router.get("/:id/activities", getTaskActivities);

// Chi tiết công việc
router.get("/:id", getTaskById);

// Cập nhật quyền truy cập
router.put("/:id/access", updateTaskAccess);

// Cập nhật công việc
router.put("/:id", updateTask);

// Xóa công việc
router.delete("/:id", deleteTask);

module.exports = router;
