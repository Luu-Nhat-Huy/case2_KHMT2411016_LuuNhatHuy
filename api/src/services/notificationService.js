const Notification = require("../models/notification");

// Tao thong bao cho nguoi dung
async function createNotification({
  recipient,
  sender = null,
  task = null,
  type = "other",
  title,
  message,
}) {
  try {
    if (!recipient) {
      throw new Error("Nguoi nhan thong bao khong hop le.");
    }

    if (!title || !message) {
      throw new Error("Tieu de va noi dung thong bao khong duoc de trong.");
    }

    const notification = await Notification.create({
      recipient,
      sender,
      task,
      type,
      title,
      message,
      isRead: false,
    });

    console.log("Da tao thong bao:", notification._id);

    return notification;
  } catch (error) {
    console.error("Loi tao thong bao:", error.message);
    throw error;
  }
}

// Dem so thong bao chua doc
async function countUnreadNotifications(userId) {
  try {
    return await Notification.countDocuments({
      recipient: userId,
      isRead: false,
    });
  } catch (error) {
    console.error("Loi dem thong bao:", error.message);
    throw error;
  }
}

module.exports = {
  createNotification,
  countUnreadNotifications,
};
