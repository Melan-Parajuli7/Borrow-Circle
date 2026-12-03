const router = require("express").Router();
const ctrl = require("../controllers/loan.controllers");
const { protect } = require("../middlewares/auth.middleware");

// Public callback receiver for eSewa Intent redirects/webhooks
router.all("/esewa/callback", ctrl.esewaCallback);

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
router.post("/:id/esewa/initiate", ctrl.initiateEsewa);
router.post("/:id/esewa/verify", ctrl.verifyEsewa);
router.post("/:id/esewa/cancel", ctrl.cancelEsewa);
router.post("/:id/refund-deposit", ctrl.refundDeposit);

router.patch("/:id/handover", ctrl.handoverLoan);
router.patch("/:id/return", ctrl.returnLoan);

module.exports = router;