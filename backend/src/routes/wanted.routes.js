const router = require("express").Router();
const feat = require("../controllers/features.controllers");
const { protect } = require("../middlewares/auth.middleware");

router.use(protect);
router.get("/", feat.getWanted);
router.post("/", feat.createWanted);
router.patch("/:id", feat.updateWanted);
router.delete("/:id", feat.deleteWanted);

module.exports = router;
