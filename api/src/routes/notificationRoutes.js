const express = require("express");
const router = express.Router();

const authMiddleware = require("../middleware/authMiddleware");

const {
  getNotifications,
  getUnreadCount,
  markNotificationAsRead,
  markAllNotificationsAsRead,
} = require("../controllers/notificationController");

router.use(authMiddleware);

// Lay danh sach thong bao
router.get("/", getNotifications);

// Dem thong bao chua doc
router.get("/unread-count", getUnreadCount);

// Danh dau tat ca da doc
router.put("/read-all", markAllNotificationsAsRead);

// Danh dau mot thong bao da doc
router.put("/:id/read", markNotificationAsRead);

module.exports = router;
