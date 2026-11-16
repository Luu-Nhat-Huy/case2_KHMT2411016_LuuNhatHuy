const mongoose = require("mongoose");

const taskActivitySchema = new mongoose.Schema(
  {
    // Giữ ID công việc kể cả khi công việc đã bị xóa
    taskId: {
      type: mongoose.Schema.Types.ObjectId,
      required: true,
      index: true,
    },

    taskTitle: {
      type: String,
      default: "Công việc đã xóa",
    },

    actor: {
      type: mongoose.Schema.Types.ObjectId,
      ref: "User",
      default: null,
    },

    action: {
      type: String,
      enum: [
        "created",
        "updated",
        "status_changed",
        "assigned",
        "shared",
        "access_updated",
        "deleted",
      ],
      required: true,
    },

    description: {
      type: String,
      required: true,
    },

    changes: [
      {
        field: String,
        oldValue: mongoose.Schema.Types.Mixed,
        newValue: mongoose.Schema.Types.Mixed,
      },
    ],
  },
  {
    timestamps: true,
  },
);

taskActivitySchema.index({ taskId: 1, createdAt: -1 });

module.exports = mongoose.model("TaskActivity", taskActivitySchema);
