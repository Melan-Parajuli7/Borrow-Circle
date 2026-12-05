const router = require("express").Router();
const ctrl = require("../controllers/loan.controllers");
const feat = require("../controllers/features.controllers");
const { protect } = require("../middlewares/auth.middleware");
const { loanEvidenceUpload } = require("../config/multer.config");

router.use(protect);

router.post("/", ctrl.createLoan);

// "/borrowing" and "/lending" must come BEFORE "/:id", or they'd be read as ids
router.get("/borrowing", ctrl.getBorrowing);
router.get("/lending", ctrl.getLending);
router.get("/:id", ctrl.getLoan);

// Deposit + insurance + rental: the quote comes before a loan exists, the payments after
router.get("/:id/charges", ctrl.getLoanCharges);
router.post("/:id/deposit", ctrl.payDeposit);
router.post("/:id/insurance", ctrl.payInsurance);
router.post("/:id/rental", ctrl.payRental);
router.post("/:id/refund-deposit", ctrl.refundDeposit);

router.patch("/:id/handover", ctrl.handoverLoan);
router.patch("/:id/return", ctrl.returnLoan);
router.post("/:id/handover-photo", loanEvidenceUpload.single("photo"), feat.uploadLoanPhoto("handover_photo_url"));
router.post("/:id/return-photo", loanEvidenceUpload.single("photo"), feat.uploadLoanPhoto("return_photo_url"));
router.get("/:id/disputes", feat.getLoanDisputes);
router.post("/:id/dispute", loanEvidenceUpload.single("photo"), feat.createDispute);

module.exports = router;