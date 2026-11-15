const mongoose = require("mongoose");
const Notification = require("../models/notification");

// Lay ID nguoi dung dang dang nhap
function getCurrentUserId(req) {
  return req.user?.id || req.user?._id || null;
}

// GET /api/notifications
// Lay danh sach thong bao cua nguoi dung
async function getNotifications(req, res) {
  try {
    const userId = getCurrentUserId(req);

    if (!userId || !mongoose.Types.ObjectId.isValid(userId)) {
      return res.status(401).json({
        message: "Nguoi dung chua dang nhap hoac khong hop le.",
      });
    }

    const page = Math.max(1, Number.parseInt(req.query.page, 10) || 1);
    const limit = Math.min(
      50,
      Math.max(1, Number.parseInt(req.query.limit, 10) || 20),
    );

    const filter = { recipient: userId };

    if (req.query.isRead === "true") {
      filter.isRead = true;
    } else if (req.query.isRead === "false") {
      filter.isRead = false;
    }

    const [notifications, total, unreadCount] = await Promise.all([
      Notification.find(filter)
        .populate("sender", "fullName email")
        .populate("task", "title status priority dueDate")
        .sort({ createdAt: -1 })
        .skip((page - 1) * limit)
        .limit(limit)
        .lean(),

      Notification.countDocuments(filter),

      Notification.countDocuments({
        recipient: userId,
        isRead: false,
      }),
    ]);

    return res.status(200).json({
      message: "Lay danh sach thong bao thanh cong.",
      notifications,
      total,
      unreadCount,
      page,
      limit,
      totalPages: Math.ceil(total / limit),
    });
  } catch (error) {
    console.error("Get notifications error:", error);

    return res.status(500).json({
      message: "Khong the lay danh sach thong bao.",
      error: error.message,
    });
  }
}

// GET /api/notifications/unread-count
async function getUnreadCount(req, res) {
  try {
    const userId = getCurrentUserId(req);

    if (!userId || !mongoose.Types.ObjectId.isValid(userId)) {
      return res.status(401).json({
        message: "Nguoi dung chua dang nhap hoac khong hop le.",
      });
    }

    const unreadCount = await Notification.countDocuments({
      recipient: userId,
      isRead: false,
    });

    return res.status(200).json({
      unreadCount,
    });
  } catch (error) {
    console.error("Get unread count error:", error);

    return res.status(500).json({
      message: "Khong the dem thong bao chua doc.",
      error: error.message,
    });
  }
}

// PUT /api/notifications/:id/read
// Danh dau mot thong bao da doc
async function markNotificationAsRead(req, res) {
  try {
    const userId = getCurrentUserId(req);
    const notificationId = req.params.id;

    if (!userId || !mongoose.Types.ObjectId.isValid(userId)) {
      return res.status(401).json({
        message: "Nguoi dung chua dang nhap hoac khong hop le.",
      });
    }

    if (!mongoose.Types.ObjectId.isValid(notificationId)) {
      return res.status(400).json({
        message: "ID thong bao khong hop le.",
      });
    }

    const notification = await Notification.findOneAndUpdate(
      {
        _id: notificationId,
        recipient: userId,
      },
      {
        $set: {
          isRead: true,
          readAt: new Date(),
        },
      },
      {
        new: true,
      },
    );

    if (!notification) {
      return res.status(404).json({
        message: "Khong tim thay thong bao.",
      });
    }

    return res.status(200).json({
      message: "Da danh dau thong bao da doc.",
      notification,
    });
  } catch (error) {
    console.error("Mark notification read error:", error);

    return res.status(500).json({
      message: "Khong the cap nhat thong bao.",
      error: error.message,
    });
  }
}

// PUT /api/notifications/read-all
// Danh dau tat ca thong bao da doc
async function markAllNotificationsAsRead(req, res) {
  try {
    const userId = getCurrentUserId(req);

    if (!userId || !mongoose.Types.ObjectId.isValid(userId)) {
      return res.status(401).json({
        message: "Nguoi dung chua dang nhap hoac khong hop le.",
      });
    }

    const result = await Notification.updateMany(
      {
        recipient: userId,
        isRead: false,
      },
      {
        $set: {
          isRead: true,
          readAt: new Date(),
        },
      },
    );

    return res.status(200).json({
      message: "Da danh dau tat ca thong bao da doc.",
      modifiedCount: result.modifiedCount,
    });
  } catch (error) {
    console.error("Mark all notifications read error:", error);

    return res.status(500).json({
      message: "Khong the cap nhat tat ca thong bao.",
      error: error.message,
    });
  }
}

module.exports = {
  getNotifications,
  getUnreadCount,
  markNotificationAsRead,
  markAllNotificationsAsRead,
};
