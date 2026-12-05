const router = require("express").Router();
const ctrl = require("../controllers/user.controllers");
const feat = require("../controllers/features.controllers");
const { protect } = require("../middlewares/auth.middleware");
const { profilePicUpload, studentIdUpload } = require("../config/multer.config");

// public
router.post("/register", ctrl.register);
router.post("/login", ctrl.login);
router.post("/refresh", ctrl.refresh); // uses the refreshToken cookie
router.post("/logout", ctrl.logout);   // works even if the access token expired

// protected
router.post("/logout-all", protect, ctrl.logoutAll);
router.get("/me", protect, ctrl.getMe);
router.put("/me", protect, profilePicUpload.single("avatar"), ctrl.updateMe);
router.put("/me/password", protect, ctrl.changePassword);
router.post("/me/student-id", protect, studentIdUpload.single("student_id"), feat.uploadStudentId);
router.get("/me/blocked", protect, feat.getBlockedUsers);
router.get("/:id/trust", protect, feat.getUserTrust);
router.post("/:id/report", protect, feat.reportUser);
router.post("/:id/block", protect, feat.blockUser);
router.delete("/:id/block", protect, feat.unblockUser);

module.exports = router;