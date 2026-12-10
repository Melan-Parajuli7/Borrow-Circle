const LoanService = require('../services/loan.services');

const asyncHandler = (fn) => (req , res ,next ) => 
    Promise.resolve(fn(req , res, next)).catch(next);

exports.createLoan = asyncHandler(async (req , res) => {
    const loan = await LoanService.createLoan(req.user, req.body);
    res.status(201).json({success : true , loan})
});

exports.getBorrowing = asyncHandler(async (req , res) => {
    const result = await LoanService.getBorrowing(req.user, req.query);
    res.json({success : true , ...result})
});

exports.getLending = asyncHandler(async (req , res) => {
    const result = await LoanService.getLending(req.user, req.query);
    res.json({success : true , ...result})
});

exports.getLoan = asyncHandler(async (req , res) => {
    const loan = await LoanService.getLoan(req.params.id, req.user);
    res.json({success : true , loan})
});

exports.handoverLoan = asyncHandler(async (req , res) => {
    const loan = await LoanService.handoverLoan(req.params.id, req.user, req.body);
    res.json({success : true , loan})
});

exports.returnLoan = asyncHandler(async (req , res) => {
    const loan = await LoanService.returnLoan(req.params.id, req.user);
    res.json({success : true , loan})
});

// GET /api/loans/:id/charges -- deposit + insurance breakdown of a loan
exports.getLoanCharges = asyncHandler(async (req , res) => {
    const charges = await LoanService.getCharges(req.params.id, req.user);
    res.json({success : true , charges})
});

// POST /api/loans/:id/deposit -- borrower pays the refundable deposit
exports.payDeposit = asyncHandler(async (req , res) => {
    const loan = await LoanService.payDeposit(req.params.id, req.user, req.body);
    res.status(201).json({success : true , loan})
});

// POST /api/loans/:id/insurance -- borrower pays the insurance premium
exports.payInsurance = asyncHandler(async (req , res) => {
    const loan = await LoanService.payInsurance(req.params.id, req.user, req.body);
    res.status(201).json({success : true , loan})
});

// POST /api/loans/:id/rental -- borrower pays the per-day rental charge
exports.payRental = asyncHandler(async (req , res) => {
    const loan = await LoanService.payRental(req.params.id, req.user, req.body);
    res.status(201).json({success : true , loan})
});

// POST /api/loans/:id/refund-deposit -- owner (or admin) releases the deposit
exports.refundDeposit = asyncHandler(async (req , res) => {
    const loan = await LoanService.refundDeposit(req.params.id, req.user, req.body);
    res.status(201).json({success : true , loan})
});